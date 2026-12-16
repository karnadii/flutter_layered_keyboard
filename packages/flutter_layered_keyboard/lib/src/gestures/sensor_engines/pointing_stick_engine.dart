import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../devices/device_output.dart';
import '../../devices/mouse_button.dart';
import '../../devices/engines/hat_switch_composer.dart';
import '../../devices/engines/pointing_stick_transfer.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../sensor_direction.dart';
import 'direction_output.dart';
import 'motion_ticker.dart';
import 'sensor_contact.dart';
import 'sensor_engine.dart';

/// A small stick that moves the pointer, scrolls or runs directions while held.
///
/// For the pointer and the wheel it integrates a TrackPoint-like curve over
/// scheduler ticks. A pointer stick scrolls instead while the middle button is
/// held, when the sensor scrolls on the device. While it runs directions it
/// dims the keyboard.
///
/// It releases everything it holds on lift, cancel, a forced end, disposal and
/// an app pause.
final class PointingStickEngine extends SensorEngine {
  /// Creates a pointing stick engine for the sensor of [context].
  PointingStickEngine({required super.context});

  /// The longest touch that still presses the stick.
  static const Duration _pressWindow = Duration(milliseconds: 200);

  /// The finger travel that leans the nub all the way, at scale 1.
  static const double _fullLeanPixels = 36;

  NegativeInertiaFilter _inertia = NegativeInertiaFilter();

  Offset? _downPosition;
  Offset? _pointerPosition;

  /// The same points in the sensor's own frame, for directions and
  /// motion: a turned stick's up is its own up.
  Offset? _downLocalPosition;
  Offset? _pointerLocalPosition;
  int? _primaryPointer;
  Duration _downTime = Duration.zero;
  Duration _lastTimeStamp = Duration.zero;

  // Directions.
  late final DirectionOutput _output = DirectionOutput(
    context: context,
    defaultRepeat: DirectionRepeat.pulsed,
    pulseInterval: _pulseInterval,
  );
  bool _isDimmed = false;

  // Pointer and wheel.
  late final MotionTicker _ticker = MotionTicker(context, _move);
  bool _hasLeftRest = false;
  int _middlePresses = 0;
  bool _isMiddleHeld = false;
  bool _hasScrolled = false;
  bool _isMiddleClickDown = false;
  Timer? _middleReleaseTimer;

  PointingStickSensor get _sensor => sensor as PointingStickSensor;

  bool get _isMoving => _movesSomething(binding);

  static bool _movesSomething(SensorBinding? binding) =>
      binding is MouseMotionBinding || binding is ScrollMotionBinding;

  // The pointer, the wheel and the directions each go on without a jump, but
  // not into one another.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) =>
      _movesSomething(from) && _movesSomething(to) ||
      from is DirectionBinding && to is DirectionBinding;

  /// Whether this stick takes the middle button.
  ///
  /// It does when it moves the pointer or the wheel and scrolls on the device.
  bool get handlesMiddleButton =>
      _isMoving && _sensor.middleButton == MiddleButtonScrolling.onDevice;

  @override
  void onSequenceStart(SensorContact contact) {
    _primaryPointer = contact.pointer;
    _downPosition = contact.globalPosition;
    _pointerPosition = contact.globalPosition;
    _downLocalPosition = contact.localPosition;
    _pointerLocalPosition = contact.localPosition;
    _lastTimeStamp = contact.timeStamp;
    _downTime = _lastTimeStamp;
    _hasLeftRest = false;
    _inertia = NegativeInertiaFilter(factor: _sensor.negativeInertia);
    if (_isMoving) _ticker.start();
    _syncDim();
  }

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final down = _downLocalPosition;
    if (down == null) return;
    _pointerPosition = contact.globalPosition;
    _pointerLocalPosition = contact.localPosition;
    _lastTimeStamp = contact.timeStamp;
    // The lean direction is the sensor's own: a turned stick reads its
    // up as its own up, while its distance is the same either way.
    final offset = contact.localPosition - down;
    final binding = this.binding;
    if (_isMoving) {
      if (offset.distance > _sensor.curve.deadZone) {
        _hasLeftRest = true;
        if (_isMiddleHeld) _hasScrolled = true;
      }
      // Motion may have been stopped by an app pause; the next move starts it
      // again from now.
      _ticker.start();
      return;
    }
    if (offset.distance > _sensor.directionDeadZone) _hasLeftRest = true;
    if (binding is! DirectionBinding) return;
    _output.update(
      offset.distance <= _sensor.directionDeadZone
          ? const {}
          : DPadSectors(
              directions: _sensor.directions,
            ).resolve(offset.dx, offset.dy).map(SensorDirection.ofDPad).toSet(),
      binding,
      feedback,
      timeStamp: contact.timeStamp,
    );
  }

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) {
    if (!isLast) return;
    _lastTimeStamp = contact.timeStamp;
    // A flick can be over before any move is reported, so the lift is the only
    // sign of it.
    if (binding is DirectionBinding && !_hasLeftRest) {
      onPointerMove(contact, contact);
    }
    if (!_hasLeftRest &&
        !_isMiddleHeld &&
        maxPointers == 1 &&
        _lastTimeStamp - _downTime <= _pressWindow) {
      tapPressKey();
    }
  }

  @override
  void onSequenceEnd() {
    _output.stop();
    _ticker.stop();
    _primaryPointer = null;
    _downPosition = null;
    _pointerPosition = null;
    _downLocalPosition = null;
    _pointerLocalPosition = null;
    _hasLeftRest = false;
    _releaseDim();
    // Contacts are still held when the keyboard goes away: nothing may stay
    // held.
    if (hasContacts) _releaseMouse();
  }

  @override
  void onDetach() {
    _output.pause();
    _releaseDim();
  }

  @override
  void onAttach() {
    _output.resume(feedback);
    _syncDim();
  }

  void _syncDim() {
    if (_isDimmed || !isSequenceActive || binding is! DirectionBinding) return;
    _isDimmed = true;
    internals.incrementDimmedPopupCount();
  }

  double get _distance {
    final down = _downPosition;
    final position = _pointerPosition;
    if (down == null || position == null) return 0;
    return (position - down).distance;
  }

  @override
  void releaseAll() {
    super.releaseAll();
    _output.stop();
    _ticker.stop();
    _releaseMouse();
  }

  @override
  void onDispose() {
    _output.stop();
    _ticker.stop();
    _releaseMouse();
    _releaseDim();
  }

  /// The wait between repeats, shorter the further the stick leans.
  Duration _pulseInterval() {
    Duration positive(Duration interval) =>
        interval > Duration.zero ? interval : const Duration(microseconds: 1);
    final distance = _distance;
    final slow = _sensor.slowRepeatDistance;
    final fast = _sensor.fastRepeatDistance;
    if (distance <= slow) return positive(_sensor.slowRepeatInterval);
    // Validation rejects equal distances, but a release build never divides by
    // zero.
    if (distance >= fast || fast <= slow) {
      return positive(_sensor.fastRepeatInterval);
    }
    final t = (distance - slow) / (fast - slow);
    final slowMicros = _sensor.slowRepeatInterval.inMicroseconds;
    final fastMicros = _sensor.fastRepeatInterval.inMicroseconds;
    final micros = slowMicros + (fastMicros - slowMicros) * t;
    return Duration(microseconds: math.max(1, micros.round()));
  }

  void _move(Duration elapsed) {
    final down = _downLocalPosition;
    final position = _pointerLocalPosition;
    if (down == null || position == null) return;
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final force = position - down;
    final filtered = _inertia.apply(force.dx, force.dy, elapsed);
    final processed = Offset(filtered.x, filtered.y);
    final magnitude = processed.distance;
    if (magnitude <= _sensor.curve.deadZone) return;
    final velocity = processed / magnitude * _sensor.curve.speedFor(magnitude);
    final output = context.deviceOutput;
    switch (binding) {
      case ScrollMotionBinding(:final speed):
        if (_isMiddleHeld) _hasScrolled = true;
        _scroll(velocity * speed, seconds, output);
      case MouseMotionBinding() when _isMiddleHeld:
        _hasScrolled = true;
        _scroll(velocity, seconds, output);
      case MouseMotionBinding(:final speed):
        final delta = velocity * speed * seconds;
        output?.moveMouse(delta.dx, delta.dy);
      default:
        break;
    }
  }

  void _scroll(Offset velocity, double seconds, DeviceOutput? output) {
    if (output == null) return;
    final hasHorizontal = output.hasHorizontalWheel;
    final horizontal = hasHorizontal
        ? velocity.dx * seconds / _sensor.scrollPixelsPerDetent
        : 0.0;
    // HID wheel signs: up and right are positive, screen Y is down.
    final vertical = -velocity.dy * seconds / _sensor.scrollPixelsPerDetent;
    if (vertical == 0 && horizontal == 0) return;
    output.scrollMouse(vertical: vertical, horizontal: horizontal);
  }

  /// Takes a middle-button press for on-device scrolling.
  ///
  /// Returns false when this stick does not handle the middle button, so the
  /// caller sends a plain middle button instead. The press reaches the host
  /// only on release, as a click when the stick never moved.
  @internal
  bool pressMiddle() {
    if (isDisposed || !handlesMiddleButton) return false;
    if ((context.deviceOutput?.mouseButtonCount ?? 0) == 0) return false;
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
    final output = context.deviceOutput;
    if (output == null) return;
    output.pressMouseButton(MouseButton.middle);
    _isMiddleClickDown = true;
    _scheduleMiddleRelease();
  }

  void _scheduleMiddleRelease() {
    _middleReleaseTimer?.cancel();
    _middleReleaseTimer = Timer(
      internals.minimumTapDuration,
      _releaseMiddleClick,
    );
  }

  void _releaseMiddleClick() {
    _middleReleaseTimer?.cancel();
    _middleReleaseTimer = null;
    if (!_isMiddleClickDown) return;
    _isMiddleClickDown = false;
    context.deviceOutput?.releaseMouseButton(MouseButton.middle);
  }

  void _releaseMouse() {
    _releaseMiddleClick();
    _middlePresses = 0;
    _isMiddleHeld = false;
    _hasScrolled = false;
    _hasLeftRest = false;
    _inertia.reset();
  }

  void _releaseDim() {
    if (!_isDimmed) return;
    _isDimmed = false;
    // A sensor can be removed while the tree is locked, so the count is
    // released after the frame, as an alternates popup does.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => internals.decrementDimmedPopupCount(),
    );
  }

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(
    direction: _output.directions.length == 1
        ? _output.directions.single
        : null,
    directions: _output.directions,
    downPosition: _downPosition,
    vector: _lean,
  );

  /// How far the nub leans towards the finger, up to a length of 1.
  ///
  /// In the sensor's own frame: the face that draws it turns with the
  /// sensor, so the lean lands where the finger leans.
  Offset get _lean {
    final down = _downLocalPosition;
    final position = _pointerLocalPosition;
    if (down == null || position == null) return Offset.zero;
    final lean =
        (position - down) / (_fullLeanPixels * environment.scaleFactor);
    final length = lean.distance;
    return length > 1 ? lean / length : lean;
  }
}
