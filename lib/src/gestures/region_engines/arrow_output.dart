import 'package:flutter/foundation.dart';

import '../../controller/layered_keyboard_controller.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/keyboard_output.dart';
import '../../models/keyboard_region.dart';
import '../key_repeat_scheduler.dart';
import '../region_direction.dart';

/// Holds or types the arrow keys of a set of directions.
///
/// It is the shared behaviour of a stick's and a D-pad's `.arrows` output:
///
/// - With [ArrowRepeat.hold] in emulated-device output it holds the arrow keys
///   on the emulated keyboard and lets the host repeat them.
/// - In text output, or with [ArrowRepeat.pulsed], it taps each new direction
///   and repeats it with the keyboard's key repeat timing, as the D-pad does.
class ArrowOutput {
  /// Creates an arrow output that repeats with [repeat].
  ArrowOutput({required this.controller, required this.repeat});

  /// The controller the arrows go through.
  final LayeredKeyboardController controller;

  /// How the arrows repeat while held.
  final ArrowRepeat repeat;

  Set<RegionDirection> _current = const {};
  KeyRepeatScheduler? _scheduler;
  bool _isHoldingDevice = false;

  /// The directions held now.
  Set<RegionDirection> get directions => _current;

  bool get _wantsDeviceHold =>
      repeat == ArrowRepeat.hold &&
      controller.output != KeyboardOutput.textInput;

  /// Replaces the held directions, tapping or holding what changed.
  void update(Set<RegionDirection> directions, KeyboardFeedback feedback) {
    final hold = _wantsDeviceHold;
    if (hold != _isHoldingDevice) {
      _releaseAll();
      _isHoldingDevice = hold;
    }
    if (setEquals(directions, _current)) return;
    if (hold) {
      for (final direction in _current.difference(directions)) {
        controller.releaseKey(direction.binding);
      }
      for (final direction in directions.difference(_current)) {
        controller.pressKey(direction.binding);
      }
      _current = Set.of(directions);
      return;
    }
    final added = directions.difference(_current);
    _current = Set.of(directions);
    _stopRepeat();
    for (final direction in added) {
      controller.tapKey(direction.binding);
      feedback.perform(KeyboardFeedbackType.press, key: direction.binding);
    }
    if (_current.isNotEmpty) _startRepeat(feedback);
  }

  /// Stops repeating while the region's surface is away, keeping the hold.
  void pause() {
    _stopRepeat();
  }

  /// Starts repeating again when the surface comes back.
  void resume(KeyboardFeedback feedback) {
    if (_isHoldingDevice || _current.isEmpty || _scheduler != null) return;
    _startRepeat(feedback);
  }

  /// Releases what is held and forgets the directions.
  void stop() {
    _releaseAll();
    _isHoldingDevice = false;
  }

  void _releaseAll() {
    if (_isHoldingDevice) {
      for (final direction in _current) {
        controller.releaseKey(direction.binding);
      }
    }
    _current = const {};
    _stopRepeat();
  }

  void _startRepeat(KeyboardFeedback feedback) {
    late final KeyRepeatScheduler scheduler;
    scheduler = KeyRepeatScheduler(controller.repeatConfig, () {
      for (final direction in _current) {
        controller.repeatKey(direction.binding);
      }
      if (scheduler.tickCount % 3 == 0) {
        for (final direction in _current) {
          feedback.perform(KeyboardFeedbackType.repeat, key: direction.binding);
        }
      }
    });
    _scheduler = scheduler;
    scheduler.start();
  }

  void _stopRepeat() {
    _scheduler?.stop();
    _scheduler = null;
  }
}
