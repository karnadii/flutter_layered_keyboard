import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:meta/meta.dart' show experimental;

import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_output.dart';
import 'sensor_engine_context.dart';

/// The switch under a sensor: presses and releases a key of the keymap.
///
/// It goes through the controller like a key on the keyboard, so a hold-tap, a
/// layer key and a device key all work. The key that went down is the one that
/// comes up, also when the layer changed in between.
@experimental
final class SensorKeyPress {
  /// Creates a switch that presses keys through [internals].
  ///
  /// The keyboard makes one per sensor; an engine reaches it as
  /// `SensorEngine.press`.
  @internal
  factory SensorKeyPress.internal(SensorEngineInternals internals) =>
      SensorKeyPress._(internals);

  SensorKeyPress._(this._internals);

  /// The working state the presses go through.
  final SensorEngineInternals _internals;

  KeyBinding? _key;
  String? _slotId;
  bool _behaviorPressStarted = false;
  Timer? _holdTimer;
  bool _isHoldActive = false;

  /// Called when this switch goes down, so the host can interrupt other
  /// switches' undecided hold-taps first.
  @internal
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
    String? slotId,
  }) {
    cancel();
    _key = key;
    _behaviorPressStarted = key.action is BehaviorAction;
    final effectiveSlotId = slotId ?? _internals.sensor.pressKeyId;
    _slotId = effectiveSlotId;
    _internals.notifyBehaviorsOfKeyPress(key, slotId: effectiveSlotId);
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: key),
    );
    _internals.pressBinding(
      key,
      behaviorSlotId: effectiveSlotId,
      behaviorsNotified: true,
    );
    onDown?.call();
    if (key.action case HoldTapAction(
      :final tappingTerm,
      :final requirePriorIdle,
    )) {
      final idle = _internals.markKeyPressIdle();
      final tooSoon =
          requirePriorIdle != null && idle != null && idle < requirePriorIdle;
      if (isHeldAlready) {
        _startHold();
      } else if (!tooSoon) {
        _holdTimer = Timer(tappingTerm ?? _internals.tappingTerm, _startHold);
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
      _internals.activateHold(key, hold, slotId: _slotId);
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
    if (key == null) return;
    if (key.action is BehaviorAction) {
      _internals.cancelBehaviorPress(key);
    }
    _release(key);
  }

  /// Presses and releases [key] as a short touch does.
  void tap(KeyBinding key, KeyboardFeedback feedback) {
    feedback.perform(
      KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: key),
    );
    _internals.tapBindingForOutput(key);
  }

  /// Does what the press has not done: a device key already went down.
  void _tapText(KeyBinding key) {
    final action = key.action;
    // A behaviour press already ran onPress on the way down; its release
    // delivers onRelease, so no tap runs here.
    if (action is BehaviorAction && _behaviorPressStarted) return;
    if (action is HoldTapAction) {
      _internals.tapBindingForOutput(key);
      return;
    }
    final isDevice = _internals.isDeviceKey(key);
    // Text waits for the lift, so its tap has not happened yet.
    final isText = _internals.typesOnTarget(action);
    final typesToo =
        _internals.output == KeyboardOutput.both &&
        !_internals.isExplicitDeviceAction(action);
    if (!isDevice || typesToo || isText) {
      _internals.tapBinding(key);
    } else {
      _internals.completeDevicePress(key);
    }
  }

  void _release(KeyBinding key) {
    _key = null;
    _behaviorPressStarted = false;
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_isHoldActive) {
      _isHoldActive = false;
      if (key.action case HoldTapAction(:final hold)) {
        _internals.releaseHold(key, hold, slotId: _slotId);
      }
    }
    _internals.releaseBinding(key, slotId: _slotId);
    _slotId = null;
  }
}
