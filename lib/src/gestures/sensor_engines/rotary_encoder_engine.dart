import 'dart:async';

import 'package:flutter/painting.dart' show Axis, Offset;

import '../../devices/engines/knob_turn.dart';
import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import 'knob_motion.dart';
import 'region_contact.dart';
import 'sensor_engine.dart';
import 'step_output.dart';

/// An endless knob that clicks in detents and can be pressed.
///
/// A finger that rests on it presses its key and holds it, and can then turn
/// the knob with the key down.
final class RotaryEncoderEngine extends SensorEngine {
  /// Creates an encoder engine for [sensor].
  RotaryEncoderEngine({
    required super.sensorId,
    required super.controller,
    required RotaryEncoderSensor super.sensor,
  });

  /// How far a finger may tremble and still rest, in logical pixels.
  static const double _restSlop = 6;

  KnobTurn? _turn;
  WheelDetents? _detents;
  int? _primaryPointer;
  bool _hasTurned = false;
  Timer? _restTimer;
  Offset _downPosition = Offset.zero;

  /// The turn in detents, which a later touch carries on from.
  double _travel = 0;

  RotaryEncoderSensor get _sensor => sensor as RotaryEncoderSensor;

  // Each detent stands alone, so the next one may do something else.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) => true;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _downPosition = contact.localPosition;
    _hasTurned = false;
    _turn = startKnobTurn(contact, _sensor.motion);
    _detents = WheelDetents(detentPixels: 360 / _sensor.detentsPerTurn);
    if (pressKey != null) {
      _restTimer = Timer(environment.longPressDuration, _pressResting);
    }
  }

  void _pressResting() {
    _restTimer = null;
    final key = pressKey;
    if (key == null) return;
    press.down(key, environment.feedback, isHeldAlready: true);
    notifyListeners();
  }

  void _stopResting() {
    _restTimer?.cancel();
    _restTimer = null;
  }

  @override
  void onPointerDown(RegionContact contact) => _stopResting();

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    final turn = _turn;
    final detents = _detents;
    if (contact.pointer != _primaryPointer || turn == null || detents == null) {
      return;
    }
    if ((contact.localPosition - _downPosition).distance > _restSlop) {
      _stopResting();
    }
    final degrees = updateKnobTurn(turn, contact);
    if (degrees == 0) return;
    final step = detents.add(degrees);
    _travel += step.detents;
    if (step.crossed == 0) return;
    _stopResting();
    _hasTurned = true;
    _send(step.crossed);
  }

  void _send(int detents) {
    sendSteps(
      this,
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
    if (!isLast) return;
    if (press.isDown) {
      // A key that was held to turn the knob did its work already.
      press.up(environment.feedback, isTap: !_hasTurned);
    } else if (!_hasTurned && !hasMoved && maxPointers == 1) {
      tapPressKey();
    }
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
    _stopResting();
    press.cancel();
    // An encoder rests in a detent, never between two.
    _travel = _travel.roundToDouble();
    _turn = null;
    _detents = null;
    _primaryPointer = null;
  }

  @override
  void onDispose() => _stopResting();

  @override
  RegionPressVisuals get visuals =>
      RegionPressVisuals(travel: _travel, isCenterPressed: press.isDown);
}
