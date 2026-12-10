import 'package:flutter/painting.dart' show Axis;

import '../../devices/emulation_time.dart';
import '../../devices/engines/trigger_threshold.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import 'region_contact.dart';
import 'sensor_engine.dart';

/// One trigger's travel, driving a gamepad trigger or an auxiliary axis.
final class TriggerEngine extends SensorEngine {
  /// Creates a trigger engine for [sensor].
  TriggerEngine({
    required super.sensorId,
    required super.controller,
    required TriggerSensor super.sensor,
  });

  double _value = 0;

  /// How far the trigger has to come back before its end counts again.
  static const double _endReturn = 0.95;

  bool _isAtEnd = false;
  bool _isPastThreshold = false;
  EmulationTimer? _resetTimer;
  int? _primaryPointer;

  /// What was moved away from its resting value, so it can go back.
  final Set<SensorBinding> _moved = {};

  TriggerSensor get _sensor => sensor as TriggerSensor;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _update(contact);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    _update(contact);
  }

  void _update(RegionContact contact) {
    final sensor = _sensor;
    double value;
    if (sensor.usesPressure && contact.pressureMax > contact.pressureMin) {
      value =
          (contact.pressure - contact.pressureMin) /
          (contact.pressureMax - contact.pressureMin);
    } else {
      final rect = contact.regionRect;
      final local = contact.localPosition;
      value = switch (sensor.axis) {
        Axis.vertical => rect.height <= 0 ? 0 : 1 - local.dy / rect.height,
        Axis.horizontal => rect.width <= 0 ? 0 : local.dx / rect.width,
      };
    }
    value = value.clamp(0.0, 1.0);
    if (value == _value) return;
    _value = value;
    _applyValue();
    _updatePress();
    _updateEnd();
  }

  /// Reports the end of the travel once, until the trigger has clearly left it.
  ///
  /// A thumb trembles at the end, which must not buzz.
  void _updateEnd() {
    if (_value < _endReturn) _isAtEnd = false;
    if (_isAtEnd || _value < 1) return;
    _isAtEnd = true;
    // The key under the trigger answers instead.
    if (_sensor.pressKey != null) return;
    environment.feedback.perform(KeyboardFeedbackType.limit);
  }

  void _applyValue() {
    final binding = this.binding;
    if (binding == null) return;
    _send(binding, _value);
    if (_value == 0) {
      _moved.remove(binding);
    } else {
      _moved.add(binding);
    }
  }

  void _send(SensorBinding binding, double value) {
    final source = controller.deviceSource;
    if (source == null) return;
    switch (binding) {
      case LeftTriggerMotionBinding():
        source.setLeftTrigger(value);
      case RightTriggerMotionBinding():
        source.setRightTrigger(value);
      case AxisMotionBinding(:final axis):
        final config = controller.devices?.gamepad?.config.auxiliaryAxes[axis];
        final mapped = config == null
            ? value
            : config.clamp(
                config.restingValue +
                    value * (config.max - config.restingValue),
              );
        source.setAuxiliaryAxis(axis, mapped);
      default:
        break;
    }
  }

  void _updatePress() {
    final sensor = _sensor;
    if (sensor.pressKey == null) return;
    final isPast = TriggerThreshold(
      threshold: sensor.pressThreshold,
      hysteresis: sensor.hysteresis,
    ).resolve(_value, wasPressed: _isPastThreshold);
    if (isPast == _isPastThreshold) return;
    _isPastThreshold = isPast;
    final key = pressKey;
    if (!isPast) {
      press.up(environment.feedback);
    } else if (key != null) {
      press.down(key, environment.feedback);
    }
  }

  /// Lets the trigger go, with its key up.
  void _releaseTrigger() {
    _isPastThreshold = false;
    _isAtEnd = false;
    if (!_sensor.isSelfCentering || _value == 0) return;
    _value = 0;
    _applyValue();
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    press.up(environment.feedback);
    _releaseTrigger();
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    press.cancel();
    _releaseTrigger();
  }

  @override
  void onSequenceEnd() {
    press.cancel();
    _isPastThreshold = false;
    _isAtEnd = false;
    _primaryPointer = null;
    // Contacts are still held when the keyboard goes away. A normal end has
    // none left, and a trigger that does not self-centre keeps its value.
    if (!hasContacts) return;
    _value = 0;
    _applyValue();
  }

  @override
  void onDispose() {
    _resetTimer?.cancel();
    _resetTimer = null;
    for (final binding in _moved) {
      _send(binding, 0);
    }
    _moved.clear();
  }

  /// Steps the value up for a screen reader.
  @override
  void increase() => _step(0.1);

  /// Steps the value down for a screen reader.
  @override
  void decrease() => _step(-0.1);

  void _step(double delta) {
    final next = (_value + delta).clamp(0.0, 1.0);
    if (next == _value) return;
    _value = next;
    _applyValue();
    _updatePress();
    if (_sensor.isSelfCentering) {
      _resetTimer?.cancel();
      _resetTimer = controller.devices?.scheduler.schedule(
        controller.minimumTapDuration,
        () {
          _resetTimer = null;
          if (isSequenceActive) return;
          press.up(environment.feedback);
          _releaseTrigger();
          notifyListeners();
        },
      );
    }
    notifyListeners();
  }

  @override
  RegionPressVisuals get visuals =>
      RegionPressVisuals(value: _value, isThresholdReached: _isPastThreshold);
}
