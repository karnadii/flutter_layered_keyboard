import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart' show experimental;

/// Something a sensor of the keyboard did, for the app that shows it.
///
/// Sensors act on emulated devices by themselves. An app that wants the exact
/// values too, such as the scale of a pinch, listens with
/// `LayeredKeyboardController.addSensorEventListener`.
///
/// A minor release may add subtypes: end a `switch` with a default case.
@immutable
sealed class SensorEvent {
  /// Creates an event of the sensor [sensorId].
  const SensorEvent(this.sensorId);

  /// The id of the sensor, as `Keymap.sensors` names it.
  final String sensorId;
}

/// Stands for every [SensorEvent] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new event has to be handled in.
@internal
abstract final class UnlistedSensorEvent extends SensorEvent {
  const UnlistedSensorEvent._(super.sensorId);
}

/// What the fingers of a [TouchpadGestureEvent] do.
///
/// A minor release may add values: end a `switch` with a default case.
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
///
/// Closed: a `switch` over every value needs no default case.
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

/// A gesture of several fingers on a touchpad.
///
/// A gesture keeps its [kind] until a finger lifts. [scale], [rotation] and
/// [offset] are all relative to its start.
final class TouchpadGestureEvent extends SensorEvent {
  /// Creates a gesture event.
  const TouchpadGestureEvent(
    super.sensorId, {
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
          other.sensorId == sensorId &&
          other.kind == kind &&
          other.phase == phase &&
          other.fingers == fingers &&
          other.scale == scale &&
          other.rotation == rotation &&
          other.offset == offset;

  @override
  int get hashCode =>
      Object.hash(sensorId, kind, phase, fingers, scale, rotation, offset);

  @override
  String toString() =>
      'TouchpadGestureEvent($sensorId, ${kind.name} ${phase.name}, '
      'fingers: $fingers, scale: $scale, rotation: $rotation, '
      'offset: $offset)';
}

/// A turn of a wheel or a rotary encoder by whole detents.
final class SensorStepEvent extends SensorEvent {
  /// Creates a step event.
  const SensorStepEvent(super.sensorId, {required this.steps});

  /// The detents since the last event: positive up, right or clockwise.
  final int steps;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorStepEvent &&
          other.sensorId == sensorId &&
          other.steps == steps;

  @override
  int get hashCode => Object.hash(SensorStepEvent, sensorId, steps);

  @override
  String toString() => 'SensorStepEvent($sensorId, steps: $steps)';
}

/// A change of the value of a knob or a slider.
///
/// A touch that changed the value ends with an event whose [isChanging] is
/// false, so an app can wait for it before it does something slow.
final class SensorValueEvent extends SensorEvent {
  /// Creates a value event.
  const SensorValueEvent(
    super.sensorId, {
    required this.value,
    required this.isChanging,
    this.layerName,
  });

  /// The layer whose binding the value belongs to, or null without one.
  ///
  /// A control that does something else on another layer has another value
  /// there.
  final String? layerName;

  /// The value, from 0 to 1.
  final double value;

  /// Whether a finger still holds the control.
  final bool isChanging;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorValueEvent &&
          other.sensorId == sensorId &&
          other.value == value &&
          other.isChanging == isChanging &&
          other.layerName == layerName;

  @override
  int get hashCode =>
      Object.hash(SensorValueEvent, sensorId, value, isChanging, layerName);

  @override
  String toString() =>
      'SensorValueEvent($sensorId, value: $value, isChanging: $isChanging, '
      'layerName: $layerName)';
}

/// An event of a sensor written outside the package.
///
/// A `CustomSensor`'s engine emits it with `SensorEngineContext.emit` for
/// what the built-in events don't describe, such as the point of an XY pad.
/// [id] says what kind of event it is, and [data] carries its values; give
/// [data] a value equality so equal events compare equal.
@experimental
final class CustomSensorEvent extends SensorEvent {
  /// Creates an event of the kind [id], with its [data].
  const CustomSensorEvent(
    super.sensorId, {
    required this.id,
    this.data,
    this.layerName,
  });

  /// What kind of event this is, chosen by the sensor.
  final String id;

  /// The values of the event, or null.
  final Object? data;

  /// The layer whose binding the event belongs to, or null without one.
  final String? layerName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomSensorEvent &&
          other.sensorId == sensorId &&
          other.id == id &&
          other.data == data &&
          other.layerName == layerName;

  @override
  int get hashCode =>
      Object.hash(CustomSensorEvent, sensorId, id, data, layerName);

  @override
  String toString() =>
      'CustomSensorEvent($sensorId, id: $id, data: $data, '
      'layerName: $layerName)';
}
