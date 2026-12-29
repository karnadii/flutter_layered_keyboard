import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

import '../../devices/device_output.dart' show TouchpadContactDetails;
import '../../devices/mouse_button.dart';
import '../../devices/engines/finger_transform.dart';
import '../../devices/engines/scroll_axis_lock.dart';
import '../../devices/engines/scroll_coasting.dart';
import '../../devices/engines/swipe_detector.dart';
import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../../models/sensor_event.dart';
import '../../models/touchpad_options.dart';
import 'sensor_contact.dart';
import 'sensor_engine.dart';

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

/// A touchpad that moves the pointer, scrolls or forwards its fingers.
///
/// What one finger does is up to the binding, and two fingers scroll. With
/// [TouchpadMotion.multiTouch] every finger goes to the emulated touchpad
/// instead. Taps, swipes and the clickpad zone are recognised from the
/// contacts, and every button it presses is released again on lift, cancel, a
/// forced end, disposal or an app pause.
///
/// Several fingers do one thing at a time. What they do is decided from their
/// first motion and kept until one lifts; the rest of the touch then does
/// nothing until another finger lands. The action is the one of the layer that
/// is active when it runs.
final class TouchpadEngine extends SensorEngine {
  /// Creates a touchpad engine for the sensor of [context].
  TouchpadEngine({required super.context});

  static const Duration _coastTick = Duration(milliseconds: 16);
  static const double _coastMinSpeed = 80;

  /// How soon a second two-finger tap must follow to be a double tap.
  static const Duration _doubleTapTimeout = Duration(milliseconds: 300);

  /// The motion, past the one that started it, that runs the one action of a
  /// gesture.
  static const double _actionTravel = 30;

  /// The part of the pad at the right where an edge swipe starts.
  static const double _edgeSwipeWidth = 0.1;

  final Map<int, _Finger> _fingers = {};
  final ScrollAxisLock _axisLock = ScrollAxisLock();
  final ScrollCoasting _coasting = ScrollCoasting();
  final SwipeDetector _swipe = SwipeDetector();
  final FingerTransform _transform = FingerTransform();

  /// The pointers [_transform] measures.
  Set<int> _transformPointers = const {};

  /// What two fingers do, or null while that is open.
  TwoFingerMotion? _motion;

  /// The gesture that is reported now.
  TouchpadGestureKind? _gesture;
  int _gestureFingers = 0;

  /// Whether a gesture ended and the fingers that are left do nothing.
  bool _isGestureSpent = false;

  /// Whether the gesture already ran its one action.
  bool _hasGestureActed = false;
  bool _isEdgeSwipe = false;
  bool _isThreeFingerDragging = false;
  bool _isZoomKeyHeld = false;

  /// How the pinch that is going on zooms.
  TouchpadZoom _zoomKind = const TouchpadZoom.none();

  /// The scale and turn up to which the output was sent.
  double _sentScale = 1;
  double _sentRotation = 0;

  Duration? _lastOneFingerTap;
  Timer? _oneFingerTapTimer;
  Duration? _lastTwoFingerTap;
  Timer? _twoFingerTapTimer;

  int _maxFingers = 0;
  int _tapFingers = 0;
  bool _isTapCandidate = false;
  bool _isLandingGraceOpen = false;
  bool _isLiftLocked = false;
  bool _isDragPending = false;
  bool _isDragging = false;
  bool _isDragLocked = false;

  Timer? _landingTimer;
  Timer? _tapTimer;
  Timer? _tapReleaseTimer;
  Timer? _dragDecisionTimer;
  Timer? _coastTimer;
  Timer? _clickReleaseTimer;
  void Function()? _pendingClickRelease;

  MouseButton? _heldButton;
  MouseButton? _pendingTapButton;

  WheelDetents? _scrollX;
  WheelDetents? _scrollY;
  Offset _scrollTravel = Offset.zero;
  Offset _scrollVelocity = Offset.zero;
  Duration _lastScrollTime = Duration.zero;

  /// The scroll travel reported with the time stamp [_lastScrollTime], and how
  /// long after the one before that was.
  Offset _frameTravel = Offset.zero;
  Duration _frameElapsed = Duration.zero;

  /// How long after the last move a lift still throws the page on.
  static const Duration _coastWindow = Duration(milliseconds: 50);
  bool _hasScrollStarted = false;

  Axis? _edgeAxis;

  bool _isClickHeld = false;
  MouseButton? _clickButton;
  bool _clickUsesTouchpadButton = false;

  TouchpadSensor get _sensor => sensor as TouchpadSensor;

  static const TouchpadBinding _inert = TouchpadBinding(
    motion: TouchpadMotion.none,
    speed: 1,
    tapButtons: TouchpadTapButtons.none,
    zoom: TouchpadZoom.none(),
  );

  static TouchpadBinding _complete(SensorBinding? binding) => switch (binding) {
    TouchpadBinding() => binding.over(TouchpadBinding.standard),
    _ => _inert,
  };

  SensorBinding? _completedFrom;
  TouchpadBinding _completed = _inert;

  /// What the touchpad does now, with no part left open.
  TouchpadBinding get _binding {
    final binding = this.binding;
    if (!identical(binding, _completedFrom)) {
      _completedFrom = binding;
      _completed = _complete(binding);
    }
    return _completed;
  }

  // The host recognises multi-touch gestures from whole touches, so those
  // neither begin nor end halfway.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) =>
      _complete(from).motion != TouchpadMotion.multiTouch &&
      _complete(to).motion != TouchpadMotion.multiTouch;

  TouchpadScrolling get _scrolling => _sensor.scrolling;

  Duration get _tapTimeout => _sensor.tapTimeout;

  Duration get _landingGrace => _sensor.landingGrace;

  double get _tapSlop => _sensor.tapSlop;

  bool get _isMultiTouch => _binding.motion == TouchpadMotion.multiTouch;

  /// Whether [action] does something. A no-op only hides a lower layer's.
  static bool _isSet(KeyboardAction? action) =>
      action != null && action is! NoopAction;

  bool get _hasFingerInClickpadZone =>
      _fingers.values.any((finger) => finger.isInZone);

  int get _gestureFingerCount =>
      _fingers.values.where((finger) => !finger.isResting).length;

  Timer _schedule(Duration delay, void Function() callback) =>
      Timer(delay, callback);

  @override
  void onSequenceStart(SensorContact contact) {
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
    _lastScrollTime = contact.timeStamp;
    _axisLock.reset();
    _swipe.reset();
    _resetGesture();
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
    } else if (_oneFingerTapTimer != null && _sensor.enableTapAndDrag) {
      // The second touch of a gated tap: it may still become a double tap
      // or a drag, so the button waits until the finger actually drags.
      _oneFingerTapTimer?.cancel();
      _oneFingerTapTimer = null;
      _isDragPending = true;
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
  void onPointerDown(SensorContact contact) {
    _addFinger(contact);
    if (!_isMultiTouch) {
      _endGesture(TouchpadGesturePhase.cancel);
      // Another finger makes it a new gesture.
      _isGestureSpent = false;
      _transformPointers = const {};
    }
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
    } else if (_fingers.length > 3) {
      _swipe.start(
        contact.pointer,
        contact.localPosition.dx,
        contact.localPosition.dy,
      );
    }
  }

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) {
    final finger = _fingers[contact.pointer];
    if (finger == null) return;
    finger.position = contact.localPosition;
    if (_isMultiTouch) {
      _feedTouchpadMove(contact);
      return;
    }
    _updateZone(finger, contact.sensorRect);
    if (_isTapCandidate &&
        !_isDragPending &&
        finger.travel.distance > _tapSlop) {
      _isTapCandidate = false;
    }
    if (finger.isResting) return;
    final count = _gestureFingerCount;
    if (count >= 2) {
      _measureFingers(contact);
      if (_isGestureSpent) return;
      if (count == 2) {
        _handleTwoFingers(contact);
      } else if (count == 3 && _sensor.enableThreeFingerDrag) {
        _dragWithThreeFingers(contact, previous);
      } else {
        _handleManyFingers(contact, count);
      }
      return;
    }
    if (_isLiftLocked) return;
    if (_isLandingGraceOpen) return;
    final edgeAxis = _edgeAxis;
    if (edgeAxis != null) {
      _scrollEdge(contact.delta, edgeAxis);
      return;
    }
    switch (_binding.motion) {
      case TouchpadMotion.scroll:
        _scrollBy(contact.delta, contact.timeStamp);
      case TouchpadMotion.pointer:
        _movePointer(contact, finger, previous);
      case TouchpadMotion.none || TouchpadMotion.multiTouch || null:
        break;
    }
  }

  void _movePointer(
    SensorContact contact,
    _Finger finger,
    SensorContact previous,
  ) {
    if (_isTapCandidate && finger.travel.distance <= _tapSlop) return;
    final delta = _pointerDelta(contact, previous);
    if (_isDragPending && finger.travel.distance > _tapSlop) {
      if (!_isDragging) {
        _isDragging = true;
        // A gated tap presses only once the drag is real.
        if (_pendingTapButton != null) {
          _pressHeldButton(_pendingTapButton!);
          _pendingTapButton = null;
        }
      }
    }
    context.deviceOutput?.moveMouse(delta.dx, delta.dy);
  }

  Offset _pointerDelta(SensorContact contact, SensorContact previous) {
    var delta = contact.delta * _sensor.sensitivity * (_binding.speed ?? 1);
    final acceleration = _sensor.acceleration;
    if (acceleration != null) {
      final elapsed = contact.timeStamp - previous.timeStamp;
      final seconds = math.max(
        elapsed.inMicroseconds / Duration.microsecondsPerSecond,
        0.001,
      );
      delta *= acceleration.gainFor(delta.distance / seconds);
    }
    return delta;
  }

  /// Feeds [contact] to the transform, which starts again when the fingers
  /// that take part are not the same as before.
  void _measureFingers(SensorContact contact) {
    final pointers = {
      for (final entry in _fingers.entries)
        if (!entry.value.isResting) entry.key,
    };
    if (setEquals(pointers, _transformPointers)) {
      final position = contact.localPosition;
      _transform.move(contact.pointer, position.dx, position.dy);
      return;
    }
    _endGesture(TouchpadGesturePhase.cancel);
    _transformPointers = pointers;
    _restartTransform(moved: contact);
    _motion = null;
    _hasScrollStarted = false;
    _scrollTravel = Offset.zero;
  }

  /// Measures from where the fingers are now, or from before the move of
  /// [moved].
  void _restartTransform({SensorContact? moved}) {
    _transform.start({
      for (final pointer in _transformPointers)
        if (_fingers[pointer] case final finger?)
          pointer: (x: finger.position.dx, y: finger.position.dy),
    });
    if (moved == null) return;
    final end = moved.localPosition;
    final start = end - moved.delta;
    _transform
      ..place(moved.pointer, start.dx, start.dy)
      ..move(moved.pointer, end.dx, end.dy);
  }

  void _handleTwoFingers(SensorContact contact) {
    if (_motion == null) {
      _motion = classifyTwoFingers(_transform, slop: _tapSlop);
      switch (_motion) {
        case TwoFingerMotion.pinch:
          _startGesture(TouchpadGestureKind.pinch, 2);
          _startZoom();
          return;
        case TwoFingerMotion.rotate:
          _startGesture(TouchpadGestureKind.rotate, 2);
          return;
        case TwoFingerMotion.scroll:
          if (_isTwoFingerSwipe(contact.sensorRect)) {
            _startGesture(TouchpadGestureKind.swipe, 2);
            return;
          }
        case null:
          break;
      }
    }
    switch (_gesture) {
      case TouchpadGestureKind.pinch:
        _reportGesture(TouchpadGesturePhase.update);
        _zoom();
      case TouchpadGestureKind.rotate:
        _reportGesture(TouchpadGesturePhase.update);
        _rotate();
      case TouchpadGestureKind.swipe:
        _reportGesture(TouchpadGesturePhase.update);
        _swipeWithTwoFingers();
      case TouchpadGestureKind.doubleTap || null:
        _scrollBy(contact.delta / 2, contact.timeStamp);
    }
  }

  /// Whether the motion that just started swipes instead of scrolling.
  bool _isTwoFingerSwipe(Rect rect) {
    final travel = _transform.travel;
    if (travel.x.abs() <= travel.y.abs()) return false;
    final edge = rect.width * (1 - _edgeSwipeWidth);
    _isEdgeSwipe =
        _isSet(_binding.rightEdgeSwipe) &&
        travel.x < 0 &&
        _transformPointers.any(
          (pointer) => (_fingers[pointer]?.downPosition.dx ?? 0) >= edge,
        );
    return _isEdgeSwipe ||
        _isSet(_binding.twoFingerLeft) ||
        _isSet(_binding.twoFingerRight);
  }

  void _swipeWithTwoFingers() {
    final travel = _transform.travel.x;
    if (_hasGestureActed || travel.abs() < _actionTravel) return;
    _hasGestureActed = true;
    if (_isEdgeSwipe) {
      if (travel < 0) _run(_binding.rightEdgeSwipe);
      return;
    }
    _run(travel < 0 ? _binding.twoFingerLeft : _binding.twoFingerRight);
  }

  void _handleManyFingers(SensorContact contact, int count) {
    if (_gesture == null) {
      final travel = _transform.travel;
      final travelled = Offset(travel.x, travel.y).distance;
      final spread = _transform.spread.abs();
      final isSpreading = spread > _tapSlop && spread > 1.5 * travelled;
      if (count >= 4 && isSpreading) {
        // Fingers report one after the other, so a swipe looks like a spread
        // until all of them have moved.
        if (_transform.hasEveryFingerMoved || _transform.mostMoves >= 4) {
          _startGesture(TouchpadGestureKind.pinch, count);
          return;
        }
      } else if (travelled > _tapSlop) {
        _startGesture(TouchpadGestureKind.swipe, count);
      }
    } else {
      _reportGesture(TouchpadGesturePhase.update);
    }
    if (_gesture != TouchpadGestureKind.pinch) {
      _trackSwipe(contact);
      return;
    }
    final spread = _transform.spread;
    if (_hasGestureActed || spread.abs() < _actionTravel) return;
    _hasGestureActed = true;
    _run(spread < 0 ? _binding.fourFingerPinch : _binding.fourFingerSpread);
  }

  void _dragWithThreeFingers(SensorContact contact, SensorContact previous) {
    if (!_isThreeFingerDragging) {
      final travel = _transform.travel;
      if (Offset(travel.x, travel.y).distance <= _tapSlop) return;
      _isThreeFingerDragging = true;
      _isTapCandidate = false;
      _pressHeldButton(MouseButton.left);
    }
    final delta = _pointerDelta(contact, previous) / 3;
    context.deviceOutput?.moveMouse(delta.dx, delta.dy);
  }

  void _startGesture(TouchpadGestureKind kind, int fingers) {
    _gesture = kind;
    _gestureFingers = fingers;
    _hasGestureActed = false;
    _sentScale = 1;
    _sentRotation = 0;
    _isTapCandidate = false;
    _scrollVelocity = Offset.zero;
    // The motion that told the gesture apart is not part of it, so the content
    // starts to move without a jump.
    _restartTransform();
    _reportGesture(TouchpadGesturePhase.start);
  }

  void _reportGesture(TouchpadGesturePhase phase) {
    final gesture = _gesture;
    if (gesture == null) return;
    final travel = _transform.travel;
    context.emit(
      TouchpadGestureEvent(
        sensorId,
        kind: gesture,
        phase: phase,
        fingers: _gestureFingers,
        scale: _transform.scale,
        rotation: _transform.rotation,
        offset: Offset(travel.x, travel.y),
      ),
    );
  }

  /// Ends what several fingers do now, if anything.
  void _endGesture(TouchpadGesturePhase phase) {
    if (_isThreeFingerDragging) {
      _isThreeFingerDragging = false;
      _isGestureSpent = true;
      _releaseHeldButton();
    }
    _releaseZoomKey();
    if (_gesture == null) return;
    _reportGesture(phase);
    _gesture = null;
    _isGestureSpent = true;
  }

  void _resetGesture() {
    _endGesture(TouchpadGesturePhase.cancel);
    _transform.reset();
    _transformPointers = const {};
    _motion = null;
    _isGestureSpent = false;
  }

  /// Runs the action of a gesture and answers it with one event of [type].
  ///
  /// A gesture without an action stays silent, as nothing happened for the
  /// user.
  void _run(
    KeyboardAction? action, {
    KeyboardFeedbackType type = KeyboardFeedbackType.gesture,
  }) {
    if (action == null) return;
    context.tapAction(action);
    if (_isSet(action)) {
      feedback.perform(KeyboardFeedbackEvent(type));
    }
  }

  /// Runs [action] [steps] times and answers with one event of [type].
  void _runSteps(KeyboardAction? action, int steps, KeyboardFeedbackType type) {
    if (action == null || steps == 0) return;
    for (var i = 0; i < steps; i++) {
      context.tapAction(action);
    }
    if (_isSet(action)) {
      feedback.perform(KeyboardFeedbackEvent(type, count: steps));
    }
  }

  void _startZoom() {
    // A pinch zooms the way it began, also when the layer changes.
    _zoomKind = _binding.zoom ?? const TouchpadZoom.none();
    if (_zoomKind is! ControlWheelTouchpadZoom) return;
    context.deviceOutput?.pressKey(PhysicalKeyboardKey.controlLeft);
    _isZoomKeyHeld = true;
  }

  void _releaseZoomKey() {
    if (!_isZoomKeyHeld) return;
    _isZoomKeyHeld = false;
    context.deviceOutput?.releaseKey(PhysicalKeyboardKey.controlLeft);
  }

  void _zoom() {
    final scale = _transform.scale;
    if (scale <= 0) return;
    switch (_zoomKind) {
      case ControlWheelTouchpadZoom(:final detentsPerDoubling):
        final doublings = math.log(scale / _sentScale) / math.ln2;
        _sentScale = scale;
        if (doublings == 0) return;
        context.deviceOutput?.scrollMouse(
          vertical: doublings * detentsPerDoubling,
        );
      case ActionsTouchpadZoom(:final zoomIn, :final zoomOut, :final scaleStep):
        var stepsIn = 0;
        while (scale >= _sentScale * scaleStep) {
          _sentScale *= scaleStep;
          stepsIn++;
        }
        _runSteps(zoomIn, stepsIn, KeyboardFeedbackType.detent);
        var stepsOut = 0;
        while (scale <= _sentScale / scaleStep) {
          _sentScale /= scaleStep;
          stepsOut++;
        }
        _runSteps(zoomOut, stepsOut, KeyboardFeedbackType.detent);
      case NoTouchpadZoom():
        break;
      case UnlistedTouchpadZoom():
        throw StateError('Never made.');
    }
  }

  void _rotate() {
    final rotation = _transform.rotation;
    final step = _sensor.rotationStep * math.pi / 180;
    var stepsClockwise = 0;
    while (rotation >= _sentRotation + step) {
      _sentRotation += step;
      stepsClockwise++;
    }
    _runSteps(
      _binding.rotateClockwise,
      stepsClockwise,
      KeyboardFeedbackType.detent,
    );
    var stepsCounterclockwise = 0;
    while (rotation <= _sentRotation - step) {
      _sentRotation -= step;
      stepsCounterclockwise++;
    }
    _runSteps(
      _binding.rotateCounterclockwise,
      stepsCounterclockwise,
      KeyboardFeedbackType.detent,
    );
  }

  void _scrollBy(Offset meanDelta, Duration timeStamp) {
    if (meanDelta == Offset.zero) return;
    if (timeStamp == _lastScrollTime) {
      // Another finger of the same frame, which has its own part of the travel.
      _frameTravel += meanDelta;
    } else {
      _frameTravel = meanDelta;
      _frameElapsed = timeStamp - _lastScrollTime;
      _lastScrollTime = timeStamp;
    }
    if (_frameElapsed > Duration.zero &&
        _frameElapsed < const Duration(milliseconds: 100)) {
      _scrollVelocity =
          _frameTravel /
          (_frameElapsed.inMicroseconds / Duration.microsecondsPerSecond);
    }

    _scrollTravel += meanDelta;
    var delta = meanDelta;
    if (!_hasScrollStarted) {
      // A tap's jitter must not scroll, but once the travel passes the slop
      // the whole travel counts, so no detents are lost. Two fingers first
      // have to show that they do not pinch.
      final isScroll = _gestureFingerCount >= 2
          ? _motion == TwoFingerMotion.scroll
          : _scrollTravel.distance > _tapSlop;
      if (!isScroll) return;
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
    final source = context.deviceOutput;
    if (source == null) return;
    final stepX = _scrollX?.add(x);
    final stepY = _scrollY?.add(y);
    final hasHorizontal = context.deviceOutput?.hasHorizontalWheel ?? false;
    final horizontal = hasHorizontal ? (stepX?.detents ?? 0) : 0.0;
    final vertical = stepY?.detents ?? 0.0;
    if (horizontal != 0 || vertical != 0) {
      source.scrollMouse(vertical: vertical, horizontal: horizontal);
    }
    final crossed = math.max(
      stepY?.crossed.abs() ?? 0,
      hasHorizontal ? stepX?.crossed.abs() ?? 0 : 0,
    );
    if (crossed > 0) {
      feedback.perform(
        KeyboardFeedbackEvent(KeyboardFeedbackType.detent, count: crossed),
      );
    }
  }

  void _trackSwipe(SensorContact contact) {
    _swipe.move(
      contact.pointer,
      contact.localPosition.dx,
      contact.localPosition.dy,
    );
    final direction = _swipe.update();
    if (direction == null) return;
    _run(_actionForSwipe(_maxFingers >= 4 ? 4 : 3, direction));
  }

  KeyboardAction? _actionForSwipe(int fingers, SwipeDirection direction) {
    final binding = _binding;
    if (fingers >= 4) {
      return switch (direction) {
        SwipeDirection.up => binding.fourFingerUp,
        SwipeDirection.down => binding.fourFingerDown,
        SwipeDirection.left => binding.fourFingerLeft,
        SwipeDirection.right => binding.fourFingerRight,
      };
    }
    return switch (direction) {
      SwipeDirection.up => binding.threeFingerUp,
      SwipeDirection.down => binding.threeFingerDown,
      SwipeDirection.left => binding.threeFingerLeft,
      SwipeDirection.right => binding.threeFingerRight,
    };
  }

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) {
    _fingers.remove(contact.pointer);
    if (_isMultiTouch) {
      context.deviceOutput?.touchUp(contact.pointer);
      return;
    }
    _swipe.end(contact.pointer);
    _endGesture(TouchpadGesturePhase.end);
    if (!isLast) return;
    _finishGesture(isCancelled: false, timeStamp: contact.timeStamp);
  }

  @override
  void onPointerCancel(SensorContact contact, {required bool isLast}) {
    _fingers.remove(contact.pointer);
    if (_isMultiTouch) {
      context.deviceOutput?.touchCancel(contact.pointer);
      return;
    }
    _swipe.end(contact.pointer);
    _endGesture(TouchpadGesturePhase.cancel);
    if (!isLast) return;
    _finishGesture(isCancelled: true, timeStamp: contact.timeStamp);
  }

  void _finishGesture({
    required bool isCancelled,
    required Duration timeStamp,
  }) {
    _landingTimer?.cancel();
    _landingTimer = null;
    _tapTimer?.cancel();
    _tapTimer = null;
    _isLandingGraceOpen = false;

    if (!isCancelled && _isDragPending && !_isDragging && _isTapCandidate) {
      // The second tap of a double tap: the press held since this touch went
      // down was the first click, and this lift adds the second — unless a
      // double-tap action takes its place.
      final button = _heldButton;
      final pending = _pendingTapButton;
      _isDragPending = false;
      _releaseHeldButton();
      _pendingTapButton = null;
      if (!_isDoubleTap1(timeStamp)) {
        if (button != null) {
          _pressHeldButton(button);
          _scheduleHeldRelease();
        } else if (pending != null) {
          // The first tap was held back for a possible double tap, and this
          // lift missed the double-tap window: flush tap 1 and click tap 2.
          _pressHeldButton(pending);
          _releaseHeldButton();
          _pressHeldButton(pending);
          _scheduleHeldRelease();
        }
      }
    } else if (!isCancelled &&
        _isTapCandidate &&
        _maxFingers <= 4 &&
        !_isDragPending &&
        !_isDragging) {
      _handleTap(_tapFingers, timeStamp);
    } else {
      _finishDrag();
      if (!isCancelled &&
          _scrolling.enableCoasting &&
          _hasScrollStarted &&
          timeStamp - _lastScrollTime <= _coastWindow &&
          _scrollVelocity.distance > _coastMinSpeed) {
        _startCoasting();
      }
    }
    _isTapCandidate = false;
    _isLiftLocked = false;
    _edgeAxis = null;
    _axisLock.reset();
  }

  void _handleTap(int fingers, Duration timeStamp) {
    if (_isDragLocked) {
      _isDragLocked = false;
      _releaseHeldButton();
      feedback.perform(const KeyboardFeedbackEvent(KeyboardFeedbackType.press));
      return;
    }
    if (fingers == 4) {
      _run(_binding.fourFingerTap, type: KeyboardFeedbackType.press);
      return;
    }
    if (fingers == 1 && _isDoubleTap1(timeStamp)) return;
    if (fingers == 2 && _isDoubleTap(timeStamp)) return;
    final button = _binding.tapButtons?.buttonFor(fingers);
    if (button == null) return;
    if (fingers == 2 && _isSet(_binding.twoFingerDoubleTap)) {
      _twoFingerTapTimer = _schedule(_doubleTapTimeout, () {
        _twoFingerTapTimer = null;
        _pressHeldButton(button);
        _scheduleHeldRelease();
      });
      return;
    }
    if (fingers == 1 && _isSet(_binding.oneFingerDoubleTap)) {
      // The tap waits out the double-tap window — or only the tap
      // timeout when tap-and-drag already waits that long for a drag,
      // so a single tap never waits longer than it has to. A held
      // second touch still turns it into a tap-and-drag in
      // onSequenceStart.
      _pendingTapButton = button;
      _oneFingerTapTimer = _schedule(
        _sensor.enableTapAndDrag ? _tapTimeout : _doubleTapTimeout,
        () {
          _oneFingerTapTimer = null;
          _pendingTapButton = null;
          _pressHeldButton(button);
          _scheduleHeldRelease();
        },
      );
      return;
    }
    if (fingers == 1 && _sensor.enableTapAndDrag) {
      // The tap waits to see whether a drag follows, which is the documented
      // cost of tap-and-drag.
      _pendingTapButton = button;
      _dragDecisionTimer = _schedule(_tapTimeout, _startDelayedTap);
      return;
    }
    _pressHeldButton(button);
    _scheduleHeldRelease();
  }

  /// Handles the second of two quick one-finger taps, as [_isDoubleTap]
  /// does for two fingers.
  bool _isDoubleTap1(Duration now) {
    final last = _lastOneFingerTap;
    if (last == null || now - last > _doubleTapTimeout) {
      _lastOneFingerTap = now;
      return false;
    }
    _lastOneFingerTap = null;
    context.emit(
      TouchpadGestureEvent(
        sensorId,
        kind: TouchpadGestureKind.doubleTap,
        phase: TouchpadGesturePhase.end,
        fingers: 1,
      ),
    );
    final action = _binding.oneFingerDoubleTap;
    if (!_isSet(action)) return false;
    _oneFingerTapTimer?.cancel();
    _oneFingerTapTimer = null;
    _pendingTapButton = null;
    _run(action, type: KeyboardFeedbackType.press);
    return true;
  }

  /// Handles the second of two quick two-finger taps.
  ///
  /// It returns false when the tap still has to click, because it is the first
  /// one or a double tap has no action.
  bool _isDoubleTap(Duration now) {
    final last = _lastTwoFingerTap;
    if (last == null || now - last > _doubleTapTimeout) {
      _lastTwoFingerTap = now;
      return false;
    }
    _lastTwoFingerTap = null;
    context.emit(
      TouchpadGestureEvent(
        sensorId,
        kind: TouchpadGestureKind.doubleTap,
        phase: TouchpadGesturePhase.end,
        fingers: 2,
      ),
    );
    final action = _binding.twoFingerDoubleTap;
    if (!_isSet(action)) return false;
    _twoFingerTapTimer?.cancel();
    _twoFingerTapTimer = null;
    _run(action, type: KeyboardFeedbackType.press);
    return true;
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
    _pendingTapButton = null;
    if (wasDragging && _sensor.enableDragLock) {
      _isDragLocked = true;
      // The button stays down without a finger, which nothing else tells.
      feedback.perform(
        const KeyboardFeedbackEvent(KeyboardFeedbackType.gesture),
      );
      return;
    }
    _releaseHeldButton();
  }

  void _pressHeldButton(MouseButton button) {
    if (_heldButton == button) return;
    _releaseHeldButton();
    context.deviceOutput?.pressMouseButton(button);
    feedback.perform(const KeyboardFeedbackEvent(KeyboardFeedbackType.press));
    _heldButton = button;
  }

  void _releaseHeldButton() {
    final button = _heldButton;
    _heldButton = null;
    _tapReleaseTimer?.cancel();
    _tapReleaseTimer = null;
    if (button == null) return;
    context.deviceOutput?.releaseMouseButton(button);
  }

  void _scheduleHeldRelease() {
    _tapReleaseTimer?.cancel();
    _tapReleaseTimer = _schedule(internals.minimumTapDuration, () {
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

  void _addFinger(SensorContact contact) {
    _fingers[contact.pointer] = _Finger(
      downPosition: contact.localPosition,
      position: contact.localPosition,
      isInZone: _isInClickpadZone(contact.localPosition, contact.sensorRect),
    );
    _maxFingers = math.max(_maxFingers, _fingers.length);
  }

  void _updateZone(_Finger finger, Rect rect) {
    finger.isInZone = _isInClickpadZone(finger.position, rect);
  }

  bool _isInClickpadZone(Offset local, Rect rect) {
    final zone = _sensor.clickpadZone;
    if (zone == null || rect.isEmpty) return false;
    return local.dx >= rect.width * (1 - zone.width) &&
        local.dy >= rect.height * (1 - zone.height);
  }

  Axis? _resolveEdgeAxis(SensorContact contact) {
    final edge = _sensor.edgeScrolling;
    if (edge == null || _isMultiTouch) return null;
    final rect = contact.sensorRect;
    if (rect.isEmpty) return null;
    final local = contact.localPosition;
    final hasHorizontal = context.deviceOutput?.hasHorizontalWheel ?? false;
    if (hasHorizontal && local.dy >= rect.height * (1 - edge.width)) {
      return Axis.horizontal;
    }
    if (local.dx >= rect.width * (1 - edge.width)) return Axis.vertical;
    return null;
  }

  void _feedTouchpadDown(SensorContact contact) {
    context.deviceOutput?.touchDown(_touchpadContact(contact));
  }

  void _feedTouchpadMove(SensorContact contact) {
    context.deviceOutput?.touchMove(_touchpadContact(contact));
  }

  static TouchpadContactDetails _touchpadContact(SensorContact contact) {
    final rect = contact.sensorRect;
    return TouchpadContactDetails(
      pointerId: contact.pointer,
      x: _normalised(contact.localPosition.dx, rect.width),
      y: _normalised(contact.localPosition.dy, rect.height),
      pressure: _pressureOf(contact),
      radius: _radiusOf(contact, rect),
    );
  }

  static double _normalised(double value, double size) =>
      size <= 0 ? 0 : (value / size).clamp(0.0, 1.0);

  static double? _pressureOf(SensorContact contact) {
    if (!(contact.pressureMax > contact.pressureMin)) return null;
    return ((contact.pressure - contact.pressureMin) /
            (contact.pressureMax - contact.pressureMin))
        .clamp(0.0, 1.0);
  }

  static double? _radiusOf(SensorContact contact, Rect rect) {
    final size = math.min(rect.width, rect.height);
    if (contact.radiusMajor <= 0 || size <= 0) return null;
    return (contact.radiusMajor / size).clamp(0.0, 1.0);
  }

  /// Presses the button a click on this touchpad sends.
  ///
  /// That is the left mouse button, or the right one while a finger rests in
  /// the clickpad zone, and the touchpad button for multi-touch. A touchpad
  /// that no layer binds has no click, so it returns false and the caller falls
  /// back.
  @internal
  bool pressClick() {
    if (isDisposed) return false;
    if (_isClickHeld) return true;
    final source = context.deviceOutput;
    if (source == null) return false;
    if (binding is! TouchpadBinding) return false;
    switch (_binding.motion) {
      case TouchpadMotion.multiTouch:
        source.setTouchpadButton(true);
        _clickUsesTouchpadButton = true;
      default:
        final button = _hasFingerInClickpadZone
            ? MouseButton.right
            : MouseButton.left;
        source.pressMouseButton(button);
        _clickButton = button;
    }
    _isClickHeld = true;
    return true;
  }

  /// Releases what [pressClick] pressed, exactly.
  @internal
  void releaseClick() {
    if (!_isClickHeld) return;
    final source = context.deviceOutput;
    final button = _clickButton;
    if (button != null) source?.releaseMouseButton(button);
    if (_clickUsesTouchpadButton) source?.setTouchpadButton(false);
    _isClickHeld = false;
    _clickButton = null;
    _clickUsesTouchpadButton = false;
  }

  /// Performs a short left or right click for a screen reader.
  void click({bool isRight = false}) {
    if (isDisposed) return;
    final source = context.deviceOutput;
    if (source == null) return;
    _flushClickRelease();
    if (_isMultiTouch) {
      source.setTouchpadButton(true);
      _pendingClickRelease = () => source.setTouchpadButton(false);
    } else {
      final button = isRight ? MouseButton.right : MouseButton.left;
      source.pressMouseButton(button);
      _pendingClickRelease = () => source.releaseMouseButton(button);
    }
    _clickReleaseTimer = _schedule(
      internals.minimumTapDuration,
      _flushClickRelease,
    );
  }

  void _flushClickRelease() {
    _clickReleaseTimer?.cancel();
    _clickReleaseTimer = null;
    final release = _pendingClickRelease;
    _pendingClickRelease = null;
    release?.call();
  }

  @override
  void onSequenceEnd() {
    if (hasContacts) {
      // A forced end, when the keyboard goes away:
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
    super.releaseAll();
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
    _twoFingerTapTimer?.cancel();
    _twoFingerTapTimer = null;
    _lastTwoFingerTap = null;
    _oneFingerTapTimer?.cancel();
    _oneFingerTapTimer = null;
    _lastOneFingerTap = null;
    _clickReleaseTimer?.cancel();
    _clickReleaseTimer = null;
    _isLandingGraceOpen = false;
  }

  void _releaseEverything() {
    _stopCoasting();
    _resetGesture();
    if (_isMultiTouch) {
      // A forced end is no lift: the contacts are not confident, so the host
      // aborts a pending tap.
      for (final pointer in _fingers.keys.toList()) {
        context.deviceOutput?.touchCancel(pointer);
      }
    }
    _releaseHeldButton();
    releaseClick();
    _flushClickRelease();
    _pendingTapButton = null;
    _isDragPending = false;
    _isDragging = false;
    _isDragLocked = false;
  }

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(
    detentFraction: _scrollY?.fraction ?? 0,
    fingers: {
      for (final contact in contacts.values)
        contact.pointer: contact.localPosition,
    },
    edgeScrollAxis: _edgeAxis,
  );
}
