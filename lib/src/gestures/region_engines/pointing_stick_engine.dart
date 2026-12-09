import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/scheduler.dart';

import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_region.dart';
import '../region_direction.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// A small stick that types repeating arrows while held.
final class PointingStickEngine extends RegionEngine {
  /// Creates a pointing stick engine for [region].
  PointingStickEngine({
    required super.regionId,
    required super.controller,
    required PointingStickRegion super.region,
  });

  Offset? _downPosition;
  Offset? _pointerPosition;
  RegionDirection? _direction;
  Timer? _timer;
  int _repeatCount = 0;
  bool _isDimmed = false;
  int? _primaryPointer;

  PointingStickRegion get _region => switch (region) {
    PointingStickRegion region => region,
    _ => const PointingStickRegion(),
  };

  @override
  void onSequenceStart(RegionContact contact) {
    _primaryPointer = contact.pointer;
    _downPosition = contact.globalPosition;
    _pointerPosition = contact.globalPosition;
    if (!_isDimmed) {
      _isDimmed = true;
      controller.incrementDimmedPopupCount();
    }
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final down = _downPosition;
    if (down == null) return;
    _pointerPosition = contact.globalPosition;
    final offset = contact.globalPosition - down;
    final distance = offset.distance;
    final scale = environment.scaleFactor;
    final direction = distance <= _region.deadZone * scale
        ? null
        : RegionDirection.sectorOf(offset);

    if (direction == _direction) return;
    _direction = direction;
    _stopRepeat();
    _repeatCount = 0;
    if (direction == null) return;
    controller.tapKeyForOutput(direction.binding);
    _performFeedback(KeyboardFeedbackType.press, direction.binding);
    _scheduleRepeat(distance);
  }

  void _scheduleRepeat(double distance) {
    _timer = Timer(
      _intervalFor(_region, distance, environment.scaleFactor),
      _tick,
    );
  }

  void _tick() {
    final direction = _direction;
    if (direction == null || !isSequenceActive) return;
    controller.repeatKey(direction.binding);
    _repeatCount++;
    if (_repeatCount % 3 == 0) {
      _performFeedback(KeyboardFeedbackType.repeat, direction.binding);
    }
    final position = _pointerPosition;
    final down = _downPosition;
    final distance = position == null || down == null
        ? 0.0
        : (position - down).distance;
    _scheduleRepeat(distance);
  }

  static Duration _intervalFor(
    PointingStickRegion region,
    double distance,
    double scale,
  ) {
    Duration positive(Duration interval) =>
        interval > Duration.zero ? interval : const Duration(microseconds: 1);
    final slow = region.slowDistance * scale;
    final fast = region.fastDistance * scale;
    if (distance <= slow) return positive(region.slowInterval);
    if (distance >= fast) return positive(region.fastInterval);
    // An invalid option pair in a release build would divide by zero.
    if (fast <= slow) return positive(region.fastInterval);
    final t = (distance - slow) / (fast - slow);
    final micros =
        region.slowInterval.inMicroseconds +
        (region.fastInterval.inMicroseconds -
                region.slowInterval.inMicroseconds) *
            t;
    return Duration(microseconds: math.max(1, micros.round()));
  }

  void _stopRepeat() {
    _timer?.cancel();
    _timer = null;
  }

  void _performFeedback(KeyboardFeedbackType type, KeyBinding key) {
    environment.feedback.perform(type, key: key);
  }

  void _releaseDim() {
    if (!_isDimmed) return;
    _isDimmed = false;
    // A region can be removed while the tree is locked, so the count is
    // released after the frame, as an alternates popup does.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => controller.decrementDimmedPopupCount(),
    );
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _stopRepeat();
    _direction = null;
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _stopRepeat();
    _direction = null;
  }

  @override
  void onSequenceEnd() {
    _stopRepeat();
    _releaseDim();
    _direction = null;
    _primaryPointer = null;
  }

  @override
  void onDetach() {
    _stopRepeat();
    _releaseDim();
    _direction = null;
  }

  @override
  void onAttach() {
    if (_isDimmed || !isSequenceActive) return;
    _isDimmed = true;
    controller.incrementDimmedPopupCount();
  }

  @override
  void onDispose() {
    _stopRepeat();
    _releaseDim();
    _direction = null;
  }

  @override
  RegionPressVisuals get visuals =>
      RegionPressVisuals(direction: _direction, downPosition: _downPosition);
}
