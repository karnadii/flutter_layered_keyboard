import 'package:flutter/painting.dart' show Axis;

import '../../devices/engines/wheel_detents.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// Finger travel that turns into wheel detents, scrolling or tapping actions.
final class WheelEngine extends RegionEngine {
  /// Creates a wheel engine for [region].
  WheelEngine({
    required super.regionId,
    required super.controller,
    required WheelRegion super.region,
  });

  WheelDetents? _detents;
  int? _primaryPointer;

  /// The turn of the wheel in detents, which a later touch carries on from.
  double _travel = 0;

  WheelRegion get _region => switch (region) {
    WheelRegion region => region,
    _ => const WheelRegion(),
  };

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _detents = WheelDetents(detentPixels: _region.detentPixels);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final detents = _detents;
    if (detents == null) return;
    // Unscaled logical pixels: a detent is the same finger travel at any
    // keyboard width. Up and right are positive, as in HID.
    final travel = switch (_region.axis) {
      Axis.vertical => -contact.delta.dy,
      Axis.horizontal => contact.delta.dx,
    };
    if (travel == 0) return;
    final step = detents.add(travel);
    _travel += step.detents;
    _handleStep(step.detents, step.crossed);
  }

  void _handleStep(double detents, int crossed) {
    _applyOutput(detents, crossed);
    for (var i = 0; i < crossed.abs(); i++) {
      environment.feedback.perform(KeyboardFeedbackType.wheelDetent);
    }
  }

  void _applyOutput(double detents, int crossed) {
    final output = _region.output;
    switch (output) {
      case ScrollWheelOutput():
        final amount = _region.isNotched ? crossed.toDouble() : detents;
        if (amount == 0) return;
        switch (_region.axis) {
          case Axis.vertical:
            controller.deviceSource?.scrollMouse(vertical: amount);
          case Axis.horizontal:
            controller.deviceSource?.scrollMouse(horizontal: amount);
        }
      case ActionsWheelOutput(:final increase, :final decrease):
        if (crossed == 0) return;
        final action = crossed > 0 ? increase : decrease;
        for (var i = 0; i < crossed.abs(); i++) {
          controller.tapKeyForOutput(
            KeyBinding(action: action, label: action.defaultLabel),
          );
        }
    }
  }

  /// Emits one detent up or right for a screen reader.
  @override
  void increase() => _emitDetent(1);

  /// Emits one detent down or left for a screen reader.
  @override
  void decrease() => _emitDetent(-1);

  void _emitDetent(int direction) {
    _applyOutput(direction.toDouble(), direction);
    environment.feedback.perform(KeyboardFeedbackType.wheelDetent);
    _travel += direction;
    notifyListeners();
  }

  @override
  void onSequenceEnd() {
    // A wheel rests in a detent, never between two.
    _travel = _travel.roundToDouble();
    _detents = null;
    _primaryPointer = null;
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    detentFraction: _detents?.fraction ?? 0,
    travel: _travel,
  );
}
