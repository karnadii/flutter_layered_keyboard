import 'dart:math' as math;

import '../../devices/engines/hat_switch_composer.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../sensor_direction.dart';
import 'direction_output.dart';
import 'sensor_contact.dart';
import 'sensor_engine.dart';
import 'steered_sensor_engine.dart';

/// Sectors with an optional centre button.
final class DPadEngine extends SteeredSensorEngine {
  /// Creates a D-pad engine for the sensor of [context].
  DPadEngine({required super.context});

  late final DirectionOutput _output = DirectionOutput(
    context: context,
    defaultRepeat: DirectionRepeat.hold,
  );
  Set<SensorDirection> _directions = const {};
  bool _isInCenter = false;

  DPadSensor get _sensor => sensor as DPadSensor;

  // A held direction keeps its key, and the next one may do something else.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) => true;

  @override
  void onSteerStart(SensorContact contact) {
    _update(contact);
    final key = pressKeyBinding;
    if (_isInCenter && key != null) press.down(key, feedback);
  }

  @override
  void onSteer(SensorContact contact, SensorContact previous) =>
      _update(contact);

  void _update(SensorContact contact) {
    final sensor = _sensor;
    final bounds = contact.sensorRect;
    final radius = math.min(bounds.width, bounds.height) / 2;
    // In the sensor's own frame, so a turned pad's up is its own up.
    final offset = contact.localPosition - (bounds.center - bounds.topLeft);
    _isInCenter =
        sensor.pressKeyId != null &&
        radius > 0 &&
        offset.distance <= sensor.centerRadius * radius;
    if (!_isInCenter) press.cancel();
    _setDirections(
      _isInCenter
          ? const {}
          : DPadSectors(
              directions: sensor.directions,
              diagonalAngle: sensor.diagonalAngle,
            ).resolve(offset.dx, offset.dy).map(SensorDirection.ofDPad).toSet(),
    );
  }

  void _setDirections(Set<SensorDirection> directions) {
    _directions = directions;
    final current = binding;
    _output.update(
      directions,
      current is DirectionBinding ? current : null,
      feedback,
    );
  }

  @override
  void onSteerEnd(SensorContact contact, {required bool isCancelled}) {
    if (!isCancelled) {
      if (press.isDown) {
        press.up(feedback);
      } else if (_isInCenter) {
        tapPressKey();
      }
    }
    _letGo();
  }

  void _letGo() {
    press.cancel();
    _output.stop();
    _directions = const {};
    _isInCenter = false;
  }

  @override
  void onSequenceEnd() {
    super.onSequenceEnd();
    _letGo();
  }

  @override
  void onDetach() => _output.pause();

  @override
  void onAttach() => _output.resume(feedback);

  @override
  void releaseAll() {
    super.releaseAll();
    _letGo();
    stopSteering();
  }

  @override
  void onDispose() => _output.stop();

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(
    direction: _directions.length == 1 ? _directions.single : null,
    directions: _directions,
    isCenterPressed: _isInCenter,
  );
}
