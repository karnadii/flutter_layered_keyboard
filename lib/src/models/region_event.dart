import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

/// Something a region of the keyboard did, for the app that shows it.
///
/// Regions act on emulated devices by themselves. An app that wants the exact
/// values too, such as the scale of a pinch, listens with
/// `LayeredKeyboardController.addRegionEventListener`.
@immutable
sealed class RegionEvent {
  /// Creates an event of the region [regionId].
  const RegionEvent(this.regionId);

  /// The id of the region, as `KeyboardLayer.regions` binds it.
  final String regionId;
}

/// What the fingers of a [TouchpadGestureEvent] do.
enum TouchpadGestureKind {
  /// Two fingers, or four and more, move apart or together.
  pinch,

  /// Two fingers turn around each other.
  rotate,

  /// Three or more fingers travel the same way.
  ///
  /// Two fingers do when the touchpad swipes with them instead of scrolling.
  swipe,

  /// Two fingers tap twice, which a Mac calls smart zoom.
  ///
  /// It has no duration, so it reports [TouchpadGesturePhase.end] only.
  doubleTap,
}

/// Where a gesture is between its start and its end.
enum TouchpadGesturePhase {
  /// The gesture was recognised.
  start,

  /// The fingers moved on.
  update,

  /// A finger lifted, which completes the gesture.
  end,

  /// The gesture was broken off, so its effect should be undone.
  cancel,
}

/// A gesture of several fingers on a touchpad in mouse mode.
///
/// A gesture keeps its [kind] until a finger lifts. [scale], [rotation] and
/// [offset] are all relative to its start.
final class TouchpadGestureEvent extends RegionEvent {
  /// Creates a gesture event.
  const TouchpadGestureEvent(
    super.regionId, {
    required this.kind,
    required this.phase,
    required this.fingers,
    this.scale = 1,
    this.rotation = 0,
    this.offset = Offset.zero,
  });

  /// What the fingers do.
  final TouchpadGestureKind kind;

  /// Whether the gesture starts, goes on or ends.
  final TouchpadGesturePhase phase;

  /// The number of fingers the gesture was made with.
  final int fingers;

  /// How far apart the fingers are compared to the start: 2 is twice as far.
  final double scale;

  /// The turn since the start in radians, clockwise.
  final double rotation;

  /// The travel since the start in logical pixels.
  final Offset offset;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadGestureEvent &&
          other.regionId == regionId &&
          other.kind == kind &&
          other.phase == phase &&
          other.fingers == fingers &&
          other.scale == scale &&
          other.rotation == rotation &&
          other.offset == offset;

  @override
  int get hashCode =>
      Object.hash(regionId, kind, phase, fingers, scale, rotation, offset);

  @override
  String toString() =>
      'TouchpadGestureEvent($regionId, ${kind.name} ${phase.name}, '
      'fingers: $fingers, scale: $scale, rotation: $rotation, '
      'offset: $offset)';
}
