import '../../devices/engines/knob_turn.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../layout/slider_geometry.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import '../../models/region_event.dart';
import 'knob_motion.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// A knob or a slider that stands at a value.
///
/// The controller keeps the value, so it outlives this engine when a layer
/// without the region is shown.
final class ValueEngine extends RegionEngine {
  /// Creates a value engine for [region].
  ValueEngine({
    required super.regionId,
    required super.controller,
    required ValueRegion super.region,
  });

  int? _primaryPointer;
  KnobTurn? _turn;
  bool _hasChanged = false;

  /// The value under the finger before it snaps to a step.
  double _rawValue = 0;

  ValueRegion get _region => region as ValueRegion;

  double get _value =>
      controller.storedRegionValue(regionId) ?? _region.initialValue;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _hasChanged = false;
    _rawValue = _value;
    // The axis may have gone to rest since the last touch, when the app was
    // paused.
    _applyAxis();
    switch (_region) {
      case KnobRegion(:final motion):
        _turn = startKnobTurn(contact, motion);
      case SliderRegion(:final jumpsToTouch):
        if (jumpsToTouch) {
          _moveTo(_geometryOf(contact).valueAt(contact.localPosition));
        }
    }
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    switch (_region) {
      case KnobRegion(:final sweepAngle):
        final turn = _turn;
        if (turn == null) return;
        _moveTo(_rawValue + updateKnobTurn(turn, contact) / sweepAngle);
      case SliderRegion():
        final geometry = _geometryOf(contact);
        _moveTo(
          _rawValue +
              geometry.valueAt(contact.localPosition) -
              geometry.valueAt(previous.localPosition),
        );
    }
  }

  SliderGeometry _geometryOf(RegionContact contact) {
    final region = _region as SliderRegion;
    return SliderGeometry(
      contact.regionRect.size,
      axis: region.axis,
      hasLabel: region.label != null,
    );
  }

  /// Moves the control to [raw], which stops at both ends.
  void _moveTo(double raw) {
    _rawValue = raw.clamp(0.0, 1.0);
    final steps = _region.steps;
    final from = _value;
    final to = steps == null ? _rawValue : (_rawValue * steps).round() / steps;
    if (to == from) return;
    _hasChanged = true;
    controller.storeRegionValue(regionId, to);
    _applyAxis();
    if (steps == null) {
      if (to == 0 || to == 1) {
        environment.feedback.perform(KeyboardFeedbackType.limit);
      }
    } else {
      _runSteps((to * steps).round() - (from * steps).round());
    }
    _report(isChanging: isSequenceActive);
  }

  void _runSteps(int steps) {
    for (var i = 0; i < steps.abs(); i++) {
      environment.feedback.perform(KeyboardFeedbackType.wheelDetent);
    }
    if (_region.output case ActionsValueOutput(
      :final increase,
      :final decrease,
    )) {
      final action = steps > 0 ? increase : decrease;
      for (var i = 0; i < steps.abs(); i++) {
        controller.tapKeyForOutput(
          KeyBinding(action: action, label: action.defaultLabel),
        );
      }
    }
  }

  void _applyAxis() {
    if (_region.output case AxisValueOutput(:final axis)) {
      final config = controller.devices?.gamepad?.config.auxiliaryAxes[axis];
      if (config == null) return;
      controller.deviceSource?.setAuxiliaryAxis(
        axis,
        config.min + _value * (config.max - config.min),
      );
    }
  }

  void _report({required bool isChanging}) => controller.emitRegionEvent(
    RegionValueEvent(regionId, value: _value, isChanging: isChanging),
  );

  /// Shows a value that the app set.
  void handleValueSet() {
    _rawValue = _value;
    _applyAxis();
    notifyListeners();
  }

  /// Steps the value up for a screen reader.
  @override
  void increase() => _step(1);

  /// Steps the value down for a screen reader.
  @override
  void decrease() => _step(-1);

  void _step(int direction) {
    _moveTo(_value + direction / (_region.steps ?? 10));
    notifyListeners();
  }

  @override
  void onSequenceEnd() {
    _primaryPointer = null;
    _turn = null;
    if (_hasChanged) _report(isChanging: false);
    _hasChanged = false;
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(value: _value);
}
