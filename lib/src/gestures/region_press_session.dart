import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import '../controller/layered_keyboard_controller.dart';
import '../models/keyboard_region.dart';
import '../models/keyboard_region_event.dart';

/// What a [RegionPressSession] may ask of the region widget that started it.
///
/// The widget answers while it is mounted. A session that outlives its widget
/// keeps working without one: it only needs the controller it captured.
abstract interface class RegionPressHost {
  /// Whether the region widget is still in the tree.
  bool get isAttached;

  /// Rebuilds the region for the session's visual state.
  void updateVisuals();
}

/// Everything about one touch sequence on a region, owned by the keyboard.
///
/// It is plain Dart: it holds the region id and controller captured at
/// pointer-down, the pointers that joined, and the single end event. A region
/// widget only renders it and reports input. When that widget goes away the
/// session stays with the owner, so the sequence still ends exactly once when
/// the last pointer lifts or the keyboard is disposed.
class RegionPressSession {
  /// Creates the sequence started by [pointer] on [regionId].
  RegionPressSession({
    required this.pointer,
    required this.regionId,
    required this.region,
    required this.controller,
    required RegionPressHost host,
  }) {
    _host = host;
    _pointers.add(pointer);
    _downPositions[pointer] = null;
    _maxPointers = 1;
  }

  /// The pointer that started the sequence.
  final int pointer;

  /// The region the sequence started on.
  final String regionId;

  /// The region behaviour at pointer-down.
  final KeyboardRegion region;

  /// The controller the region reported to at pointer-down.
  final LayeredKeyboardController controller;

  /// Lets the owner forget the session after its end.
  void Function(RegionPressSession session)? onRemove;

  /// Tells the region widget that the session ended.
  void Function(RegionPressSession session)? onFinished;

  RegionPressHost? _host;
  final Set<int> _pointers = {};
  final Map<int, Offset?> _downPositions = {};
  int _maxPointers = 0;
  bool _moved = false;
  bool _detached = false;
  bool _ended = false;

  /// Whether the sequence still holds a pointer.
  bool get isHeld => !_ended && _pointers.isNotEmpty;

  /// Whether the end event was reported.
  bool get isEnded => _ended;

  /// The pointers held by the sequence, including the first.
  Set<int> get pointers => Set.unmodifiable(_pointers);

  /// Reports the beginning of the sequence at [position].
  void start(Offset position) {
    if (_ended) return;
    _downPositions[pointer] = position;
    controller.emitRegionEvent(RegionTouchStartEvent(regionId: regionId));
  }

  /// Adds a finger that landed on the same region.
  ///
  /// [position] is where it landed, for the touch slop of the tap.
  void addPointer(int pointer, Offset position) {
    if (_ended || !_pointers.add(pointer)) return;
    _downPositions[pointer] = position;
    _maxPointers = math.max(_maxPointers, _pointers.length);
    _updateVisuals();
  }

  void _updateVisuals() {
    final host = _host;
    if (host != null && host.isAttached) host.updateVisuals();
  }

  /// Feeds a move of one of the sequence's pointers.
  ///
  /// One finger reports its own delta. Two or more report the movement of
  /// their centroid, so fingers moving together scroll by their common delta.
  void handlePointerMove(PointerEvent event) {
    if (_ended || !_pointers.contains(event.pointer)) return;
    final down = _downPositions[event.pointer];
    if (down != null && (event.position - down).distance > kTouchSlop) {
      _moved = true;
    }
    final count = _pointers.length;
    if (count >= 2) {
      // Resting fingers jitter by a pixel or two, so only movement past the
      // touch slop above turns a two-finger tap into a scroll.
      controller.emitRegionEvent(
        TrackpadScrollEvent(
          regionId: regionId,
          delta: event.delta / count.toDouble(),
        ),
      );
    } else {
      controller.emitRegionEvent(
        TrackpadMoveEvent(regionId: regionId, delta: event.delta),
      );
    }
  }

  /// Feeds a lift of one of the sequence's pointers.
  ///
  /// The last lift reports a tap when the fingers stayed within the touch
  /// slop, then ends the sequence.
  void handlePointerUp(PointerEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    _downPositions.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    if (!_moved && !_detached) {
      if (_maxPointers == 1) {
        controller.emitRegionEvent(TrackpadTapEvent(regionId: regionId));
      } else if (_maxPointers == 2) {
        controller.emitRegionEvent(
          TrackpadTwoFingerTapEvent(regionId: regionId),
        );
      }
    }
    _finish();
  }

  /// Feeds a cancel of one of the sequence's pointers.
  ///
  /// A cancelled sequence never reports a tap, but still ends once.
  void handlePointerCancel(PointerEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    _downPositions.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    _finish();
  }

  /// The region widget is gone. Keep the sequence for its pointers.
  ///
  /// A sequence whose region disappeared reports no tap when it ends, only its
  /// end event.
  void detach() {
    _host = null;
    _detached = true;
  }

  /// The keyboard is going away: end the sequence after the frame.
  ///
  /// Listeners cannot be notified while the tree is locked.
  void releaseForOwnerDispose() {
    _host = null;
    if (_ended) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _forceEnd())
      ..ensureVisualUpdate();
  }

  void _forceEnd() {
    if (_ended) return;
    _pointers.clear();
    _finish();
  }

  void _finish() {
    if (_ended) return;
    _ended = true;
    controller.emitRegionEvent(RegionTouchEndEvent(regionId: regionId));
    onRemove?.call(this);
    onFinished?.call(this);
  }
}
