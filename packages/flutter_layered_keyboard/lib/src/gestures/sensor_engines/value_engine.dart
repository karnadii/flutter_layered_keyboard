import '../../devices/engines/knob_turn.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../layout/slider_geometry.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../../models/sensor_event.dart';
import 'knob_motion.dart';
import 'sensor_contact.dart';
import 'sensor_engine.dart';
import 'steered_sensor_engine.dart';

/// A knob or a slider that stands at a value.
///
/// The controller keeps the value, one for each thing the control does on some
/// layer. A touch stays with the value it began to move.
final class ValueEngine extends SteeredSensorEngine {
  /// Creates a value engine for the sensor of [context].
  ValueEngine({required super.context});

  KnobTurn? _turn;
  bool _hasChanged = false;

  /// How far the control has to leave an end before it counts again.
  static const double _endMargin = 0.05;

  bool _isAtEnd = false;

  /// The value under the finger before it snaps to a step.
  double _rawValue = 0;

  ValueSensor get _sensor => sensor as ValueSensor;

  double get _value => storedValueOf(binding) ?? _sensor.initialValue;

  @override
  void onSteerStart(SensorContact contact) {
    _hasChanged = false;
    _rawValue = _value;
    // The axis may have gone to rest since the last touch, when the app was
    // paused.
    _applyAxis();
    switch (_sensor) {
      case KnobSensor(:final motion):
        _turn = startKnobTurn(contact, motion);
      case SliderSensor(:final shouldJumpToTouch):
        if (shouldJumpToTouch) {
          _moveTo(_geometryOf(contact).valueAt(contact.localPosition));
        }
      case UnlistedValueSensor():
        throw StateError('Never made.');
    }
  }

  @override
  void onSteer(SensorContact contact, SensorContact previous) {
    switch (_sensor) {
      case KnobSensor(:final sweepAngle):
        final turn = _turn;
        if (turn == null) return;
        _moveTo(_rawValue + updateKnobTurn(turn, contact) / sweepAngle);
      case SliderSensor():
        final geometry = _geometryOf(contact);
        _moveTo(
          _rawValue +
              geometry.valueAt(contact.localPosition) -
              geometry.valueAt(previous.localPosition),
        );
      case UnlistedValueSensor():
        throw StateError('Never made.');
    }
  }

  SliderGeometry _geometryOf(SensorContact contact) {
    final slider = sensor as SliderSensor;
    return SliderGeometry(
      contact.sensorRect.size,
      axis: slider.axis,
      hasLabel: label != null,
    );
  }

  /// Moves the control to [raw], which stops at both ends.
  void _moveTo(double raw) {
    _rawValue = raw.clamp(0.0, 1.0);
    final steps = _sensor.steps;
    final from = _value;
    final to = steps == null ? _rawValue : (_rawValue * steps).round() / steps;
    if (to == from) return;
    _hasChanged = true;
    storeValueOf(binding, to);
    _applyAxis();
    if (steps == null) {
      _updateEnd(to);
    } else {
      _runSteps((to * steps).round() - (from * steps).round());
    }
    _report(isChanging: isSequenceActive);
  }

  /// Reports an end once, until the control has clearly left it.
  ///
  /// A finger trembles at the end, which must not buzz.
  void _updateEnd(double value) {
    if (value > _endMargin && value < 1 - _endMargin) _isAtEnd = false;
    if (_isAtEnd || (value != 0 && value != 1)) return;
    _isAtEnd = true;
    feedback.perform(const KeyboardFeedbackEvent(KeyboardFeedbackType.limit));
  }

  void _runSteps(int steps) {
    if (steps != 0) {
      feedback.perform(
        KeyboardFeedbackEvent(KeyboardFeedbackType.detent, count: steps.abs()),
      );
    }
    if (binding case StepBinding(:final increase, :final decrease)) {
      for (var i = 0; i < steps.abs(); i++) {
        context.tapAction(steps > 0 ? increase : decrease);
      }
    }
  }

  void _applyAxis() => _applyAxisOf(binding, _value);

  void _applyAxisOf(SensorBinding? binding, double value) {
    if (binding case AxisMotionBinding(:final axis)) {
      final config = context.deviceOutput?.auxiliaryAxis(axis);
      if (config == null) return;
      context.deviceOutput?.setAuxiliaryAxis(
        axis,
        config.min + value * (config.max - config.min),
      );
    }
  }

  void _report({required bool isChanging}) => context.emit(
    SensorValueEvent(
      sensorId,
      value: _value,
      isChanging: isChanging,
      layerName: bindingLayerName,
    ),
  );

  /// Takes the [value] that the app set for [target].
  ///
  /// The axis follows at once, also when another layer is shown: it holds its
  /// value there too.
  void handleValueSet(SensorBinding? target, double value) {
    _applyAxisOf(target, value);
    if (target != binding) return;
    _rawValue = value;
    notifyListeners();
  }

  /// Steps the value up for a screen reader.
  @override
  void increase() => _step(1);

  /// Steps the value down for a screen reader.
  @override
  void decrease() => _step(-1);

  void _step(int direction) {
    _moveTo(_value + direction / (_sensor.steps ?? 10));
    notifyListeners();
  }

  @override
  void onSteerEnd(SensorContact contact, {required bool isCancelled}) =>
      _letGo();

  @override
  void onSequenceEnd() {
    super.onSequenceEnd();
    _letGo();
  }

  void _letGo() {
    _turn = null;
    if (_hasChanged) _report(isChanging: false);
    _hasChanged = false;
  }

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(value: _value);
}
