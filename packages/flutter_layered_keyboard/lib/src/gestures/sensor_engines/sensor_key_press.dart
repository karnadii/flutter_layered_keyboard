import 'dart:async';

import '../../controller/keyboard_runtime.dart';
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
  /// Creates a switch that presses keys through [runtime].
  SensorKeyPress(this.controller, this.runtime);

  /// The controller the key goes through, for its public state.
  final LayeredKeyboardController controller;

  /// The runtime the presses go through.
  final KeyboardRuntime runtime;

  KeyBinding? _key;
  Timer? _holdTimer;
  bool _isHoldActive = false;

  /// Called when this switch goes down, so the host can interrupt other
  /// switches' undecided hold-taps first.
  void Function()? onDown;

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
    runtime.pressBinding(key);
    onDown?.call();
    if (key.action case HoldTapAction(
      :final tappingTerm,
      :final requirePriorIdle,
    )) {
      final idle = runtime.markKeyPressIdle();
      final tooSoon =
          requirePriorIdle != null && idle != null && idle < requirePriorIdle;
      if (isHeldAlready) {
        _startHold();
      } else if (!tooSoon) {
        _holdTimer = Timer(tappingTerm ?? controller.tappingTerm, _startHold);
      }
    }
  }

  /// Activates the hold side because another key or sensor pressed first.
  ///
  /// Only [HoldTapFlavor.holdPreferred] keys decide this way. Returns
  /// whether the hold activated.
  bool tryActivateHoldTapOnInterrupt() {
    final key = _key;
    if (key == null || _isHoldActive) return false;
    if (key.action case HoldTapAction(flavor: HoldTapFlavor.holdPreferred)) {
      _startHold();
      return true;
    }
    return false;
  }

  void _startHold() {
    _holdTimer = null;
    final key = _key;
    if (key == null) return;
    if (key.action case HoldTapAction(:final hold)) {
      _isHoldActive = true;
      runtime.activateHold(key, hold);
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
    runtime.tapBindingForOutput(key);
  }

  /// Does what the press has not done: a device key already went down.
  void _tapText(KeyBinding key) {
    final action = key.action;
    if (action is HoldTapAction) {
      runtime.tapBindingForOutput(key);
      return;
    }
    final isDevice = runtime.isDeviceKey(key);
    // Text waits for the lift, so its tap has not happened yet.
    final isText = runtime.typesOnHost(action);
    final typesToo =
        controller.output == KeyboardOutput.both &&
        !runtime.isExplicitDeviceAction(action);
    if (!isDevice || typesToo || isText) {
      runtime.tapBinding(key);
    } else {
      runtime.completeDevicePress(key);
    }
  }

  void _release(KeyBinding key) {
    _key = null;
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_isHoldActive) {
      _isHoldActive = false;
      if (key.action case HoldTapAction(:final hold)) {
        runtime.releaseHold(key, hold);
      }
    }
    runtime.releaseBinding(key);
  }
}
