import 'dart:async';

import '../../controller/layered_keyboard_controller.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_output.dart';

/// The switch under a sensor: presses and releases a key of the keymap.
///
/// It goes through the controller like a key on the keyboard, so a hold-tap, a
/// layer key and a device key all work. The key that went down is the one that
/// comes up, also when the layer changed in between.
class SensorKeyPress {
  /// Creates a switch that presses keys of [controller].
  SensorKeyPress(this.controller);

  /// The controller the key goes through.
  final LayeredKeyboardController controller;

  KeyBinding? _key;
  Timer? _holdTimer;
  bool _isHoldActive = false;

  /// Whether a key is down.
  bool get isDown => _key != null;

  /// Presses [key].
  ///
  /// [isHeldAlready] starts the hold of a hold-tap at once, for a finger that
  /// waited before the key went down.
  void down(
    KeyBinding key,
    KeyboardFeedback feedback, {
    bool isHeldAlready = false,
  }) {
    cancel();
    _key = key;
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: key),
    );
    controller.pressKey(key);
    if (key.action case HoldTapAction(:final tappingTerm)) {
      if (isHeldAlready) {
        _startHold();
      } else {
        _holdTimer = Timer(tappingTerm ?? controller.tappingTerm, _startHold);
      }
    }
  }

  void _startHold() {
    _holdTimer = null;
    final key = _key;
    if (key == null) return;
    if (key.action case HoldTapAction(:final hold)) {
      _isHoldActive = true;
      controller.activateHold(key, hold);
    }
  }

  /// Releases the key, tapping it when [isTap] and it did not act yet.
  void up(KeyboardFeedback feedback, {bool isTap = true}) {
    final key = _key;
    if (key == null) return;
    if (isTap && !_isHoldActive) _tapText(key);
    _release(key);
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.release, key: key),
    );
  }

  /// Releases the key without a tap.
  void cancel() {
    final key = _key;
    if (key != null) _release(key);
  }

  /// Presses and releases [key] as a short touch does.
  void tap(KeyBinding key, KeyboardFeedback feedback) {
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: key),
    );
    controller.tapKeyForOutput(key);
  }

  /// Does what the press has not done: a device key already went down.
  void _tapText(KeyBinding key) {
    final action = key.action;
    if (action is HoldTapAction) {
      controller.tapKeyForOutput(key);
      return;
    }
    final isDevice = controller.isDeviceKey(key);
    // Text waits for the lift, so its tap has not happened yet.
    final isText = controller.typesOnHost(action);
    final typesToo =
        controller.output == KeyboardOutput.both &&
        !controller.isExplicitDeviceAction(action);
    if (!isDevice || typesToo || isText) {
      controller.tapKey(key);
    } else {
      controller.completeDevicePress(key);
    }
  }

  void _release(KeyBinding key) {
    _key = null;
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_isHoldActive) {
      _isHoldActive = false;
      if (key.action case HoldTapAction(:final hold)) {
        controller.releaseHold(key, hold);
      }
    }
    controller.releaseKey(key);
  }
}
