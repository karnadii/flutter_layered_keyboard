import 'dart:async';

import 'package:flutter/painting.dart' show Axis, Offset;

import '../../devices/engines/knob_turn.dart';
import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import 'knob_motion.dart';
import 'sensor_contact.dart';
import 'sensor_engine.dart';
import 'steered_sensor_engine.dart';
import 'step_output.dart';

/// An endless knob that clicks in detents and can be pressed.
///
/// A finger that rests on it presses its key and holds it, and can then turn
/// the knob with the key down.
final class RotaryEncoderEngine extends SteeredSensorEngine {
  /// Creates an encoder engine for the sensor of [context].
  RotaryEncoderEngine({required super.context});

  /// How far a finger may tremble and still rest, in logical pixels.
  static const double _restSlop = 6;

  KnobTurn? _turn;
  WheelDetents? _detents;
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
  void onSteerStart(SensorContact contact) {
    _downPosition = contact.localPosition;
    _hasTurned = false;
    _turn = startKnobTurn(contact, _sensor.motion);
    _detents = WheelDetents(detentPixels: 360 / _sensor.detentsPerTurn);
    if (pressKeyBinding != null) {
      _restTimer = Timer(environment.longPressDuration, _pressResting);
    }
  }

  void _pressResting() {
    _restTimer = null;
    final key = pressKeyBinding;
    if (key == null) return;
    press.down(key, feedback, isHeldAlready: true);
    notifyListeners();
  }

  void _stopResting() {
    _restTimer?.cancel();
    _restTimer = null;
  }

  @override
  void onPointerDown(SensorContact contact) {
    _stopResting();
    super.onPointerDown(contact);
  }

  @override
  void onSteer(SensorContact contact, SensorContact previous) {
    final turn = _turn;
    final detents = _detents;
    if (turn == null || detents == null) return;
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
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.detent, count: detents.abs()),
    );
  }

  @override
  void onSteerEnd(SensorContact contact, {required bool isCancelled}) {
    if (!isCancelled) {
      if (press.isDown) {
        // A key that was held to turn the knob did its work already.
        press.up(feedback, isTap: !_hasTurned);
      } else if (!_hasTurned && !hasMoved && maxPointers == 1) {
        tapPressKey();
      }
    }
    _letGo();
  }

  void _letGo() {
    _stopResting();
    press.cancel();
    // An encoder rests in a detent, never between two.
    _travel = _travel.roundToDouble();
    _turn = null;
    _detents = null;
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
    super.onSequenceEnd();
    _letGo();
  }

  @override
  void releaseAll() {
    super.releaseAll();
    _stopResting();
  }

  @override
  void onDispose() => _stopResting();

  @override
  SensorPressVisuals get visuals =>
      SensorPressVisuals(travel: _travel, isCenterPressed: press.isDown);
}
