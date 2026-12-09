import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../devices/emulated_devices.dart';
import '../../devices/emulated_mouse.dart';
import '../../devices/emulation_time.dart';
import '../../devices/engines/hat_switch_composer.dart';
import '../../devices/engines/pointing_stick_transfer.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_output.dart';
import '../../models/keyboard_region.dart';
import '../region_direction.dart';
import 'arrow_output.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// A small stick that moves the pointer or repeats arrows while held.
///
/// In mouse output it integrates a TrackPoint-like curve over scheduler ticks
/// and moves the emulated mouse, scrolling instead while the middle button is
/// held when the region asks for on-device middle-button scrolling. In arrows
/// output it holds or repeats the arrow keys and dims the keyboard.
///
/// It releases everything it holds on lift, cancel, a forced end, disposal and
/// an app pause.
final class PointingStickEngine extends RegionEngine {
  /// Creates a pointing stick engine for [region].
  PointingStickEngine({
    required super.regionId,
    required super.controller,
    required PointingStickRegion super.region,
  });

  /// The integration step of mouse motion.
  static const Duration _tickInterval = Duration(milliseconds: 8);

  /// The longest step integrated at once, so a stalled clock cannot jump.
  static const Duration _maxStep = Duration(milliseconds: 50);

  /// The longest touch that still counts as a press-to-select tap.
  static const Duration _pressToSelectWindow = Duration(milliseconds: 200);

  /// The finger travel that leans the nub all the way, at scale 1.
  static const double _fullLeanPixels = 36;

  NegativeInertiaFilter _inertia = NegativeInertiaFilter();

  Offset? _downPosition;
  Offset? _pointerPosition;
  int? _primaryPointer;
  Duration _downTime = Duration.zero;
  Duration _lastTimeStamp = Duration.zero;

  // Arrow output.
  RegionDirection? _direction;
  Set<RegionDirection> _directions = const {};
  ArrowOutput? _arrows;
  EmulationTimer? _repeatTimer;
  int _repeatCount = 0;
  bool _isDimmed = false;

  // Mouse output.
  EmulationTimer? _tickTimer;
  Duration _lastTickTime = Duration.zero;
  bool _hasExceededDeadZone = false;
  int _middlePresses = 0;
  bool _isMiddleHeld = false;
  bool _hasScrolled = false;
  bool _isMiddleClickDown = false;
  bool _isLeftClickDown = false;
  EmulationTimer? _middleReleaseTimer;
  EmulationTimer? _leftReleaseTimer;

  PointingStickRegion get _region => switch (region) {
    PointingStickRegion region => region,
    _ => const PointingStickRegion(),
  };

  MousePointingStickOutput? get _mouseOutput => switch (_region.output) {
    MousePointingStickOutput output => output,
    _ => null,
  };

  ArrowsPointingStickOutput? get _arrowsOutput => switch (_region.output) {
    ArrowsPointingStickOutput output => output,
    _ => null,
  };

  /// Whether the middle-button interceptor belongs to this engine.
  ///
  /// It does when the region has mouse output and scrolls on the device.
  bool get handlesMiddleButton =>
      _mouseOutput?.middleButton == MiddleButtonScrolling.onDevice;

  Duration get _now => controller.devices?.clock.now ?? _lastTimeStamp;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _downPosition = contact.globalPosition;
    _pointerPosition = contact.globalPosition;
    _lastTimeStamp = contact.timeStamp;
    _downTime = _now;
    _hasExceededDeadZone = false;
    final mouse = _mouseOutput;
    _inertia = NegativeInertiaFilter(factor: mouse?.negativeInertia ?? 0);
    if (mouse != null) {
      _lastTickTime = _now;
      _scheduleTick();
      return;
    }
    _startArrows();
    if (!_isDimmed) {
      _isDimmed = true;
      controller.incrementDimmedPopupCount();
    }
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final down = _downPosition;
    if (down == null) return;
    _pointerPosition = contact.globalPosition;
    _lastTimeStamp = contact.timeStamp;
    final offset = contact.globalPosition - down;
    final mouse = _mouseOutput;
    if (mouse != null) {
      if (offset.distance > mouse.curve.deadZone) {
        _hasExceededDeadZone = true;
        if (_isMiddleHeld) _hasScrolled = true;
      }
      // Motion may have been stopped by an app pause or a detach; the next
      // move starts it again from now.
      if (_tickTimer == null) {
        _lastTickTime = _now;
        _scheduleTick();
      }
      return;
    }
    _updateArrows(offset);
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _lastTimeStamp = contact.timeStamp;
    if (_mouseOutput != null) _finishMouseTouch();
    _stopRepeat();
    _stopTick();
    _direction = null;
    _directions = const {};
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _lastTimeStamp = contact.timeStamp;
    _stopRepeat();
    _stopTick();
    _direction = null;
    _directions = const {};
  }

  @override
  void onSequenceEnd() {
    _arrows?.stop();
    _arrows = null;
    _stopRepeat();
    _stopTick();
    _direction = null;
    _directions = const {};
    _primaryPointer = null;
    _downPosition = null;
    _pointerPosition = null;
    _releaseDim();
    // Contacts are still held when the host ends the sequence itself, on a
    // layer hand-over or when the keyboard goes away: nothing may stay held.
    if (hasContacts) _releaseEverything();
  }

  @override
  void onDetach() {
    _arrows?.pause();
    _stopRepeat();
    _releaseDim();
  }

  @override
  void onAttach() {
    _arrows?.resume(environment.feedback);
    final output = _arrowsOutput;
    if (_arrows == null &&
        output != null &&
        _directions.isNotEmpty &&
        _repeatTimer == null) {
      _scheduleRepeat(_distance, output);
    }
    if (_isDimmed || !isSequenceActive || output == null) return;
    _isDimmed = true;
    controller.incrementDimmedPopupCount();
  }

  double get _distance {
    final down = _downPosition;
    final position = _pointerPosition;
    if (down == null || position == null) return 0;
    return (position - down).distance;
  }

  @override
  void releaseAll() {
    _arrows?.stop();
    _arrows = null;
    _stopRepeat();
    _stopTick();
    _releaseEverything();
    _direction = null;
    _directions = const {};
    _lastTickTime = _now;
  }

  @override
  void onDispose() {
    _arrows?.stop();
    _arrows = null;
    _stopRepeat();
    _stopTick();
    _releaseEverything();
    _releaseDim();
  }

  // Arrows output.

  void _startArrows() {
    final output = _arrowsOutput;
    if (output == null) return;
    _direction = null;
    _directions = const {};
    _repeatCount = 0;
    if (output.repeat == ArrowRepeat.hold) {
      _arrows = ArrowOutput(controller: controller, repeat: ArrowRepeat.hold);
    }
  }

  void _updateArrows(Offset offset) {
    final output = _arrowsOutput;
    if (output == null) return;
    final next = offset.distance <= output.deadZone
        ? const <RegionDirection>{}
        : _directionsFor(output.directions, offset);
    if (setEquals(next, _directions)) return;
    final added = next.difference(_directions);
    _directions = next;
    _direction = next.length == 1 ? next.first : null;
    final arrows = _arrows;
    if (arrows != null) {
      arrows.update(next, environment.feedback);
      return;
    }
    _stopRepeat();
    _repeatCount = 0;
    for (final direction in added) {
      controller.tapKeyForOutput(direction.binding);
      _performFeedback(KeyboardFeedbackType.press, direction.binding);
    }
    if (next.isNotEmpty) _scheduleRepeat(offset.distance, output);
  }

  static Set<RegionDirection> _directionsFor(int directions, Offset offset) =>
      DPadSectors(directions: directions)
          .resolve(offset.dx, offset.dy)
          .map(_regionDirection)
          .toSet();

  static RegionDirection _regionDirection(DPadDirection direction) =>
      switch (direction) {
        DPadDirection.up => RegionDirection.up,
        DPadDirection.down => RegionDirection.down,
        DPadDirection.left => RegionDirection.left,
        DPadDirection.right => RegionDirection.right,
      };

  void _scheduleRepeat(double distance, ArrowsPointingStickOutput output) {
    _repeatTimer = _schedule(_intervalFor(output, distance), _repeatTick);
  }

  void _repeatTick() {
    _repeatTimer = null;
    final output = _arrowsOutput;
    if (output == null || !isSequenceActive || _directions.isEmpty) return;
    for (final direction in _directions) {
      _repeat(direction.binding);
    }
    _repeatCount++;
    if (_repeatCount % 3 == 0) {
      for (final direction in _directions) {
        _performFeedback(KeyboardFeedbackType.repeat, direction.binding);
      }
    }
    final down = _downPosition;
    final position = _pointerPosition;
    final distance = down == null || position == null
        ? 0.0
        : (position - down).distance;
    _scheduleRepeat(distance, output);
  }

  /// Repeats [key] as text, and as another device tap unless the device holds
  /// it, as the shared arrow output does for a pulsed stick.
  void _repeat(KeyBinding key) {
    controller.repeatKey(key);
    if (controller.output == KeyboardOutput.textInput ||
        !controller.isDeviceKey(key)) {
      return;
    }
    controller.tapDeviceAction(key.action);
  }

  static Duration _intervalFor(
    ArrowsPointingStickOutput output,
    double distance,
  ) {
    Duration positive(Duration interval) =>
        interval > Duration.zero ? interval : const Duration(microseconds: 1);
    final slow = output.slowDistance;
    final fast = output.fastDistance;
    if (distance <= slow) return positive(output.slowInterval);
    if (distance >= fast) return positive(output.fastInterval);
    // Validation rejects this, but a release build never divides by zero.
    if (fast <= slow) return positive(output.fastInterval);
    final t = (distance - slow) / (fast - slow);
    final micros =
        output.slowInterval.inMicroseconds +
        (output.fastInterval.inMicroseconds -
                output.slowInterval.inMicroseconds) *
            t;
    return Duration(microseconds: math.max(1, micros.round()));
  }

  void _stopRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  void _performFeedback(KeyboardFeedbackType type, KeyBinding key) {
    environment.feedback.perform(type, key: key);
  }

  // Mouse output.

  void _scheduleTick() {
    _tickTimer?.cancel();
    final scheduler = controller.devices?.scheduler;
    if (scheduler == null || !isSequenceActive) return;
    _tickTimer = scheduler.schedule(_tickInterval, _tick);
  }

  void _stopTick() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  void _tick() {
    _tickTimer = null;
    final output = _mouseOutput;
    if (output == null || isDisposed || !isSequenceActive) return;
    final devices = controller.devices;
    final down = _downPosition;
    final position = _pointerPosition;
    if (devices == null || down == null || position == null) return;
    final now = devices.clock.now;
    var elapsed = now - _lastTickTime;
    _lastTickTime = now;
    if (elapsed < Duration.zero) elapsed = Duration.zero;
    if (elapsed > _maxStep) elapsed = _maxStep;
    if (elapsed > Duration.zero) {
      final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      final force = position - down;
      final filtered = _inertia.apply(force.dx, force.dy, elapsed);
      final processed = Offset(filtered.x, filtered.y);
      final magnitude = processed.distance;
      if (magnitude > output.curve.deadZone) {
        final speed = output.curve.speedFor(magnitude);
        final velocity = processed / magnitude * speed;
        final source = controller.deviceSource;
        if (_isMiddleHeld) {
          _hasScrolled = true;
          _scroll(velocity, seconds, output, source);
        } else {
          source?.moveMouse(velocity.dx * seconds, velocity.dy * seconds);
        }
      }
    }
    _scheduleTick();
  }

  void _scroll(
    Offset velocity,
    double seconds,
    MousePointingStickOutput output,
    EmulatedInputSource? source,
  ) {
    if (source == null) return;
    final hasHorizontal =
        controller.devices?.mouse?.config.hasHorizontalWheel ?? false;
    final horizontal = hasHorizontal
        ? velocity.dx * seconds / output.scrollPixelsPerDetent
        : 0.0;
    // HID wheel signs: up and right are positive, screen Y is down.
    final vertical = -velocity.dy * seconds / output.scrollPixelsPerDetent;
    if (vertical == 0 && horizontal == 0) return;
    source.scrollMouse(vertical: vertical, horizontal: horizontal);
  }

  void _finishMouseTouch() {
    final output = _mouseOutput;
    if (output == null) return;
    if (output.enablePressToSelect &&
        !_hasExceededDeadZone &&
        !_isMiddleHeld &&
        _now - _downTime <= _pressToSelectWindow) {
      final source = controller.deviceSource;
      if (source != null) {
        source.pressMouseButton(MouseButton.left);
        _isLeftClickDown = true;
        _scheduleLeftRelease();
      }
    }
    _hasExceededDeadZone = false;
  }

  /// Takes a middle-button press for on-device scrolling.
  ///
  /// Returns false when this region does not handle the middle button, so the
  /// caller sends a plain middle button instead. The press reaches the host
  /// only on release, as a click when the stick never moved.
  @internal
  bool pressMiddle() {
    if (isDisposed || !handlesMiddleButton) return false;
    if (controller.devices?.mouse == null) return false;
    _middlePresses++;
    if (_middlePresses == 1) {
      _isMiddleHeld = true;
      _hasScrolled = false;
    }
    return true;
  }

  /// Releases a middle-button press taken by [pressMiddle].
  ///
  /// Without stick motion it sends a middle click, released after the
  /// controller's `minimumTapDuration`; after scrolling it sends nothing.
  @internal
  void releaseMiddle() {
    if (_middlePresses == 0) return;
    _middlePresses--;
    if (_middlePresses > 0) return;
    _isMiddleHeld = false;
    if (_hasScrolled || isDisposed) {
      _hasScrolled = false;
      return;
    }
    final source = controller.deviceSource;
    if (source == null) return;
    source.pressMouseButton(MouseButton.middle);
    _isMiddleClickDown = true;
    _scheduleMiddleRelease();
  }

  void _scheduleMiddleRelease() {
    _middleReleaseTimer?.cancel();
    _middleReleaseTimer = _schedule(controller.minimumTapDuration, () {
      _middleReleaseTimer = null;
      _releaseMiddleClick();
    });
  }

  void _scheduleLeftRelease() {
    _leftReleaseTimer?.cancel();
    _leftReleaseTimer = _schedule(controller.minimumTapDuration, () {
      _leftReleaseTimer = null;
      _releaseLeftClick();
    });
  }

  void _releaseMiddleClick() {
    _middleReleaseTimer?.cancel();
    _middleReleaseTimer = null;
    if (!_isMiddleClickDown) return;
    _isMiddleClickDown = false;
    controller.deviceSource?.releaseMouseButton(MouseButton.middle);
  }

  void _releaseLeftClick() {
    _leftReleaseTimer?.cancel();
    _leftReleaseTimer = null;
    if (!_isLeftClickDown) return;
    _isLeftClickDown = false;
    controller.deviceSource?.releaseMouseButton(MouseButton.left);
  }

  void _releaseEverything() {
    _releaseMiddleClick();
    _releaseLeftClick();
    _middlePresses = 0;
    _isMiddleHeld = false;
    _hasScrolled = false;
    _hasExceededDeadZone = false;
    _inertia.reset();
  }

  EmulationTimer? _schedule(Duration delay, void Function() callback) {
    final scheduler = controller.devices?.scheduler;
    if (scheduler != null) return scheduler.schedule(delay, callback);
    // Without devices there is no emulation time; the arrows still repeat on
    // an ordinary timer, as a hostless keyboard has no scheduler to borrow.
    return _TimerEmulationTimer(Timer(delay, callback));
  }

  void _releaseDim() {
    if (!_isDimmed) return;
    _isDimmed = false;
    // A region can be removed while the tree is locked, so the count is
    // released after the frame, as an alternates popup does.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => controller.decrementDimmedPopupCount(),
    );
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    direction: _direction,
    directions: _directions,
    downPosition: _downPosition,
    vector: _lean,
  );

  /// How far the nub leans towards the finger, up to a length of 1.
  Offset get _lean {
    final down = _downPosition;
    final position = _pointerPosition;
    if (down == null || position == null) return Offset.zero;
    final lean =
        (position - down) / (_fullLeanPixels * environment.scaleFactor);
    final length = lean.distance;
    return length > 1 ? lean / length : lean;
  }
}

/// An [EmulationTimer] around a plain [Timer], for a keyboard without devices.
class _TimerEmulationTimer implements EmulationTimer {
  _TimerEmulationTimer(this._timer);

  final Timer _timer;

  @override
  bool get isActive => _timer.isActive;

  @override
  void cancel() => _timer.cancel();
}
