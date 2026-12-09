import 'package:flutter/painting.dart' show Axis;

import '../../devices/emulation_time.dart';
import '../../devices/engines/trigger_threshold.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_region.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// One trigger's travel, driving a gamepad trigger or an auxiliary axis.
final class TriggerEngine extends RegionEngine {
  /// Creates a trigger engine for [region].
  TriggerEngine({
    required super.regionId,
    required super.controller,
    required TriggerRegion super.region,
  });

  double _value = 0;
  bool _isDigitalPressed = false;
  EmulationTimer? _resetTimer;
  int? _primaryPointer;

  TriggerRegion get _region => switch (region) {
    TriggerRegion region => region,
    _ => const TriggerRegion(),
  };

  TriggerThreshold? get _threshold {
    final threshold = _region.digitalThreshold;
    if (threshold == null) return null;
    return TriggerThreshold(
      threshold: threshold,
      hysteresis: _region.hysteresis,
    );
  }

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
    final region = _region;
    double value;
    if (region.usesPressure && contact.pressureMax > contact.pressureMin) {
      value =
          (contact.pressure - contact.pressureMin) /
          (contact.pressureMax - contact.pressureMin);
    } else {
      final rect = contact.regionRect;
      final local = contact.localPosition;
      value = switch (region.axis) {
        Axis.vertical => rect.height <= 0 ? 0 : 1 - local.dy / rect.height,
        Axis.horizontal => rect.width <= 0 ? 0 : local.dx / rect.width,
      };
    }
    value = value.clamp(0.0, 1.0);
    if (value == _value) return;
    _value = value;
    _applyTarget();
    _updateDigital();
    if (_value == 1 && _region.digitalButton == null) {
      environment.feedback.perform(KeyboardFeedbackType.limit);
    }
  }

  void _applyTarget() {
    final source = controller.deviceSource;
    if (source == null) return;
    switch (_region.target) {
      case LeftTriggerTarget():
        source.setLeftTrigger(_value);
      case RightTriggerTarget():
        source.setRightTrigger(_value);
      case AxisTriggerTarget(:final axis):
        final config = controller.devices?.gamepad?.config.auxiliaryAxes[axis];
        final mapped = config == null
            ? _value
            : config.clamp(
                config.restingValue +
                    _value * (config.max - config.restingValue),
              );
        source.setAuxiliaryAxis(axis, mapped);
    }
  }

  void _updateDigital() {
    final threshold = _threshold;
    final button = _region.digitalButton;
    if (threshold == null || button == null) return;
    final pressed = threshold.resolve(_value, wasPressed: _isDigitalPressed);
    if (pressed == _isDigitalPressed) return;
    _isDigitalPressed = pressed;
    final source = controller.deviceSource;
    environment.feedback.perform(
      pressed ? KeyboardFeedbackType.press : KeyboardFeedbackType.release,
    );
    if (pressed) {
      source?.pressGamepadButton(button);
    } else {
      source?.releaseGamepadButton(button);
    }
  }

  void _releaseDigital() {
    if (!_isDigitalPressed) return;
    _isDigitalPressed = false;
    final button = _region.digitalButton;
    if (button != null) controller.deviceSource?.releaseGamepadButton(button);
  }

  void _resetValue() {
    if (_value == 0) return;
    _value = 0;
    _applyTarget();
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _releaseDigital();
    if (_region.isSelfCentering) _resetValue();
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _releaseDigital();
    if (_region.isSelfCentering) _resetValue();
  }

  @override
  void onSequenceEnd() {
    _releaseDigital();
    _primaryPointer = null;
    // Contacts are still held when the host ends the sequence itself, on a
    // layer hand-over or when the keyboard goes away. A normal end has none
    // left, and a trigger that does not self-centre keeps its value.
    if (!hasContacts) return;
    _value = 0;
    _applyTarget();
  }

  @override
  void onDispose() {
    _resetTimer?.cancel();
    _resetTimer = null;
    _releaseDigital();
    _value = 0;
    _applyTarget();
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
    _applyTarget();
    _updateDigital();
    if (_region.isSelfCentering) {
      _resetTimer?.cancel();
      _resetTimer = controller.devices?.scheduler.schedule(
        controller.minimumTapDuration,
        () {
          _resetTimer = null;
          if (isSequenceActive) return;
          _releaseDigital();
          _resetValue();
          notifyListeners();
        },
      );
    }
    notifyListeners();
  }

  @override
  RegionPressVisuals get visuals =>
      RegionPressVisuals(value: _value, isThresholdReached: _isDigitalPressed);
}
