import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// One pointer event as a sensor engine sees it.
///
/// The session builds it from the raw pointer event and the sensor's bounds
/// captured at pointer-down, so an engine keeps the full contact data after
/// the widget that started it is gone.
@immutable
class SensorContact {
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
  });

  /// The pointer this contact belongs to.
  final int pointer;

  /// The position, in the sensor's own coordinates.
  final Offset localPosition;

  /// The movement since this pointer's previous event.
  final Offset delta;

  /// The sensor's bounds in global coordinates at pointer-down.
  final Rect sensorRect;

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
  Offset get globalPosition => sensorRect.topLeft + localPosition;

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
          other.radiusMajor == radiusMajor;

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
  );

  @override
  String toString() =>
      'SensorContact(pointer: $pointer, localPosition: $localPosition, '
      'sensorRect: $sensorRect)';
}
