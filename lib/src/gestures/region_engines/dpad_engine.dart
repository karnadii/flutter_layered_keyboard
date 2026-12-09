import 'dart:math' as math;

import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import '../key_repeat_scheduler.dart';
import '../region_direction.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// Four sectors and an optional centre button, typing repeated arrows.
final class DPadEngine extends RegionEngine {
  /// Creates a D-pad engine for [region].
  DPadEngine({
    required super.regionId,
    required super.controller,
    required DPadRegion super.region,
  });

  RegionDirection? _direction;
  bool _isCenterPressed = false;
  KeyRepeatScheduler? _scheduler;
  int? _primaryPointer;

  DPadRegion get _region => switch (region) {
    DPadRegion region => region,
    _ => const DPadRegion(),
  };

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _direction = null;
    _isCenterPressed = false;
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
    final direction = inCenter ? null : RegionDirection.sectorOf(offset);

    if (direction == _direction && inCenter == _isCenterPressed) return;
    _direction = direction;
    _isCenterPressed = inCenter;
    _stopRepeat();

    if (direction == null) return;
    controller.tapKey(direction.binding);
    _performFeedback(KeyboardFeedbackType.press, direction.binding);
    _startRepeat(direction);
  }

  void _startRepeat(RegionDirection direction) {
    late final KeyRepeatScheduler scheduler;
    scheduler = KeyRepeatScheduler(controller.repeatConfig, () {
      if (!isSequenceActive || _direction != direction) return;
      controller.repeatKey(direction.binding);
      if (scheduler.tickCount % 3 == 0) {
        _performFeedback(KeyboardFeedbackType.repeat, direction.binding);
      }
    });
    _scheduler = scheduler;
    scheduler.start();
  }

  void _stopRepeat() {
    _scheduler?.stop();
    _scheduler = null;
  }

  void _performFeedback(KeyboardFeedbackType type, KeyBinding key) {
    environment.feedback.perform(type, key: key);
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _stopRepeat();
    final action = _region.centerAction;
    if (_isCenterPressed && action != null) {
      final key = KeyBinding(action: action, label: action.defaultLabel);
      controller.tapKey(key);
      _performFeedback(KeyboardFeedbackType.press, key);
    }
    _direction = null;
    _isCenterPressed = false;
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _stopRepeat();
    _direction = null;
    _isCenterPressed = false;
  }

  @override
  void onSequenceEnd() {
    _stopRepeat();
    _direction = null;
    _isCenterPressed = false;
    _primaryPointer = null;
  }

  @override
  void onDetach() {
    _stopRepeat();
  }

  @override
  void onAttach() {
    final direction = _direction;
    if (direction == null || _scheduler != null) return;
    _startRepeat(direction);
  }

  @override
  void onDispose() {
    _stopRepeat();
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    direction: _isCenterPressed ? null : _direction,
    isCenterPressed: _isCenterPressed,
  );
}
