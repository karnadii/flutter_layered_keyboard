import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:meta/meta.dart' show experimental;

/// One pointer event as a sensor engine sees it.
///
/// The session builds it from the raw pointer event and the sensor's bounds
/// captured at pointer-down, so an engine keeps the full contact data after
/// the widget that started it is gone.
@experimental
@immutable
final class SensorContact {
  /// Creates a contact for [pointer].
  const SensorContact({
    required this.pointer,
    required this.localPosition,
    required this.delta,
    required this.sensorRect,
    required this.timeStamp,
    this.pressure = 0,
    this.pressureMin = 0,
    this.pressureMax = 0,
    this.radiusMajor = 0,
    this.rotation = 0,
  });

  /// The pointer this contact belongs to.
  final int pointer;

  /// The position, in the sensor's own coordinates.
  ///
  /// For a sensor in a turned slot these are the sensor's own axes, so
  /// its "up" is its own up however the slot lies on the keyboard.
  final Offset localPosition;

  /// The movement since this pointer's previous event, in the sensor's
  /// own axes.
  final Offset delta;

  /// The sensor's bounds in global coordinates at pointer-down, in its
  /// unrotated frame.
  final Rect sensorRect;

  /// How far the sensor turns, in radians clockwise about its centre.
  ///
  /// Zero for an upright sensor, when [localPosition] and [delta] are
  /// plain screen offsets from [sensorRect]'s top-left.
  final double rotation;

  /// The event's monotonic time stamp.
  final Duration timeStamp;

  /// The pressure of the contact, from [pressureMin] to [pressureMax].
  final double pressure;

  /// The lowest pressure the device reports.
  final double pressureMin;

  /// The highest pressure the device reports.
  final double pressureMax;

  /// The major radius of the contact, in logical pixels.
  final double radiusMajor;

  /// The position in global coordinates.
  ///
  /// [localPosition] is turned back by [rotation] about the sensor's
  /// centre, so this is where the pointer truly is, for popups and
  /// overlays that stay upright.
  Offset get globalPosition {
    if (rotation == 0) return sensorRect.topLeft + localPosition;
    final center = sensorRect.center;
    final localCenter = center - sensorRect.topLeft;
    final offset = localPosition - localCenter;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return center +
        Offset(
          offset.dx * cos - offset.dy * sin,
          offset.dx * sin + offset.dy * cos,
        );
  }

  /// A copy at another position, keeping the pointer and device data.
  SensorContact at(Offset localPosition, {Offset delta = Offset.zero}) =>
      SensorContact(
        pointer: pointer,
        localPosition: localPosition,
        delta: delta,
        sensorRect: sensorRect,
        timeStamp: timeStamp,
        pressure: pressure,
        pressureMin: pressureMin,
        pressureMax: pressureMax,
        radiusMajor: radiusMajor,
        rotation: rotation,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorContact &&
          other.pointer == pointer &&
          other.localPosition == localPosition &&
          other.delta == delta &&
          other.sensorRect == sensorRect &&
          other.timeStamp == timeStamp &&
          other.pressure == pressure &&
          other.pressureMin == pressureMin &&
          other.pressureMax == pressureMax &&
          other.radiusMajor == radiusMajor &&
          other.rotation == rotation;

  @override
  int get hashCode => Object.hash(
    pointer,
    localPosition,
    delta,
    sensorRect,
    timeStamp,
    pressure,
    pressureMin,
    pressureMax,
    radiusMajor,
    rotation,
  );

  @override
  String toString() =>
      'SensorContact(pointer: $pointer, localPosition: $localPosition, '
      'sensorRect: $sensorRect)';
}
