import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../../devices/gamepad_button.dart';
import '../../devices/engines/hat_switch_composer.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../sensor_direction.dart';
import 'direction_output.dart';
import 'motion_ticker.dart';
import 'sensor_contact.dart';
import 'sensor_engine.dart';

/// A stick whose shaped lean drives the gamepad, the mouse or directions.
final class JoystickEngine extends SensorEngine {
  /// Creates a joystick engine for the sensor of [context].
  JoystickEngine({required super.context});

  /// How far the stick must come back before the rim answers again.
  static const double _rimReturn = 0.9;

  /// The pointer speed of a full lean, in logical pixels per second.
  static const double _pointerSpeed = 1200;

  /// The scroll speed of a full lean, in detents per second.
  static const double _scrollSpeed = 20;

  /// The longest touch that still presses the stick.
  static const Duration _pressWindow = Duration(milliseconds: 200);

  late final DirectionOutput _output = DirectionOutput(
    context: context,
    defaultRepeat: DirectionRepeat.hold,
  );
  late final MotionTicker _ticker = MotionTicker(context, _moveMouse);

  Offset _vector = Offset.zero;

  /// The unshaped lean after the last update, for a stick that does not
  /// self-centre.
  Offset _rawHeld = Offset.zero;
  Offset _rawAtDown = Offset.zero;
  Offset _origin = Offset.zero;
  int? _primaryPointer;
  Duration _downTime = Duration.zero;

  /// Whether the stick leans on its rim, which answers once per push.
  bool _isAtRim = false;

  /// What was moved away from its resting value, so it can go back.
  final Set<SensorBinding> _moved = {};

  JoystickSensor get _sensor => sensor as JoystickSensor;

  // A direction that is held keeps its key. A stick that moves something stays
  // with it, or the other one would jump.
  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) =>
      from is DirectionBinding && to is DirectionBinding;

  @override
  void onSequenceStart(SensorContact contact) {
    _primaryPointer = contact.pointer;
    _downTime = contact.timeStamp;
    _rawAtDown = _rawHeld;
    final rect = contact.sensorRect;
    _origin = _sensor.origin == StickOrigin.floating
        ? contact.localPosition
        : rect.center - rect.topLeft;
    _update(contact);
    if (binding case MouseMotionBinding() || ScrollMotionBinding()) {
      _ticker.start();
    }
  }

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) {
    // The first finger steers; another finger on the sensor does not move it.
    if (contact.pointer != _primaryPointer) return;
    _update(contact);
  }

  void _update(SensorContact contact) {
    final rect = contact.sensorRect;
    final radius = math.min(rect.width, rect.height) / 2;
    if (radius <= 0) {
      _setVector(Offset.zero);
      return;
    }
    final raw = _sensor.origin == StickOrigin.floating
        ? _rawAtDown + (contact.localPosition - _origin) / radius
        : (contact.localPosition - (rect.center - rect.topLeft)) / radius;
    _rawHeld = raw;
    final shaped = _sensor.response.apply(raw.dx, raw.dy);
    _setVector(Offset(shaped.x, shaped.y));
  }

  void _setVector(Offset vector) {
    if (vector == _vector) return;
    _vector = vector;
    _applyVector();
    _updateRim();
  }

  void _updateRim() {
    final tilt = _vector.distance;
    if (tilt < _rimReturn) _isAtRim = false;
    if (_isAtRim || tilt < 0.999) return;
    _isAtRim = true;
    // Directions answer each push instead.
    if (binding is! MotionBinding) return;
    feedback.perform(const KeyboardFeedbackEvent(KeyboardFeedbackType.limit));
  }

  void _applyVector() {
    switch (binding) {
      case final DirectionBinding binding:
        final directions = DPadSectors(
          directions: _sensor.directions,
        ).resolve(_vector.dx, _vector.dy).map(SensorDirection.ofDPad).toSet();
        _output.update(directions, binding, feedback);
      case LeftStickMotionBinding() ||
          RightStickMotionBinding() ||
          AxesMotionBinding():
        _send(binding!, _vector);
        if (_vector == Offset.zero) {
          _moved.remove(binding);
        } else {
          _moved.add(binding!);
        }
      default:
        break;
    }
  }

  void _send(SensorBinding binding, Offset vector) {
    final source = context.deviceOutput;
    switch (binding) {
      case LeftStickMotionBinding():
        source?.setLeftStick(vector.dx, vector.dy);
      case RightStickMotionBinding():
        source?.setRightStick(vector.dx, vector.dy);
      case AxesMotionBinding(:final x, :final y):
        if (x != null) source?.setAuxiliaryAxis(x, _axisValue(x, vector.dx));
        if (y != null) source?.setAuxiliaryAxis(y, _axisValue(y, vector.dy));
      default:
        break;
    }
  }

  void _moveMouse(Duration elapsed) {
    if (_vector == Offset.zero) return;
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final source = context.deviceOutput;
    switch (binding) {
      case MouseMotionBinding(:final speed):
        final delta = _vector * _pointerSpeed * speed * seconds;
        source?.moveMouse(delta.dx, delta.dy);
      case ScrollMotionBinding(:final speed):
        final detents = _vector * _scrollSpeed * speed * seconds;
        final hasHorizontal = context.deviceOutput?.hasHorizontalWheel ?? false;
        // HID wheel signs: up and right are positive, screen Y is down.
        source?.scrollMouse(
          vertical: -detents.dy,
          horizontal: hasHorizontal ? detents.dx : 0,
        );
      default:
        break;
    }
  }

  /// Maps a stick value onto an auxiliary axis around its resting value.
  ///
  /// The negative half of a unipolar axis reaches its minimum, and the resting
  /// value is what a centred stick gives.
  double _axisValue(AuxiliaryAxis axis, double value) {
    final config = context.deviceOutput?.auxiliaryAxis(axis);
    if (config == null) return value;
    final rest = config.restingValue;
    final mapped = value >= 0
        ? rest + value * (config.max - rest)
        : rest + value * (rest - config.min);
    return mapped.clamp(config.min, config.max).toDouble();
  }

  void _letGo() {
    if (!_sensor.isSelfCentering) return;
    _rawHeld = Offset.zero;
    _setVector(Offset.zero);
  }

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) {
    if (!isLast) return;
    final isTap =
        !hasMoved &&
        maxPointers == 1 &&
        contact.timeStamp - _downTime <= _pressWindow;
    _letGo();
    if (isTap) tapPressKey();
  }

  @override
  void onPointerCancel(SensorContact contact, {required bool isLast}) {
    if (isLast) _letGo();
  }

  @override
  void onSequenceEnd() {
    _output.stop();
    _ticker.stop();
    _primaryPointer = null;
    // Contacts are still held when the keyboard goes away. A normal end has
    // none left, and a stick that does not self-centre keeps its value.
    if (!hasContacts) return;
    _rawHeld = Offset.zero;
    _vector = Offset.zero;
    _applyVector();
  }

  @override
  void onDetach() => _output.pause();

  @override
  void onAttach() => _output.resume(feedback);

  @override
  void releaseAll() {
    super.releaseAll();
    _output.stop();
    _ticker.stop();
    _primaryPointer = null;
    _rawHeld = Offset.zero;
    _vector = Offset.zero;
    _isAtRim = false;
    for (final binding in _moved) {
      _send(binding, Offset.zero);
    }
    _moved.clear();
  }

  @override
  void onDispose() {
    _output.stop();
    _ticker.stop();
    for (final binding in _moved) {
      _send(binding, Offset.zero);
    }
    _moved.clear();
  }

  /// Moves the held value up for a screen reader.
  @override
  void increase() => _step(const Offset(0, -0.1));

  /// Moves the held value down for a screen reader.
  @override
  void decrease() => _step(const Offset(0, 0.1));

  void _step(Offset delta) {
    if (_sensor.isSelfCentering) return;
    final raw = _rawHeld + delta;
    final length = raw.distance;
    _rawHeld = length > 1 ? raw / length : raw;
    final shaped = _sensor.response.apply(_rawHeld.dx, _rawHeld.dy);
    _setVector(Offset(shaped.x, shaped.y));
    // Nothing holds the stick, so no direction may stay down.
    if (!isSequenceActive) _output.stop();
  }

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(
    vector: _vector,
    stickOrigin: hasContacts && _sensor.origin == StickOrigin.floating
        ? _origin
        : null,
  );
}
