import 'dart:math' as math;

import '../../devices/engines/hat_switch_composer.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../region_direction.dart';
import 'direction_output.dart';
import 'region_contact.dart';
import 'sensor_engine.dart';

/// Sectors with an optional centre button.
final class DPadEngine extends SensorEngine {
  /// Creates a D-pad engine for [sensor].
  DPadEngine({
    required super.sensorId,
    required super.controller,
    required super.runtime,
    required DPadSensor super.sensor,
  });

  late final DirectionOutput _output = DirectionOutput(
    controller: controller,
    runtime: runtime,
    defaultRepeat: DirectionRepeat.hold,
  );
  Set<RegionDirection> _directions = const {};
  bool _isInCenter = false;
  int? _primaryPointer;

  DPadSensor get _sensor => sensor as DPadSensor;

  // A held direction keeps its key, and the next one may do something else.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) => true;

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _update(contact);
    final key = pressKey;
    if (_isInCenter && key != null) press.down(key, feedback);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    _update(contact);
  }

  void _update(RegionContact contact) {
    final sensor = _sensor;
    final bounds = contact.regionRect;
    final radius = math.min(bounds.width, bounds.height) / 2;
    final offset = contact.globalPosition - bounds.center;
    _isInCenter =
        sensor.pressKey != null &&
        radius > 0 &&
        offset.distance <= sensor.centerRadius * radius;
    if (!_isInCenter) press.cancel();
    _setDirections(
      _isInCenter
          ? const {}
          : DPadSectors(
              directions: sensor.directions,
              diagonalAngle: sensor.diagonalAngle,
            ).resolve(offset.dx, offset.dy).map(RegionDirection.ofDPad).toSet(),
    );
  }

  void _setDirections(Set<RegionDirection> directions) {
    _directions = directions;
    final current = binding;
    _output.update(
      directions,
      current is DirectionBinding ? current : null,
      feedback,
    );
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    if (press.isDown) {
      press.up(feedback);
    } else if (_isInCenter) {
      tapPressKey();
    }
  }

  @override
  void onSequenceEnd() {
    press.cancel();
    _output.stop();
    _directions = const {};
    _isInCenter = false;
    _primaryPointer = null;
  }

  @override
  void onDetach() => _output.pause();

  @override
  void onAttach() => _output.resume(feedback);

  @override
  void onDispose() => _output.stop();

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    direction: _directions.length == 1 ? _directions.single : null,
    directions: _directions,
    isCenterPressed: _isInCenter,
  );
}
