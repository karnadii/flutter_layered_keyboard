import 'package:flutter/painting.dart' show Axis;

import '../../controller/layered_keyboard_controller.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import '../../models/region_event.dart';

/// Sends a turn of a wheel or a rotary encoder through [output], if any.
///
/// [detents] is what scrolling sends along [axis], and [crossed] the whole
/// detents that were passed, which run the actions and are reported to the
/// app.
void sendWheelOutput({
  required LayeredKeyboardController controller,
  required String regionId,
  required WheelOutput? output,
  required Axis axis,
  required double detents,
  required int crossed,
}) {
  switch (output) {
    case null:
      break;
    case ScrollWheelOutput():
      if (detents == 0) break;
      switch (axis) {
        case Axis.vertical:
          controller.deviceSource?.scrollMouse(vertical: detents);
        case Axis.horizontal:
          controller.deviceSource?.scrollMouse(horizontal: detents);
      }
    case ActionsWheelOutput(:final increase, :final decrease):
      final action = crossed > 0 ? increase : decrease;
      for (var i = 0; i < crossed.abs(); i++) {
        controller.tapKeyForOutput(
          KeyBinding(action: action, label: action.defaultLabel),
        );
      }
  }
  if (crossed != 0) {
    controller.emitRegionEvent(RegionStepEvent(regionId, steps: crossed));
  }
}
