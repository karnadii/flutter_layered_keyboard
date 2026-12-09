import 'package:flutter/painting.dart' show Axis;

import '../../devices/engines/knob_turn.dart';
import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import 'knob_motion.dart';
import 'region_contact.dart';
import 'region_engine.dart';
import 'wheel_output_sender.dart';

/// An endless knob that clicks in detents and can be pressed.
final class RotaryEncoderEngine extends RegionEngine {
  /// Creates an encoder engine for [region].
  RotaryEncoderEngine({
    required super.regionId,
    required super.controller,
    required RotaryEncoderRegion super.region,
  });

  KnobTurn? _turn;
  WheelDetents? _detents;
  int? _primaryPointer;
  bool _hasTurned = false;

  /// The turn in detents, which a later touch carries on from.
  double _travel = 0;

  RotaryEncoderRegion get _region => region as RotaryEncoderRegion;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _hasTurned = false;
    _turn = startKnobTurn(contact, _region.motion);
    _detents = WheelDetents(detentPixels: 360 / _region.detentsPerTurn);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    final turn = _turn;
    final detents = _detents;
    if (contact.pointer != _primaryPointer || turn == null || detents == null) {
      return;
    }
    final degrees = updateKnobTurn(turn, contact);
    if (degrees == 0) return;
    final step = detents.add(degrees);
    _travel += step.detents;
    if (step.crossed == 0) return;
    _hasTurned = true;
    _send(step.crossed);
  }

  void _send(int detents) {
    sendWheelOutput(
      controller: controller,
      regionId: regionId,
      output: _region.output,
      axis: Axis.vertical,
      // A knob turned clockwise goes on through the content, which is down.
      detents: -detents.toDouble(),
      crossed: detents,
    );
    for (var i = 0; i < detents.abs(); i++) {
      environment.feedback.perform(KeyboardFeedbackType.wheelDetent);
    }
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (isLast && !_hasTurned && !hasMoved && maxPointers == 1) press();
  }

  /// Runs the press action, if there is one.
  void press() {
    final action = _region.pressAction;
    if (action == null) return;
    environment.feedback.perform(KeyboardFeedbackType.press);
    controller.tapKeyForOutput(
      KeyBinding(action: action, label: action.defaultLabel),
    );
  }

  /// Turns one detent clockwise for a screen reader.
  @override
  void increase() => _step(1);

  /// Turns one detent back for a screen reader.
  @override
  void decrease() => _step(-1);

  void _step(int detents) {
    _send(detents);
    _travel += detents;
    notifyListeners();
  }

  @override
  void onSequenceEnd() {
    // An encoder rests in a detent, never between two.
    _travel = _travel.roundToDouble();
    _turn = null;
    _detents = null;
    _primaryPointer = null;
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(travel: _travel);
}
