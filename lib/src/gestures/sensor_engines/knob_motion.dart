import 'dart:ui' show Offset;

import '../../devices/engines/knob_turn.dart';
import '../../models/keyboard_sensor.dart';
import 'region_contact.dart';

/// The largest knob that [KnobMotion.automatic] drags instead of turns.
const double _largestDraggedKnob = 80;

/// Starts measuring the turn of a knob touched by [contact].
KnobTurn startKnobTurn(RegionContact contact, KnobMotion motion) {
  final rect = contact.regionRect;
  final turn = KnobTurn(
    radius: rect.shortestSide / 2,
    isDragged: switch (motion) {
      KnobMotion.automatic => rect.shortestSide <= _largestDraggedKnob,
      KnobMotion.turn => false,
      KnobMotion.drag => true,
    },
  );
  final position = contact.localPosition - rect.size.center(_origin);
  return turn..start(position.dx, position.dy);
}

/// The degrees that [contact] turned the knob since the last call.
double updateKnobTurn(KnobTurn turn, RegionContact contact) {
  final position =
      contact.localPosition - contact.regionRect.size.center(_origin);
  return turn.move(position.dx, position.dy);
}

const _origin = Offset.zero;
