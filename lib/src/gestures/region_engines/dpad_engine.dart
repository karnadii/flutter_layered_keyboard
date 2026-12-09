import 'dart:math' as math;

import '../../devices/engines/hat_switch_composer.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import '../region_direction.dart';
import 'arrow_output.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// Sectors with an optional centre button, driving the hat or the arrows.
final class DPadEngine extends RegionEngine {
  /// Creates a D-pad engine for [region].
  DPadEngine({
    required super.regionId,
    required super.controller,
    required DPadRegion super.region,
  });

  Set<RegionDirection> _directions = const {};
  bool _isCenterPressed = false;
  ArrowOutput? _arrows;
  Set<DPadDirection> _hatHeld = const {};
  int? _primaryPointer;

  DPadRegion get _region => switch (region) {
    DPadRegion region => region,
    _ => const DPadRegion(),
  };

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _directions = const {};
    _isCenterPressed = false;
    final output = _region.output;
    if (output is ArrowsDPadOutput) {
      _arrows = ArrowOutput(controller: controller, repeat: output.repeat);
    }
    _update(contact);
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    _update(contact);
  }

  void _update(RegionContact contact) {
    final region = _region;
    final bounds = contact.regionRect;
    final radius = math.min(bounds.width, bounds.height) / 2;
    final offset = contact.globalPosition - bounds.center;
    final inCenter =
        region.centerAction != null &&
        radius > 0 &&
        offset.distance <= region.centerRadius * radius;
    final directions = inCenter
        ? const <RegionDirection>{}
        : DPadSectors(
            directions: region.directions,
            diagonalAngle: region.diagonalAngle,
          ).resolve(offset.dx, offset.dy).map(_regionDirection).toSet();

    if (inCenter == _isCenterPressed &&
        directions.length == _directions.length &&
        directions.containsAll(_directions)) {
      return;
    }
    final enteredCenter = inCenter && !_isCenterPressed;
    _isCenterPressed = inCenter;
    _directions = directions;
    _applyOutput();
    final center = _centerKey;
    if (enteredCenter && center != null) {
      environment.feedback.perform(KeyboardFeedbackType.press, key: center);
    }
  }

  KeyBinding? get _centerKey {
    final action = _region.centerAction;
    if (action == null) return null;
    return KeyBinding(action: action, label: action.defaultLabel);
  }

  void _applyOutput() {
    switch (_region.output) {
      case HatDPadOutput():
        final source = controller.deviceSource;
        final wanted = _directions.map(_dPadDirection).toSet();
        final added = wanted.difference(_hatHeld);
        if (source != null) {
          for (final direction in _hatHeld.difference(wanted)) {
            source.releaseDPad(direction);
          }
          for (final direction in added) {
            source.pressDPad(direction);
          }
        }
        _hatHeld = wanted;
        // A diagonal adds two directions with one push, which answers once.
        if (added.isNotEmpty) {
          environment.feedback.perform(
            KeyboardFeedbackType.press,
            key: _regionDirection(added.first).binding,
          );
        }
      case ArrowsDPadOutput():
        _arrows?.update(_directions, environment.feedback);
    }
  }

  static RegionDirection _regionDirection(DPadDirection direction) =>
      switch (direction) {
        DPadDirection.up => RegionDirection.up,
        DPadDirection.down => RegionDirection.down,
        DPadDirection.left => RegionDirection.left,
        DPadDirection.right => RegionDirection.right,
      };

  static DPadDirection _dPadDirection(RegionDirection direction) =>
      switch (direction) {
        RegionDirection.up => DPadDirection.up,
        RegionDirection.down => DPadDirection.down,
        RegionDirection.left => DPadDirection.left,
        RegionDirection.right => DPadDirection.right,
      };

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    final center = _centerKey;
    if (_isCenterPressed && center != null) {
      controller.tapKeyForOutput(center);
      environment.feedback.perform(KeyboardFeedbackType.release, key: center);
    }
    _directions = const {};
    _isCenterPressed = false;
    _applyOutput();
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _directions = const {};
    _isCenterPressed = false;
    _applyOutput();
  }

  @override
  void onSequenceEnd() {
    _arrows?.stop();
    _arrows = null;
    _primaryPointer = null;
    // Contacts are still held when the host ends the sequence itself, on a
    // layer hand-over or when the keyboard goes away.
    if (!hasContacts) return;
    _directions = const {};
    _isCenterPressed = false;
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
    _directions = const {};
    _applyOutput();
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    direction: _directions.length == 1 ? _directions.single : null,
    directions: _directions,
    isCenterPressed: _isCenterPressed,
  );
}
