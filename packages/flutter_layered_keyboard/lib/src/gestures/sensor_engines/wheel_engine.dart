import 'package:flutter/painting.dart' show Axis;

import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import 'region_contact.dart';
import 'sensor_engine.dart';
import 'step_output.dart';

/// Finger travel that turns into wheel detents, scrolling or tapping actions.
final class WheelEngine extends SensorEngine {
  /// Creates a wheel engine for [sensor].
  WheelEngine({
    required super.sensorId,
    required super.controller,
    required super.runtime,
    required WheelSensor super.sensor,
  });

  WheelDetents? _detents;
  int? _primaryPointer;

  /// The turn of the wheel in detents, which a later touch carries on from.
  double _travel = 0;

  WheelSensor get _sensor => sensor as WheelSensor;

  // Each detent stands alone, so the next one may do something else.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) => true;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _detents = WheelDetents(detentPixels: _sensor.detentPixels);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final detents = _detents;
    if (detents == null) return;
    // Unscaled logical pixels: a detent is the same finger travel at any
    // keyboard width. Up and right are positive, as in HID.
    final travel = switch (_sensor.axis) {
      Axis.vertical => -contact.delta.dy,
      Axis.horizontal => contact.delta.dx,
    };
    if (travel == 0) return;
    final step = detents.add(travel);
    _travel += step.detents;
    _handleStep(step.detents, step.crossed);
  }

  void _handleStep(double detents, int crossed) {
    _applyOutput(detents, crossed);
    if (crossed != 0) {
      feedback.perform(
        KeyboardFeedbackEvent(
          KeyboardFeedbackType.detent,
          count: crossed.abs(),
        ),
      );
    }
  }

  void _applyOutput(double detents, int crossed) => sendSteps(
    this,
    axis: _sensor.axis,
    detents: _sensor.isNotched ? crossed.toDouble() : detents,
    crossed: crossed,
  );

  /// Emits one detent up or right for a screen reader.
  @override
  void increase() => _emitDetent(1);

  /// Emits one detent down or left for a screen reader.
  @override
  void decrease() => _emitDetent(-1);

  void _emitDetent(int direction) {
    _applyOutput(direction.toDouble(), direction);
    feedback.perform(const KeyboardFeedbackEvent(KeyboardFeedbackType.detent));
    _travel += direction;
    notifyListeners();
  }

  @override
  void onSequenceEnd() {
    // A wheel rests in a detent, never between two.
    _travel = _travel.roundToDouble();
    _detents = null;
    _primaryPointer = null;
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    detentFraction: _detents?.fraction ?? 0,
    travel: _travel,
  );
}
