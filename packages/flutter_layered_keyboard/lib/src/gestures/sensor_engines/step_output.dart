import 'package:flutter/painting.dart' show Axis;

import '../../models/sensor_binding.dart';
import '../../models/sensor_event.dart';
import 'sensor_engine.dart';

/// Sends a turn of a wheel or a rotary encoder where its binding says.
///
/// [detents] is what scrolling sends along [axis], and [crossed] the whole
/// detents that were passed, which run the actions and are reported to the
/// app.
void sendSteps(
  SensorEngine engine, {
  required Axis axis,
  required double detents,
  required int crossed,
}) {
  final deviceOutput = engine.context.deviceOutput;
  switch (engine.binding) {
    case ScrollMotionBinding(:final speed) when detents != 0:
      switch (axis) {
        case Axis.vertical:
          deviceOutput?.scrollMouse(vertical: detents * speed);
        case Axis.horizontal:
          deviceOutput?.scrollMouse(horizontal: detents * speed);
      }
    case StepBinding(:final increase, :final decrease):
      for (var i = 0; i < crossed.abs(); i++) {
        engine.context.tapAction(crossed > 0 ? increase : decrease);
      }
    default:
      break;
  }
  if (crossed != 0) {
    engine.context.emit(SensorStepEvent(engine.sensorId, steps: crossed));
  }
}
