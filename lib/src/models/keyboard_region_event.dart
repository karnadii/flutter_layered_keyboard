import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

/// One thing that happened on a region.
///
/// Receive events with `LayeredKeyboardController.addRegionEventListener`.
/// A region reports nothing as text: its events describe touches, and the
/// host decides what they mean.
///
/// The hierarchy is sealed per region kind: [TrackpadRegionEvent] covers the
/// trackpad, [JoystickRegionEvent] the joystick, and a later kind adds its own
/// sealed branch without changing these.
@immutable
sealed class KeyboardRegionEvent {
  /// Creates an event for [regionId].
  const KeyboardRegionEvent({required this.regionId});

  /// The region the event happened on.
  final String regionId;
}

/// A touch sequence started on a region.
///
/// One start is followed by exactly one [RegionTouchEndEvent], also when the
/// region's widget disappears before the finger lifts.
final class RegionTouchStartEvent extends KeyboardRegionEvent {
  /// Creates a start event for [regionId].
  const RegionTouchStartEvent({required super.regionId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegionTouchStartEvent && other.regionId == regionId;

  @override
  int get hashCode => Object.hash(RegionTouchStartEvent, regionId);

  @override
  String toString() => 'RegionTouchStartEvent($regionId)';
}

/// The last finger of a region's touch sequence lifted or was cancelled.
final class RegionTouchEndEvent extends KeyboardRegionEvent {
  /// Creates an end event for [regionId].
  const RegionTouchEndEvent({required super.regionId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegionTouchEndEvent && other.regionId == regionId;

  @override
  int get hashCode => Object.hash(RegionTouchEndEvent, regionId);

  @override
  String toString() => 'RegionTouchEndEvent($regionId)';
}

/// An event of a trackpad region.
@immutable
sealed class TrackpadRegionEvent extends KeyboardRegionEvent {
  /// Creates a trackpad event for [regionId].
  const TrackpadRegionEvent({required super.regionId});
}

/// One finger moved on the trackpad.
///
/// [delta] is the movement of the pointer since its previous event, in logical
/// pixels, with the same sign as the pointer's position: right and down are
/// positive.
final class TrackpadMoveEvent extends TrackpadRegionEvent {
  /// Creates a move event with [delta].
  const TrackpadMoveEvent({required super.regionId, required this.delta});

  /// How far the finger moved, in logical pixels.
  final Offset delta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadMoveEvent &&
          other.regionId == regionId &&
          other.delta == delta;

  @override
  int get hashCode => Object.hash(TrackpadMoveEvent, regionId, delta);

  @override
  String toString() => 'TrackpadMoveEvent($regionId, delta: $delta)';
}

/// One finger tapped the trackpad without moving past the touch slop.
final class TrackpadTapEvent extends TrackpadRegionEvent {
  /// Creates a tap event for [regionId].
  const TrackpadTapEvent({required super.regionId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadTapEvent && other.regionId == regionId;

  @override
  int get hashCode => Object.hash(TrackpadTapEvent, regionId);

  @override
  String toString() => 'TrackpadTapEvent($regionId)';
}

/// Two fingers tapped the trackpad without moving past the touch slop.
final class TrackpadTwoFingerTapEvent extends TrackpadRegionEvent {
  /// Creates a two-finger tap event for [regionId].
  const TrackpadTwoFingerTapEvent({required super.regionId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadTwoFingerTapEvent && other.regionId == regionId;

  @override
  int get hashCode => Object.hash(TrackpadTwoFingerTapEvent, regionId);

  @override
  String toString() => 'TrackpadTwoFingerTapEvent($regionId)';
}

/// Two fingers moved on the trackpad, scrolling.
///
/// [delta] is the movement of the fingers' centroid since their previous
/// event, in logical pixels: the sum of the pointer deltas divided by the
/// number of fingers down. Two fingers moving together by the same offset
/// report that offset once.
final class TrackpadScrollEvent extends TrackpadRegionEvent {
  /// Creates a scroll event with [delta].
  const TrackpadScrollEvent({required super.regionId, required this.delta});

  /// How far the fingers moved, in logical pixels.
  final Offset delta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadScrollEvent &&
          other.regionId == regionId &&
          other.delta == delta;

  @override
  int get hashCode => Object.hash(TrackpadScrollEvent, regionId, delta);

  @override
  String toString() => 'TrackpadScrollEvent($regionId, delta: $delta)';
}

/// An event of a joystick region.
@immutable
sealed class JoystickRegionEvent extends KeyboardRegionEvent {
  /// Creates a joystick event for [regionId].
  const JoystickRegionEvent({required super.regionId});
}

/// The joystick's vector changed.
///
/// [vector] points from the region's centre to the finger, with the edge of
/// the inscribed circle at length 1 and a length clamped to 1. A released
/// stick reports a final zero vector before the end event.
final class JoystickMoveEvent extends JoystickRegionEvent {
  /// Creates a move event with [vector].
  const JoystickMoveEvent({required super.regionId, required this.vector});

  /// The stick vector: right and down are positive, and the length is at most
  /// 1.
  final Offset vector;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JoystickMoveEvent &&
          other.regionId == regionId &&
          other.vector == vector;

  @override
  int get hashCode => Object.hash(JoystickMoveEvent, regionId, vector);

  @override
  String toString() => 'JoystickMoveEvent($regionId, vector: $vector)';
}
