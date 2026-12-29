import 'dart:ui' show PlatformDispatcher, TextDirection;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/semantics.dart' show SemanticsService;

import '../composer/keyboard_clock.dart';
import '../devices/device_output.dart';
import '../feedback/keyboard_feedback.dart';
import '../gestures/sensor_engines/sensor_engine.dart';
import '../gestures/sensor_engines/sensor_engine_context.dart';
import '../gestures/sensor_engines/sensor_key_press.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_repeat_config.dart';
import '../models/keyboard_sensor.dart';
import '../models/sensor_binding.dart';
import '../models/sensor_event.dart';
import '../widgets/keyboard_announcement.dart';
import 'keyboard_runtime.dart';

/// Makes the context of the sensor [sensorId] for [runtime]'s engines.
///
/// The sensor engine host calls it for every sensor it creates an engine
/// for, built-in or custom.
@internal
SensorEngineContext createSensorEngineContext(
  KeyboardRuntime runtime,
  String sensorId,
  KeyboardSensor sensor,
) => _SensorEngineContext(runtime, sensorId, sensor);

/// The context of one sensor over its keyboard's runtime.
///
/// It never hands the runtime out: engines reach presses, taps, values
/// and output through this facade and its internal half.
final class _SensorEngineContext extends SensorEngineInternals {
  _SensorEngineContext(this._runtime, this.sensorId, this.sensor);

  final KeyboardRuntime _runtime;

  @override
  final String sensorId;

  @override
  final KeyboardSensor sensor;

  SensorEngine? _engine;
  KeyboardFeedback _activeFeedback = KeyboardFeedback.none;
  String? _pressedKeyId;

  late final SensorKeyPress _keyPress = SensorKeyPress.internal(this);

  @override
  SensorKeyPress get keyPress => _keyPress;

  @override
  void attachEngine(SensorEngine engine) => _engine = engine;

  @override
  void setActiveFeedback(KeyboardFeedback feedback) =>
      _activeFeedback = feedback;

  @override
  SensorBinding? get currentBinding =>
      _engine?.binding ?? _runtime.sensorBinding(sensorId);

  @override
  void pressKey(String keyId) {
    // The key before goes up in any case, also when nothing takes its place.
    if (_pressedKeyId != null) {
      _pressedKeyId = null;
      _keyPress.cancel();
    }
    final key = keyBindingOf(keyId);
    if (key == null) return;
    _pressedKeyId = keyId;
    _keyPress.down(key, _activeFeedback, slotId: keyId);
  }

  @override
  void releaseKey(String keyId) {
    if (_pressedKeyId != keyId) return;
    _pressedKeyId = null;
    _keyPress.up(_activeFeedback);
  }

  @override
  void tapAction(KeyboardAction action) {
    if (action is NoopAction) return;
    _runtime.tapBindingForOutput(
      KeyBinding(action: action, label: action.defaultLabel),
    );
  }

  @override
  void emit(SensorEvent event) => _runtime.emitSensorEvent(event);

  @override
  void feedback(KeyboardFeedbackEvent event) => _activeFeedback.perform(event);

  @override
  double? get storedValue =>
      _runtime.storedSensorValue(sensorId, currentBinding);

  @override
  void storeValue(double value) =>
      _runtime.storeSensorValue(sensorId, currentBinding, value);

  @override
  DeviceOutput? get deviceOutput => _runtime.deviceOutput;

  @override
  KeyboardOutput get output => _runtime.output;

  @override
  KeyboardClock get clock => _runtime.now;

  @override
  void announce(String message) {
    final view = PlatformDispatcher.instance.implicitView;
    if (view == null) return;
    final sender = debugKeyboardAnnouncementSender;
    if (sender != null) {
      sender(view, message, TextDirection.ltr);
    } else {
      SemanticsService.sendAnnouncement(view, message, TextDirection.ltr);
    }
  }

  @override
  LayerSensorBinding layerBindingOf(String sensorId) =>
      _runtime.layerSensorBinding(sensorId);

  @override
  KeyBinding? keyBindingOf(String keyId) => _runtime.keyBindingById(keyId);

  @override
  KeyBinding? keyOfSensor(KeyboardSensor sensor) =>
      _runtime.keyOfSensor(sensor);

  @override
  double? storedValueOf(SensorBinding? binding) =>
      _runtime.storedSensorValue(sensorId, binding);

  @override
  void storeValueOf(SensorBinding? binding, double value) =>
      _runtime.storeSensorValue(sensorId, binding, value);

  @override
  void notifyBehaviorsOfKeyPress(KeyBinding other, {String? slotId}) {
    _runtime.interruptBehaviors(other: other, slotId: slotId);
  }

  @override
  void cancelBehaviorPress(KeyBinding key) => _runtime.cancelBehaviorPress(key);

  @override
  void pressBinding(
    KeyBinding key, {
    String? behaviorSlotId,
    bool behaviorsNotified = false,
  }) => _runtime.pressBinding(
    key,
    behaviorSlotId: behaviorSlotId,
    behaviorsNotified: behaviorsNotified,
  );

  @override
  void releaseBinding(KeyBinding key, {String? slotId}) =>
      _runtime.releaseBinding(key, slotId: slotId);

  @override
  void tapBinding(KeyBinding key) => _runtime.tapBinding(key);

  @override
  void tapBindingForOutput(KeyBinding key) => _runtime.tapBindingForOutput(key);

  @override
  void repeatBinding(KeyBinding key) => _runtime.repeatBinding(key);

  @override
  void tapDeviceAction(KeyboardAction action) =>
      _runtime.tapDeviceAction(action);

  @override
  void completeDevicePress(KeyBinding key) => _runtime.completeDevicePress(key);

  @override
  void activateHold(KeyBinding key, KeyboardAction hold, {String? slotId}) =>
      _runtime.activateHold(key, hold, slotId: slotId);

  @override
  void releaseHold(KeyBinding key, KeyboardAction hold, {String? slotId}) =>
      _runtime.releaseHold(key, hold, slotId: slotId);

  @override
  Duration? markKeyPressIdle() => _runtime.markKeyPressIdle();

  @override
  bool isDeviceKey(KeyBinding key) => _runtime.isDeviceKey(key);

  @override
  bool typesOnTarget(KeyboardAction action) => _runtime.typesOnTarget(action);

  @override
  bool isExplicitDeviceAction(KeyboardAction action) =>
      _runtime.isExplicitDeviceAction(action);

  @override
  void incrementDimmedPopupCount() => _runtime.incrementDimmedPopupCount();

  @override
  void decrementDimmedPopupCount() => _runtime.decrementDimmedPopupCount();

  @override
  Duration get minimumTapDuration => _runtime.minimumTapDuration;

  @override
  Duration get tappingTerm => _runtime.tappingTerm;

  @override
  KeyboardRepeatConfig get repeatConfig => _runtime.repeatConfig;
}
