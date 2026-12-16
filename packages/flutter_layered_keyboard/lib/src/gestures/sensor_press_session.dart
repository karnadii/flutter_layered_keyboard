import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../widgets/keyboard_options.dart' show KeyboardBehavior;
import 'sensor_engines/sensor_contact.dart';
import 'sensor_engines/sensor_engine.dart';
import 'sensor_engines/sensor_engine_host.dart';

/// One touch sequence on a sensor, owned by the keyboard.
///
/// It is plain Dart: it holds the sensor id and controller captured at
/// pointer-down, the pointers that joined, and the sensor's bounds. It only
/// captures pointer events and routes them to the long-lived engine of its
/// sensor, as [SensorContact]s that carry the full contact data. The engine
/// keeps the behaviour, the visuals and the start and end events.
///
/// When the sensor widget goes away the session stays with the owner, so the
/// sequence still ends exactly once when the last pointer lifts or the
/// keyboard is disposed.
class SensorPressSession {
  /// Creates the sequence started by [pointer] on [sensorId].
  ///
  /// [sensorRect] is the sensor's bounds in global coordinates, for contacts
  /// and for sensors that work from their centre. [scaleFactor] is the
  /// keyboard's scale, for distances that are given in logical pixels.
  /// [rotation] is how far the sensor turns, in radians clockwise: its
  /// contacts are given in its own frame, so its "up" is its own up.
  SensorPressSession({
    required this.pointer,
    required this.sensorId,
    required this.controller,
    this.sensorRect = Rect.zero,
    this.popupRect = Rect.zero,
    this.popupTopInset = 0,
    this.scaleFactor = 1,
    this.longPressDuration = KeyboardBehavior.defaultLongPressDuration,
    this.feedback = KeyboardFeedback.none,
    this.rotation = 0,
  }) {
    _pointers.add(pointer);
    controller.addListener(_handleControllerChanged);
  }

  /// The pointer that started the sequence.
  final int pointer;

  /// The sensor the sequence started on.
  final String sensorId;

  /// The controller the sensor reports to.
  final LayeredKeyboardController controller;

  /// The sensor's bounds in global coordinates at pointer-down, in its
  /// unrotated frame.
  final Rect sensorRect;

  /// How far the sensor turns, in radians clockwise about its centre.
  final double rotation;

  /// The popup host's bounds in global coordinates at pointer-down.
  ///
  /// Radial menus keep their items inside it.
  final Rect popupRect;

  /// The top safe-area boundary of [popupRect], in global coordinates.
  final double popupTopInset;

  /// The keyboard's scale factor at pointer-down.
  final double scaleFactor;

  /// How long a sensor must be held to count as a long press.
  final Duration longPressDuration;

  /// What responds to the sensor's touches.
  final KeyboardFeedback feedback;

  /// Lets the owner forget the session after its end.
  void Function(SensorPressSession session)? onRemove;

  /// Tells the sensor widget that the session ended.
  void Function(SensorPressSession session)? onFinished;

  final Set<int> _pointers = {};
  bool _ended = false;
  bool _listenerAttached = true;

  SensorEngineHost get _engines => KeyboardRuntime.of(controller).sensorEngines;

  /// The environment captured for the contacts of this sequence.
  SensorEnvironment get environment => SensorEnvironment(
    feedback: feedback,
    scaleFactor: scaleFactor,
    longPressDuration: longPressDuration,
    popupRect: popupRect,
    popupTopInset: popupTopInset,
  );

  /// Whether the sequence still holds a pointer.
  bool get isHeld => !_ended && _pointers.isNotEmpty;

  /// Whether the end event was reported.
  bool get isEnded => _ended;

  /// The number of pointers held by the sequence, including the first.
  int get pointerCount => _pointers.length;

  /// The pointers held by the sequence, including the first.
  Set<int> get pointers => Set.unmodifiable(_pointers);

  /// Routes the pointer-down that started the sequence.
  void start(PointerDownEvent event) {
    if (_ended) return;
    final engine = _engines.engineFor(sensorId);
    if (engine == null) {
      _finish();
      return;
    }
    engine.down(_contactFor(event), environment);
  }

  /// Adds a finger that landed on the same sensor.
  void addPointer(int pointer, PointerDownEvent event) {
    if (_ended || !_pointers.add(pointer)) return;
    final engine = _engines.engineFor(sensorId);
    engine?.down(_contactFor(event), environment);
  }

  /// Feeds a move of one of the sequence's pointers.
  void handlePointerMove(PointerMoveEvent event) {
    if (_ended || !_pointers.contains(event.pointer)) return;
    final engine = _engines.engineFor(sensorId);
    if (engine == null) {
      _finish();
      return;
    }
    engine.move(_contactFor(event));
  }

  /// Feeds a lift of one of the sequence's pointers.
  ///
  /// Every lift is forwarded, also when other fingers stay down.
  void handlePointerUp(PointerUpEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    final engine = _engines.engineFor(sensorId);
    engine?.up(_contactFor(event));
    if (_pointers.isEmpty) _finish();
  }

  /// Feeds a cancel of one of the sequence's pointers.
  ///
  /// Every cancel is forwarded, also when other fingers stay down.
  void handlePointerCancel(PointerCancelEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    final engine = _engines.engineFor(sensorId);
    engine?.cancel(_contactFor(event));
    if (_pointers.isEmpty) _finish();
  }

  SensorContact _contactFor(PointerEvent event) => SensorContact(
    pointer: event.pointer,
    localPosition: _toLocal(event.position),
    delta: _counterTurn(event.delta),
    sensorRect: sensorRect,
    timeStamp: event.timeStamp,
    pressure: event.pressure,
    pressureMin: event.pressureMin,
    pressureMax: event.pressureMax,
    radiusMajor: event.radiusMajor,
    rotation: rotation,
  );

  /// [global] in the sensor's frame: counter-turned by [rotation] about
  /// its centre, then measured from [sensorRect]'s top-left.
  Offset _toLocal(Offset global) {
    if (rotation == 0) return global - sensorRect.topLeft;
    final center = sensorRect.center;
    return center + _counterTurn(global - center) - sensorRect.topLeft;
  }

  /// [vector] counter-turned by [rotation], as a movement in the
  /// sensor's own frame.
  Offset _counterTurn(Offset vector) {
    if (rotation == 0) return vector;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return Offset(
      vector.dx * cos + vector.dy * sin,
      -vector.dx * sin + vector.dy * cos,
    );
  }

  void _handleControllerChanged() {
    if (_ended || _pointers.isEmpty) return;
    // A hand-over to a layer without a binding ended the engine already.
    if (_engines.engineFor(sensorId) == null) _finish();
  }

  void _detachListener() {
    if (!_listenerAttached) return;
    _listenerAttached = false;
    controller.removeListener(_handleControllerChanged);
  }

  /// The keyboard is going away: end the sequence after the frame.
  ///
  /// Listeners cannot be notified while the tree is locked.
  void releaseForOwnerDispose() {
    if (_ended) return;
    _detachListener();
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _forceEnd())
      ..ensureVisualUpdate();
  }

  void _forceEnd() {
    if (_ended) return;
    final engine = _engines.engineFor(sensorId);
    if (engine != null && !engine.isDisposed) engine.finish();
    _pointers.clear();
    _finish();
  }

  void _finish() {
    if (_ended) return;
    _ended = true;
    _pointers.clear();
    _detachListener();
    onRemove?.call(this);
    onFinished?.call(this);
  }
}
