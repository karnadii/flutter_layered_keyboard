import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../../devices/emulated_gamepad.dart';
import '../../devices/engines/hat_switch_composer.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_region.dart';
import '../region_direction.dart';
import 'arrow_output.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// A shaped stick vector that drives a gamepad stick, axis, hat or arrows.
final class JoystickEngine extends RegionEngine {
  /// Creates a joystick engine for [region].
  JoystickEngine({
    required super.regionId,
    required super.controller,
    required JoystickRegion super.region,
  });

  Offset _vector = Offset.zero;

  /// The unshaped vector held after the last update, for a stick that does not
  /// self-centre.
  Offset _rawHeld = Offset.zero;
  Offset _rawAtDown = Offset.zero;
  Offset _origin = Offset.zero;
  int? _primaryPointer;
  Set<DPadDirection> _hatHeld = const {};
  ArrowOutput? _arrows;

  /// Whether the stick leans on its rim, which answers once per push.
  bool _isAtRim = false;

  /// How far the stick must come back before the rim answers again.
  static const double _rimReturn = 0.9;

  JoystickRegion get _region => switch (region) {
    JoystickRegion region => region,
    _ => const JoystickRegion(),
  };

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _rawAtDown = _rawHeld;
    final rect = contact.regionRect;
    _origin = _region.origin == StickOrigin.floating
        ? contact.localPosition
        : rect.center - rect.topLeft;
    final output = _region.output;
    if (output is ArrowsStickOutput) {
      _arrows = ArrowOutput(controller: controller, repeat: output.repeat);
    }
    _update(contact);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    // The first finger steers; another finger on the region does not move it.
    if (contact.pointer != _primaryPointer) return;
    _update(contact);
  }

  void _update(RegionContact contact) {
    final rect = contact.regionRect;
    final radius = math.min(rect.width, rect.height) / 2;
    if (radius <= 0) {
      _setVector(Offset.zero);
      return;
    }
    final raw = _region.origin == StickOrigin.floating
        ? _rawAtDown + (contact.localPosition - _origin) / radius
        : (contact.localPosition - (rect.center - rect.topLeft)) / radius;
    _rawHeld = raw;
    final shaped = _region.response.apply(raw.dx, raw.dy);
    _setVector(Offset(shaped.x, shaped.y));
  }

  void _setVector(Offset vector) {
    if (vector == _vector) return;
    _vector = vector;
    _applyOutput();
    _updateRim();
  }

  void _updateRim() {
    final tilt = _vector.distance;
    if (tilt < _rimReturn) _isAtRim = false;
    if (_isAtRim || tilt < 0.999) return;
    _isAtRim = true;
    switch (_region.output) {
      case LeftStickOutput() || RightStickOutput() || AxesStickOutput():
        environment.feedback.perform(KeyboardFeedbackType.limit);
      // These answer each direction instead.
      case HatStickOutput() || ArrowsStickOutput():
        break;
    }
  }

  void _applyOutput({bool releaseTransient = false}) {
    final output = _region.output;
    final source = controller.deviceSource;
    switch (output) {
      case LeftStickOutput():
        source?.setLeftStick(_vector.dx, _vector.dy);
      case RightStickOutput():
        source?.setRightStick(_vector.dx, _vector.dy);
      case AxesStickOutput(:final x, :final y):
        if (x != null) source?.setAuxiliaryAxis(x, _axisValue(x, _vector.dx));
        if (y != null) source?.setAuxiliaryAxis(y, _axisValue(y, _vector.dy));
      case HatStickOutput(:final directions):
        _updateHat(
          releaseTransient ? const {} : _cardinals(directions, _vector),
        );
      case ArrowsStickOutput(:final directions):
        _arrows?.update(
          releaseTransient ? const {} : _arrowDirections(directions, _vector),
          environment.feedback,
        );
    }
  }

  /// Maps a stick value onto an auxiliary axis around its resting value.
  ///
  /// The negative half of a unipolar axis reaches its minimum, and the resting
  /// value is what a centred stick gives.
  double _axisValue(AuxiliaryAxis axis, double value) {
    final config = controller.devices?.gamepad?.config.auxiliaryAxes[axis];
    if (config == null) return value;
    final rest = config.restingValue;
    final mapped = value >= 0
        ? rest + value * (config.max - rest)
        : rest + value * (rest - config.min);
    return config.clamp(mapped);
  }

  Set<DPadDirection> _cardinals(int directions, Offset vector) =>
      DPadSectors(directions: directions).resolve(vector.dx, vector.dy);

  Set<RegionDirection> _arrowDirections(int directions, Offset vector) =>
      _cardinals(directions, vector).map(_regionDirection).toSet();

  static RegionDirection _regionDirection(DPadDirection direction) =>
      switch (direction) {
        DPadDirection.up => RegionDirection.up,
        DPadDirection.down => RegionDirection.down,
        DPadDirection.left => RegionDirection.left,
        DPadDirection.right => RegionDirection.right,
      };

  void _updateHat(Set<DPadDirection> wanted) {
    final source = controller.deviceSource;
    final added = wanted.difference(_hatHeld);
    if (source != null) {
      for (final direction in _hatHeld.difference(wanted)) {
        source.releaseDPad(direction);
      }
      for (final direction in added) {
        source.pressDPad(direction);
      }
    }
    // A diagonal adds two directions with one push, which answers once.
    if (added.isNotEmpty) {
      environment.feedback.perform(
        KeyboardFeedbackType.press,
        key: _regionDirection(added.first).binding,
      );
    }
    _hatHeld = wanted;
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    if (_region.isSelfCentering) {
      _rawHeld = Offset.zero;
      _setVector(Offset.zero);
    } else {
      _applyOutput(releaseTransient: true);
    }
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    if (_region.isSelfCentering) {
      _rawHeld = Offset.zero;
      _setVector(Offset.zero);
    } else {
      _applyOutput(releaseTransient: true);
    }
  }

  @override
  void onSequenceEnd() {
    _arrows?.stop();
    _arrows = null;
    _primaryPointer = null;
    // Contacts are still held when the host ends the sequence itself, on a
    // layer hand-over or when the keyboard goes away. A normal end has none
    // left, and a stick that does not self-centre keeps its value.
    if (!hasContacts) return;
    _rawHeld = Offset.zero;
    _vector = Offset.zero;
    _applyOutput();
  }

  @override
  void onDetach() {
    _arrows?.pause();
  }

  @override
  void onAttach() {
    _arrows?.resume(environment.feedback);
  }

  @override
  void onDispose() {
    _arrows?.stop();
    _arrows = null;
    _updateHat(const {});
    final source = controller.deviceSource;
    final output = _region.output;
    if (source == null) return;
    switch (output) {
      case LeftStickOutput():
        source.setLeftStick(0, 0);
      case RightStickOutput():
        source.setRightStick(0, 0);
      case AxesStickOutput(:final x, :final y):
        final gamepad = controller.devices?.gamepad;
        for (final axis in [x, y]) {
          if (axis == null) continue;
          final config = gamepad?.config.auxiliaryAxes[axis];
          source.setAuxiliaryAxis(axis, config?.restingValue ?? 0);
        }
      case HatStickOutput() || ArrowsStickOutput():
        break;
    }
  }

  /// Moves the held value up for a screen reader.
  @override
  void increase() => _step(const Offset(0, -0.1));

  /// Moves the held value down for a screen reader.
  @override
  void decrease() => _step(const Offset(0, 0.1));

  void _step(Offset delta) {
    if (_region.isSelfCentering) return;
    final raw = _rawHeld + delta;
    final length = raw.distance;
    _rawHeld = length > 1 ? raw / length : raw;
    final shaped = _region.response.apply(_rawHeld.dx, _rawHeld.dy);
    _setVector(Offset(shaped.x, shaped.y));
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    vector: _vector,
    stickOrigin: hasContacts && _region.origin == StickOrigin.floating
        ? _origin
        : null,
  );
}
