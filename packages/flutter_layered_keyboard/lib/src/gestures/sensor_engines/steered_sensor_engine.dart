import 'package:flutter/foundation.dart';

import 'sensor_contact.dart';
import 'sensor_engine.dart';

/// A sensor engine that one finger steers at a time.
///
/// The first finger that lands steers. Others that touch the sensor meanwhile,
/// such as a palm, change nothing. When the steering finger lifts, the control
/// lets go, whatever else still touches it, and the next finger that lands
/// steers.
abstract base class SteeredSensorEngine extends SensorEngine {
  /// Creates an engine for the sensor of [context].
  SteeredSensorEngine({required super.context});

  int? _pointer;

  /// Called when a finger begins to steer.
  @protected
  void onSteerStart(SensorContact contact);

  /// Called for each move of the steering finger.
  @protected
  void onSteer(SensorContact contact, SensorContact previous);

  /// Called when the steering finger lifts, or is taken away when
  /// [isCancelled].
  @protected
  void onSteerEnd(SensorContact contact, {required bool isCancelled}) {}

  /// Lets the steering finger go, so its moves count for nothing any more.
  @protected
  void stopSteering() => _pointer = null;

  void _start(SensorContact contact) {
    _pointer = contact.pointer;
    onSteerStart(contact);
  }

  void _end(SensorContact contact, {required bool isCancelled}) {
    if (contact.pointer != _pointer) return;
    _pointer = null;
    onSteerEnd(contact, isCancelled: isCancelled);
  }

  @override
  void onSequenceStart(SensorContact contact) => _start(contact);

  @override
  void onPointerDown(SensorContact contact) {
    if (_pointer == null) _start(contact);
  }

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) {
    if (contact.pointer == _pointer) onSteer(contact, previous);
  }

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) =>
      _end(contact, isCancelled: false);

  @override
  void onPointerCancel(SensorContact contact, {required bool isLast}) =>
      _end(contact, isCancelled: true);

  @override
  @mustCallSuper
  void onSequenceEnd() => _pointer = null;
}
