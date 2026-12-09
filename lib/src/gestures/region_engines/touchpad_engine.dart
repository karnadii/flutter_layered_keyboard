import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;

import '../../devices/emulated_mouse.dart';
import '../../devices/emulation_time.dart';
import '../../devices/engines/scroll_axis_lock.dart';
import '../../devices/engines/scroll_coasting.dart';
import '../../devices/engines/swipe_detector.dart';
import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_region.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// One finger on the touchpad.
class _Finger {
  _Finger({
    required this.downPosition,
    required this.position,
    required this.isInZone,
  }) : hasLandedInZone = isInZone;

  final Offset downPosition;
  Offset position;
  bool isInZone;

  /// Whether the finger went down in the clickpad zone.
  final bool hasLandedInZone;

  /// A thumb resting on the button area: it went down in the zone and is
  /// still there. It neither moves nor counts as a finger of a gesture, as on
  /// a real clickpad. A finger that slides into the zone keeps working.
  bool get isResting => hasLandedInZone && isInZone;

  Offset get travel => position - downPosition;
}

/// A touchpad in mouse, scroll or multi-touch mode.
///
/// Mouse mode moves the pointer and scrolls with two fingers. Scroll mode
/// scrolls with any finger count. Multi-touch mode forwards every finger to
/// the emulated touchpad. Taps, swipes and the clickpad zone are recognised
/// from the contacts, and every button it presses is released again on lift,
/// cancel, a forced end, disposal or an app pause.
final class TouchpadEngine extends RegionEngine {
  /// Creates a touchpad engine for [region].
  TouchpadEngine({
    required super.regionId,
    required super.controller,
    required TouchpadRegion super.region,
  });

  static const Duration _coastTick = Duration(milliseconds: 16);
  static const double _coastMinSpeed = 80;

  final Map<int, _Finger> _fingers = {};
  final ScrollAxisLock _axisLock = ScrollAxisLock();
  final ScrollCoasting _coasting = ScrollCoasting();
  final SwipeDetector _swipe = SwipeDetector();

  int _maxFingers = 0;
  int _tapFingers = 0;
  bool _isTapCandidate = false;
  bool _isLandingGraceOpen = false;
  bool _isLiftLocked = false;
  bool _isDragPending = false;
  bool _isDragging = false;
  bool _isDragLocked = false;

  EmulationTimer? _landingTimer;
  EmulationTimer? _tapTimer;
  EmulationTimer? _tapReleaseTimer;
  EmulationTimer? _dragDecisionTimer;
  EmulationTimer? _coastTimer;

  MouseButton? _heldButton;
  MouseButton? _pendingTapButton;

  WheelDetents? _scrollX;
  WheelDetents? _scrollY;
  Offset _scrollTravel = Offset.zero;
  Offset _scrollVelocity = Offset.zero;
  Duration _lastScrollTime = Duration.zero;
  bool _hasScrollStarted = false;

  Axis? _edgeAxis;

  bool _isClickHeld = false;
  MouseButton? _clickButton;
  bool _clickUsesTouchpadButton = false;

  TouchpadRegion get _region => switch (region) {
    TouchpadRegion region => region,
    _ => const TouchpadRegion(),
  };

  TouchpadMode get _mode => _region.mode;

  MouseTouchpadMode? get _mouseMode => switch (_mode) {
    MouseTouchpadMode mode => mode,
    _ => null,
  };

  TouchpadScrolling get _scrolling => switch (_mode) {
    MouseTouchpadMode(:final scrolling) => scrolling,
    ScrollTouchpadMode(:final scrolling) => scrolling,
    MultiTouchTouchpadMode() => const TouchpadScrolling(),
  };

  TouchpadTapButtons get _tapButtons => switch (_mode) {
    MouseTouchpadMode(:final tapButtons) => tapButtons,
    ScrollTouchpadMode(:final tapButtons) => tapButtons,
    MultiTouchTouchpadMode() => TouchpadTapButtons.none,
  };

  Duration get _tapTimeout =>
      _mouseMode?.tapTimeout ?? const Duration(milliseconds: 180);

  Duration get _landingGrace =>
      _mouseMode?.landingGrace ?? const Duration(milliseconds: 35);

  double get _tapSlop => _mouseMode?.tapSlop ?? 18;

  bool get _isMultiTouch => _mode is MultiTouchTouchpadMode;

  bool get _hasFingerInClickpadZone =>
      _fingers.values.any((finger) => finger.isInZone);

  int get _gestureFingerCount =>
      _fingers.values.where((finger) => !finger.isResting).length;

  EmulationTimer? _schedule(Duration delay, void Function() callback) =>
      controller.devices?.scheduler.schedule(delay, callback);

  @override
  void onSequenceStart(RegionContact contact) {
    _fingers.clear();
    _maxFingers = 1;
    _tapFingers = 1;
    _isTapCandidate = !_isMultiTouch;
    _isLiftLocked = false;
    _isDragPending = false;
    _isDragging = false;
    _scrollTravel = Offset.zero;
    _scrollVelocity = Offset.zero;
    _hasScrollStarted = false;
    _lastScrollTime = controller.devices?.clock.now ?? contact.timeStamp;
    _axisLock.reset();
    _swipe.reset();
    _scrollX = WheelDetents(detentPixels: _scrolling.detentPixels);
    _scrollY = WheelDetents(detentPixels: _scrolling.detentPixels);
    _stopCoasting();
    _addFinger(contact);
    _edgeAxis = _resolveEdgeAxis(contact);
    if (_isMultiTouch) {
      _feedTouchpadDown(contact);
      return;
    }
    if (_dragDecisionTimer != null) {
      // The second touch of a tap-and-drag: hold the button now and move on
      // the next motion.
      _dragDecisionTimer?.cancel();
      _dragDecisionTimer = null;
      _isDragPending = true;
      final button = _pendingTapButton ?? MouseButton.left;
      _pendingTapButton = null;
      _pressHeldButton(button);
    }
    _isLandingGraceOpen = _landingGrace > Duration.zero;
    if (_isLandingGraceOpen) {
      _landingTimer = _schedule(_landingGrace, () {
        _landingTimer = null;
        _isLandingGraceOpen = false;
      });
    }
    if (_tapTimeout > Duration.zero) {
      _tapTimer = _schedule(_tapTimeout, () {
        _tapTimer = null;
        _isTapCandidate = false;
      });
    }
  }

  @override
  void onPointerDown(RegionContact contact) {
    _addFinger(contact);
    if (_gestureFingerCount >= 2) {
      _isLiftLocked = true;
      _edgeAxis = null;
    }
    if (_isMultiTouch) {
      _feedTouchpadDown(contact);
      return;
    }
    if (_isLandingGraceOpen && _fingers.length == _tapFingers + 1) {
      _tapFingers = _fingers.length;
    } else if (_fingers.length > _tapFingers) {
      _isTapCandidate = false;
    }
    if (_fingers.length == 3) {
      _swipe.reset();
      for (final entry in _fingers.entries) {
        _swipe.start(
          entry.key,
          entry.value.position.dx,
          entry.value.position.dy,
        );
      }
    } else if (_fingers.length == 4) {
      _swipe.start(
        contact.pointer,
        contact.localPosition.dx,
        contact.localPosition.dy,
      );
    } else if (_fingers.length > 4) {
      _swipe.reset();
    }
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    final finger = _fingers[contact.pointer];
    if (finger == null) return;
    finger.position = contact.localPosition;
    if (_isMultiTouch) {
      _feedTouchpadMove(contact);
      return;
    }
    _updateZone(finger, contact.regionRect);
    if (_isTapCandidate &&
        !_isDragPending &&
        finger.travel.distance > _tapSlop) {
      _isTapCandidate = false;
    }
    switch (_mode) {
      case MouseTouchpadMode():
        _handleMouseMove(contact, finger, previous);
      case ScrollTouchpadMode():
        _scrollBy(
          contact.delta / _fingers.length.toDouble(),
          contact.timeStamp,
        );
      case MultiTouchTouchpadMode():
        break;
    }
  }

  void _handleMouseMove(
    RegionContact contact,
    _Finger finger,
    RegionContact previous,
  ) {
    final mouseMode = _mouseMode;
    if (mouseMode == null) return;
    if (finger.isResting) return;
    final count = _gestureFingerCount;
    if (count >= 3) {
      _trackSwipe(contact);
      return;
    }
    if (count == 2) {
      _scrollBy(contact.delta / 2, contact.timeStamp);
      return;
    }
    if (_isLiftLocked) return;
    if (_isLandingGraceOpen) return;
    final edgeAxis = _edgeAxis;
    if (edgeAxis != null) {
      _scrollEdge(contact.delta, edgeAxis);
      return;
    }
    if (_isTapCandidate && finger.travel.distance <= _tapSlop) return;
    var delta = contact.delta * mouseMode.sensitivity;
    final acceleration = mouseMode.acceleration;
    if (acceleration != null) {
      final elapsed = contact.timeStamp - previous.timeStamp;
      final seconds = math.max(
        elapsed.inMicroseconds / Duration.microsecondsPerSecond,
        0.001,
      );
      delta *= acceleration.gainFor(delta.distance / seconds);
    }
    if (_isDragPending && finger.travel.distance > _tapSlop) {
      _isDragging = true;
    }
    controller.deviceSource?.moveMouse(delta.dx, delta.dy);
  }

  void _scrollBy(Offset meanDelta, Duration timeStamp) {
    if (meanDelta == Offset.zero) return;
    final now = controller.devices?.clock.now ?? timeStamp;
    final elapsed = now - _lastScrollTime;
    if (elapsed > Duration.zero &&
        elapsed < const Duration(milliseconds: 100)) {
      _scrollVelocity =
          meanDelta / (elapsed.inMicroseconds / Duration.microsecondsPerSecond);
    }
    _lastScrollTime = now;

    _scrollTravel += meanDelta;
    var delta = meanDelta;
    if (!_hasScrollStarted) {
      // A tap's jitter must not scroll, but once the travel passes the slop
      // the whole travel counts, so no detents are lost.
      if (_scrollTravel.distance <= _tapSlop) return;
      _hasScrollStarted = true;
      delta = _scrollTravel;
      _scrollTravel = Offset.zero;
    }

    final scrolling = _scrolling;
    var travel = Offset(delta.dx, -delta.dy);
    if (scrolling.isNaturalScrolling) travel = -travel;
    final filtered = _axisLock.filter(travel.dx, travel.dy);
    _emitScroll(filtered.x, filtered.y);
  }

  void _scrollEdge(Offset delta, Axis edgeAxis) {
    final scrolling = _scrolling;
    switch (edgeAxis) {
      case Axis.vertical:
        var travel = -delta.dy;
        if (scrolling.isNaturalScrolling) travel = -travel;
        _emitScroll(0, travel);
      case Axis.horizontal:
        var travel = delta.dx;
        if (scrolling.isNaturalScrolling) travel = -travel;
        _emitScroll(travel, 0);
    }
  }

  void _emitScroll(double x, double y) {
    final source = controller.deviceSource;
    if (source == null) return;
    final stepX = _scrollX?.add(x);
    final stepY = _scrollY?.add(y);
    final hasHorizontal =
        controller.devices?.mouse?.config.hasHorizontalWheel ?? false;
    final horizontal = hasHorizontal ? (stepX?.detents ?? 0) : 0.0;
    final vertical = stepY?.detents ?? 0.0;
    if (horizontal != 0 || vertical != 0) {
      source.scrollMouse(vertical: vertical, horizontal: horizontal);
    }
    final crossed = (stepY?.crossed.abs() ?? 0);
    for (var i = 0; i < crossed; i++) {
      environment.feedback.perform(KeyboardFeedbackType.wheelDetent);
    }
  }

  void _trackSwipe(RegionContact contact) {
    _swipe.move(
      contact.pointer,
      contact.localPosition.dx,
      contact.localPosition.dy,
    );
    final direction = _swipe.update();
    if (direction == null) return;
    final action = _actionForSwipe(_maxFingers >= 4 ? 4 : 3, direction);
    if (action == null) return;
    controller.tapKeyForOutput(
      KeyBinding(action: action, label: action.defaultLabel),
    );
  }

  KeyboardAction? _actionForSwipe(int fingers, SwipeDirection direction) {
    final swipes = _mouseMode?.swipes ?? SwipeShortcuts.none;
    if (fingers >= 4) {
      return switch (direction) {
        SwipeDirection.up => swipes.fourFingerUp,
        SwipeDirection.down => swipes.fourFingerDown,
        SwipeDirection.left => swipes.fourFingerLeft,
        SwipeDirection.right => swipes.fourFingerRight,
      };
    }
    return switch (direction) {
      SwipeDirection.up => swipes.threeFingerUp,
      SwipeDirection.down => swipes.threeFingerDown,
      SwipeDirection.left => swipes.threeFingerLeft,
      SwipeDirection.right => swipes.threeFingerRight,
    };
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    _fingers.remove(contact.pointer);
    if (_isMultiTouch) {
      controller.deviceSource?.touchUp(contact.pointer);
      return;
    }
    _swipe.end(contact.pointer);
    if (!isLast) return;
    _finishGesture(isCancelled: false);
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    _fingers.remove(contact.pointer);
    if (_isMultiTouch) {
      controller.deviceSource?.touchCancel(contact.pointer);
      return;
    }
    _swipe.end(contact.pointer);
    if (!isLast) return;
    _finishGesture(isCancelled: true);
  }

  void _finishGesture({required bool isCancelled}) {
    _landingTimer?.cancel();
    _landingTimer = null;
    _tapTimer?.cancel();
    _tapTimer = null;
    _isLandingGraceOpen = false;

    if (!isCancelled && _isDragPending && !_isDragging && _isTapCandidate) {
      // The second tap of a double tap: the press held since this touch went
      // down was the first click, and this lift adds the second.
      final button = _heldButton;
      _isDragPending = false;
      _releaseHeldButton();
      if (button != null) {
        _pressHeldButton(button);
        _scheduleHeldRelease();
      }
    } else if (!isCancelled &&
        _isTapCandidate &&
        _maxFingers <= 3 &&
        !_isDragPending &&
        !_isDragging) {
      _handleTap(_tapFingers);
    } else {
      _finishDrag();
      if (!isCancelled &&
          _scrolling.enableCoasting &&
          _scrollVelocity.distance > _coastMinSpeed) {
        _startCoasting();
      }
    }
    _isTapCandidate = false;
    _isLiftLocked = false;
    _edgeAxis = null;
    _axisLock.reset();
  }

  void _handleTap(int fingers) {
    if (_isDragLocked) {
      _isDragLocked = false;
      _releaseHeldButton();
      return;
    }
    final button = _tapButtons.buttonFor(fingers);
    if (button == null) return;
    if (fingers == 1 && (_mouseMode?.enableTapAndDrag ?? false)) {
      // The tap waits to see whether a drag follows, which is the documented
      // cost of tap-and-drag.
      _pendingTapButton = button;
      _dragDecisionTimer = _schedule(_tapTimeout, _startDelayedTap);
      return;
    }
    _pressHeldButton(button);
    _scheduleHeldRelease();
  }

  void _startDelayedTap() {
    _dragDecisionTimer = null;
    final button = _pendingTapButton;
    _pendingTapButton = null;
    if (button == null) return;
    _pressHeldButton(button);
    _scheduleHeldRelease();
  }

  void _finishDrag() {
    if (!_isDragPending && !_isDragging) return;
    final wasDragging = _isDragging;
    _isDragPending = false;
    _isDragging = false;
    if (wasDragging && (_mouseMode?.enableDragLock ?? false)) {
      _isDragLocked = true;
      return;
    }
    _releaseHeldButton();
  }

  void _pressHeldButton(MouseButton button) {
    if (_heldButton == button) return;
    _releaseHeldButton();
    controller.deviceSource?.pressMouseButton(button);
    environment.feedback.perform(KeyboardFeedbackType.press);
    _heldButton = button;
  }

  void _releaseHeldButton() {
    final button = _heldButton;
    _heldButton = null;
    _tapReleaseTimer?.cancel();
    _tapReleaseTimer = null;
    if (button == null) return;
    controller.deviceSource?.releaseMouseButton(button);
  }

  void _scheduleHeldRelease() {
    _tapReleaseTimer?.cancel();
    _tapReleaseTimer = _schedule(controller.minimumTapDuration, () {
      _tapReleaseTimer = null;
      _releaseHeldButton();
    });
  }

  void _startCoasting() {
    _coasting.start(
      velocityX: _scrollVelocity.dx,
      velocityY: _scrollVelocity.dy,
    );
    _scheduleCoastTick();
  }

  void _scheduleCoastTick() {
    _coastTimer?.cancel();
    _coastTimer = _schedule(_coastTick, _coastTickElapsed);
  }

  void _coastTickElapsed() {
    _coastTimer = null;
    if (!_coasting.isActive) return;
    final travel = _coasting.step();
    var hid = Offset(travel.x, -travel.y);
    if (_scrolling.isNaturalScrolling) hid = -hid;
    _emitScroll(hid.dx, hid.dy);
    if (_coasting.isActive) _scheduleCoastTick();
  }

  void _stopCoasting() {
    _coastTimer?.cancel();
    _coastTimer = null;
    _coasting.stop();
  }

  void _addFinger(RegionContact contact) {
    _fingers[contact.pointer] = _Finger(
      downPosition: contact.localPosition,
      position: contact.localPosition,
      isInZone: _isInClickpadZone(contact.localPosition, contact.regionRect),
    );
    _maxFingers = math.max(_maxFingers, _fingers.length);
  }

  void _updateZone(_Finger finger, Rect rect) {
    finger.isInZone = _isInClickpadZone(finger.position, rect);
  }

  bool _isInClickpadZone(Offset local, Rect rect) {
    final zone = _mouseMode?.clickpadZone;
    if (zone == null || rect.isEmpty) return false;
    return local.dx >= rect.width * (1 - zone.width) &&
        local.dy >= rect.height * (1 - zone.height);
  }

  Axis? _resolveEdgeAxis(RegionContact contact) {
    final edge = _mouseMode?.edgeScrolling;
    if (edge == null || _isMultiTouch) return null;
    final rect = contact.regionRect;
    if (rect.isEmpty) return null;
    final local = contact.localPosition;
    final hasHorizontal =
        controller.devices?.mouse?.config.hasHorizontalWheel ?? false;
    if (hasHorizontal && local.dy >= rect.height * (1 - edge.width)) {
      return Axis.horizontal;
    }
    if (local.dx >= rect.width * (1 - edge.width)) return Axis.vertical;
    return null;
  }

  void _feedTouchpadDown(RegionContact contact) {
    final rect = contact.regionRect;
    controller.deviceSource?.touchDown(
      contact.pointer,
      x: _normalised(contact.localPosition.dx, rect.width),
      y: _normalised(contact.localPosition.dy, rect.height),
      pressure: _pressureOf(contact),
      radius: _radiusOf(contact, rect),
    );
  }

  void _feedTouchpadMove(RegionContact contact) {
    final rect = contact.regionRect;
    controller.deviceSource?.touchMove(
      contact.pointer,
      x: _normalised(contact.localPosition.dx, rect.width),
      y: _normalised(contact.localPosition.dy, rect.height),
      pressure: _pressureOf(contact),
      radius: _radiusOf(contact, rect),
    );
  }

  static double _normalised(double value, double size) =>
      size <= 0 ? 0 : (value / size).clamp(0.0, 1.0);

  static double? _pressureOf(RegionContact contact) {
    if (!(contact.pressureMax > contact.pressureMin)) return null;
    return ((contact.pressure - contact.pressureMin) /
            (contact.pressureMax - contact.pressureMin))
        .clamp(0.0, 1.0);
  }

  static double? _radiusOf(RegionContact contact, Rect rect) {
    final size = math.min(rect.width, rect.height);
    if (contact.radiusMajor <= 0 || size <= 0) return null;
    return (contact.radiusMajor / size).clamp(0.0, 1.0);
  }

  /// Presses the button a click on this region sends.
  ///
  /// Mouse mode sends a left click, or a right one while a finger rests in the
  /// clickpad zone; multi-touch mode presses the touchpad button. Scroll mode
  /// has no click of its own, so it returns false and the caller falls back.
  @internal
  bool pressClick() {
    if (isDisposed) return false;
    if (_isClickHeld) return true;
    final source = controller.deviceSource;
    if (source == null) return false;
    switch (_mode) {
      case MouseTouchpadMode():
        final button = _hasFingerInClickpadZone
            ? MouseButton.right
            : MouseButton.left;
        source.pressMouseButton(button);
        _clickButton = button;
      case MultiTouchTouchpadMode():
        source.setTouchpadButton(true);
        _clickUsesTouchpadButton = true;
      case ScrollTouchpadMode():
        return false;
    }
    _isClickHeld = true;
    return true;
  }

  /// Releases what [pressClick] pressed, exactly.
  @internal
  void releaseClick() {
    if (!_isClickHeld) return;
    final source = controller.deviceSource;
    final button = _clickButton;
    if (button != null) source?.releaseMouseButton(button);
    if (_clickUsesTouchpadButton) source?.setTouchpadButton(false);
    _isClickHeld = false;
    _clickButton = null;
    _clickUsesTouchpadButton = false;
  }

  /// Performs a short left or right click for a screen reader.
  void click({bool isRight = false}) {
    final source = controller.deviceSource;
    if (source == null) return;
    if (_isMultiTouch) {
      source.setTouchpadButton(true);
      _schedule(
        controller.minimumTapDuration,
        () => source.setTouchpadButton(false),
      );
      return;
    }
    final button = isRight ? MouseButton.right : MouseButton.left;
    source.pressMouseButton(button);
    _schedule(
      controller.minimumTapDuration,
      () => source.releaseMouseButton(button),
    );
  }

  @override
  void onSequenceEnd() {
    if (hasContacts) {
      // A forced end, from a layer hand-over or the keyboard going away:
      // nothing may stay held.
      _cancelGestureTimers();
      _releaseEverything();
    }
    _fingers.clear();
    _swipe.reset();
    _axisLock.reset();
  }

  @override
  void releaseAll() {
    _cancelGestureTimers();
    _releaseEverything();
    _fingers.clear();
    _swipe.reset();
    _axisLock.reset();
    _isDragLocked = false;
    _isLiftLocked = false;
  }

  @override
  void onDispose() {
    _cancelGestureTimers();
    _releaseEverything();
  }

  void _cancelGestureTimers() {
    _landingTimer?.cancel();
    _landingTimer = null;
    _tapTimer?.cancel();
    _tapTimer = null;
    _tapReleaseTimer?.cancel();
    _tapReleaseTimer = null;
    _dragDecisionTimer?.cancel();
    _dragDecisionTimer = null;
    _isLandingGraceOpen = false;
  }

  void _releaseEverything() {
    _stopCoasting();
    if (_isMultiTouch) {
      // A forced end is no lift: the contacts are not confident, so the host
      // aborts a pending tap.
      for (final pointer in _fingers.keys.toList()) {
        controller.deviceSource?.touchCancel(pointer);
      }
    }
    _releaseHeldButton();
    releaseClick();
    _pendingTapButton = null;
    _isDragPending = false;
    _isDragging = false;
    _isDragLocked = false;
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    detentFraction: _scrollY?.fraction ?? 0,
    fingers: {
      for (final contact in contacts.values)
        contact.pointer: contact.localPosition,
    },
    edgeScrollAxis: _edgeAxis,
  );
}
