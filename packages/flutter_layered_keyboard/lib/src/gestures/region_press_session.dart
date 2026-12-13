import 'dart:ui' show Rect;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import 'sensor_engines/region_contact.dart';
import 'sensor_engines/sensor_engine.dart';
import 'sensor_engines/sensor_engine_host.dart';

/// One touch sequence on a region, owned by the keyboard.
///
/// It is plain Dart: it holds the region id and controller captured at
/// pointer-down, the pointers that joined, and the region's bounds. It only
/// captures pointer events and routes them to the long-lived engine of its
/// region, as [RegionContact]s that carry the full contact data. The engine
/// keeps the behaviour, the visuals and the start and end events.
///
/// When the region widget goes away the session stays with the owner, so the
/// sequence still ends exactly once when the last pointer lifts or the
/// keyboard is disposed.
class RegionPressSession {
  /// Creates the sequence started by [pointer] on [regionId].
  ///
  /// [regionRect] is the region's bounds in global coordinates, for contacts
  /// and for regions that work from their centre. [scaleFactor] is the
  /// keyboard's scale, for distances that are given in logical pixels.
  RegionPressSession({
    required this.pointer,
    required this.regionId,
    required this.controller,
    this.regionRect = Rect.zero,
    this.hostRect = Rect.zero,
    this.hostTopInset = 0,
    this.scaleFactor = 1,
    this.longPressDuration = const Duration(milliseconds: 300),
    this.feedback = KeyboardFeedback.none,
  }) {
    _pointers.add(pointer);
    controller.addListener(_handleControllerChanged);
  }

  /// The pointer that started the sequence.
  final int pointer;

  /// The region the sequence started on.
  final String regionId;

  /// The controller the region reports to.
  final LayeredKeyboardController controller;

  /// The region's bounds in global coordinates at pointer-down.
  final Rect regionRect;

  /// The popup host's bounds in global coordinates at pointer-down.
  ///
  /// Radial menus keep their items inside it.
  final Rect hostRect;

  /// The top safe-area boundary of [hostRect], in global coordinates.
  final double hostTopInset;

  /// The keyboard's scale factor at pointer-down.
  final double scaleFactor;

  /// How long a region must be held to count as a long press.
  final Duration longPressDuration;

  /// What responds to the region's touches.
  final KeyboardFeedback feedback;

  /// Lets the owner forget the session after its end.
  void Function(RegionPressSession session)? onRemove;

  /// Tells the region widget that the session ended.
  void Function(RegionPressSession session)? onFinished;

  final Set<int> _pointers = {};
  bool _ended = false;

  SensorEngineHost get _engines => KeyboardRuntime.of(controller).sensorEngines;

  /// The environment captured for the contacts of this sequence.
  RegionEnvironment get environment => RegionEnvironment(
    feedback: feedback,
    scaleFactor: scaleFactor,
    longPressDuration: longPressDuration,
    hostRect: hostRect,
    hostTopInset: hostTopInset,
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
    final engine = _engines.engineFor(regionId);
    if (engine == null) {
      _finish();
      return;
    }
    engine.down(_contactFor(event), environment);
  }

  /// Adds a finger that landed on the same region.
  void addPointer(int pointer, PointerDownEvent event) {
    if (_ended || !_pointers.add(pointer)) return;
    final engine = _engines.engineFor(regionId);
    engine?.down(_contactFor(event), environment);
  }

  /// Feeds a move of one of the sequence's pointers.
  void handlePointerMove(PointerMoveEvent event) {
    if (_ended || !_pointers.contains(event.pointer)) return;
    final engine = _engines.engineFor(regionId);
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
    final engine = _engines.engineFor(regionId);
    engine?.up(_contactFor(event));
    if (_pointers.isEmpty) _finish();
  }

  /// Feeds a cancel of one of the sequence's pointers.
  ///
  /// Every cancel is forwarded, also when other fingers stay down.
  void handlePointerCancel(PointerCancelEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    final engine = _engines.engineFor(regionId);
    engine?.cancel(_contactFor(event));
    if (_pointers.isEmpty) _finish();
  }

  RegionContact _contactFor(PointerEvent event) => RegionContact(
    pointer: event.pointer,
    localPosition: event.position - regionRect.topLeft,
    delta: event.delta,
    regionRect: regionRect,
    timeStamp: event.timeStamp,
    pressure: event.pressure,
    pressureMin: event.pressureMin,
    pressureMax: event.pressureMax,
    radiusMajor: event.radiusMajor,
  );

  void _handleControllerChanged() {
    if (_ended || _pointers.isEmpty) return;
    // A hand-over to a layer without a binding ended the engine already.
    if (_engines.engineFor(regionId) == null) _finish();
  }

  /// The keyboard is going away: end the sequence after the frame.
  ///
  /// Listeners cannot be notified while the tree is locked.
  void releaseForOwnerDispose() {
    if (_ended) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _forceEnd())
      ..ensureVisualUpdate();
  }

  void _forceEnd() {
    if (_ended) return;
    final engine = _engines.engineFor(regionId);
    if (engine != null && !engine.isDisposed) engine.finish();
    _pointers.clear();
    _finish();
  }

  void _finish() {
    if (_ended) return;
    _ended = true;
    _pointers.clear();
    controller.removeListener(_handleControllerChanged);
    onRemove?.call(this);
    onFinished?.call(this);
  }
}
