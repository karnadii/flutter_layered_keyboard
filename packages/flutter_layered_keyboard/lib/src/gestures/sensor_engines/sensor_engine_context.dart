import 'package:flutter/foundation.dart' show internal;
import 'package:meta/meta.dart' show experimental;

import '../../composer/keyboard_clock.dart';
import '../../devices/device_output.dart';
import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_output.dart';
import '../../models/keyboard_repeat_config.dart';
import '../../models/keyboard_sensor.dart';
import '../../models/sensor_binding.dart';
import '../../models/sensor_event.dart';
import 'sensor_engine.dart';
import 'sensor_key_press.dart';

/// What a sensor engine may use from the keyboard, and nothing more.
///
/// The engine host makes one context per sensor and hands it to the
/// engine: built-in engines take it in their constructors, and a
/// a custom sensor's `createEngine` receives it. The context is a facade
/// over the keyboard's working state, which it never exposes: an engine
/// reads the binding the layers give it now, presses keys through the
/// sensor's switch, taps actions, reports sensor events and feedback,
/// keeps the value its control stands at, and drives the output device.
///
/// Every member is safe to call at any step of a touch sequence.
/// [currentBinding] is read fresh each time, as the layer stack may have
/// changed under a held finger.
///
/// The keyboard makes the contexts. A test may extend this class to drive an
/// engine without a keyboard; a member added later comes with a default, so
/// that keeps compiling.
@experimental
abstract base class SensorEngineContext {
  /// A constant base for the contexts the keyboard makes, and for test fakes.
  const SensorEngineContext();

  /// What the sensor does on the active layers now, or null when no
  /// active layer says.
  ///
  /// Read it at each step of a touch, never once at the start: a layer
  /// switch under a held finger changes it, and the engine decides from
  /// `SensorEngine.canSwitch` whether the touch follows.
  SensorBinding? get currentBinding;

  /// The sensor this context belongs to.
  KeyboardSensor get sensor;

  /// The id the keymap names this sensor by.
  String get sensorId;

  /// Presses the key [keyId] on the active layers, as a sensor's switch
  /// pressing its [KeyboardSensor.pressKeyId] does.
  ///
  /// The press goes through the sensor's switch and the controller like
  /// a key press, so hold-taps, layer keys and device keys all work.
  /// Calling it again presses the new key and releases the old one.
  /// Pair it with [releaseKey].
  void pressKey(String keyId);

  /// Releases the key [pressKey] pressed.
  ///
  /// Does nothing when that key is not down.
  void releaseKey(String keyId);

  /// Runs [action] once, as a short tap of a key carrying it does.
  void tapAction(KeyboardAction action);

  /// Reports [event] to the controller's sensor event listeners.
  void emit(SensorEvent event);

  /// Responds to the touch with [event], as the keyboard's feedback
  /// does for its own keys and sensors.
  void feedback(KeyboardFeedbackEvent event);

  /// The value this sensor stands at for what it does now, or null
  /// before anything stored one.
  double? get storedValue;

  /// Keeps [value] as the value this sensor stands at for what it does
  /// now.
  void storeValue(double value);

  /// The device output this keyboard drives, or null when it has none.
  DeviceOutput? get deviceOutput;

  /// Where text-capable actions go.
  KeyboardOutput get output;

  /// The clock the keyboard was given.
  KeyboardClock get clock;

  /// Announces [message] to screen readers.
  void announce(String message);
}

/// The working state behind [context].
///
/// Only a context the keyboard handed out has it. A context made
/// elsewhere, such as a test double, can't drive the parts of the kit
/// that press whole bindings (`SensorEngine.press`, `DirectionOutput`),
/// so this throws a [StateError] that says so instead of a cast error.
@internal
SensorEngineInternals sensorEngineInternalsOf(SensorEngineContext context) =>
    switch (context) {
      final SensorEngineInternals internals => internals,
      _ => throw StateError(
        'This needs the SensorEngineContext the keyboard passes to the '
        "sensor's engine, not ${context.runtimeType}.",
      ),
    };

/// The working state behind a [SensorEngineContext], for the keyboard's
/// own engines.
///
/// A context the host hands out also implements this, so the built-in
/// engines and their helpers can press and tap whole key bindings, read
/// the layers as the engine's held binding does, dim the keyboard and
/// read the keyboard's timings. It is internal: a sensor written outside
/// the package works through [SensorEngineContext] alone.
@internal
abstract base class SensorEngineInternals extends SensorEngineContext {
  /// The switch under this sensor, shared with the engine's press.
  SensorKeyPress get keyPress;

  /// Registers [engine] so [currentBinding] and [storedValue] follow
  /// the binding the engine itself holds.
  void attachEngine(SensorEngine engine);

  /// Sets the feedback events of the touch now running, which
  /// [feedback] and [pressKey] answer through.
  void setActiveFeedback(KeyboardFeedback feedback);

  /// What [sensorId] does on the active layers, and the layer that
  /// says so.
  LayerSensorBinding layerBindingOf(String sensorId);

  /// The key [keyId] on the active layers, or null when none binds it.
  KeyBinding? keyBindingOf(String keyId);

  /// The key that pressing [sensor] presses on the active layers.
  KeyBinding? keyOfSensor(KeyboardSensor sensor);

  /// The value this sensor stands at for [binding], or null.
  double? storedValueOf(SensorBinding? binding);

  /// Keeps [value] as what this sensor stands at for [binding].
  void storeValueOf(SensorBinding? binding, double value);

  /// Tells unfinished behaviours that [other] went down, before it
  /// resolves, as a key press does.
  void notifyBehaviorsOfKeyPress(KeyBinding other, {String? slotId});

  /// Cancels the behaviour press of [key], if it has one.
  void cancelBehaviorPress(KeyBinding key);

  /// Presses [key] like a key of the keyboard going down.
  void pressBinding(
    KeyBinding key, {
    String? behaviorSlotId,
    bool behaviorsNotified = false,
  });

  /// Releases [key], which [pressBinding] pressed.
  void releaseBinding(KeyBinding key, {String? slotId});

  /// Taps [key] like a key of the keyboard tapped.
  void tapBinding(KeyBinding key);

  /// Taps [key] and sends its device half to the output, as the
  /// keyboard's taps for output do.
  void tapBindingForOutput(KeyBinding key);

  /// Repeats [key], as a held key repeating does.
  void repeatBinding(KeyBinding key);

  /// Taps [action] on the output device.
  void tapDeviceAction(KeyboardAction action);

  /// Completes a device press of [key] that [tapBinding] began, so its
  /// release sends back exactly what its press sent.
  void completeDevicePress(KeyBinding key);

  /// Starts [hold], the hold part of a hold-tap [key] held past its
  /// tapping term.
  void activateHold(KeyBinding key, KeyboardAction hold, {String? slotId});

  /// Ends a hold that [activateHold] started for [key].
  void releaseHold(KeyBinding key, KeyboardAction hold, {String? slotId});

  /// Records a key going down and returns how long before it the
  /// previous key went down, or null for the first.
  Duration? markKeyPressIdle();

  /// Whether [key] drives the output device.
  bool isDeviceKey(KeyBinding key);

  /// Whether [action] types on the host.
  bool typesOnTarget(KeyboardAction action);

  /// Whether [action] is a device action on its own, not text that
  /// also types.
  bool isExplicitDeviceAction(KeyboardAction action);

  /// Counts one more popup dimming the keyboard.
  void incrementDimmedPopupCount();

  /// Uncounts a popup that dimmed the keyboard.
  void decrementDimmedPopupCount();

  /// How long a synthetic device tap holds its keys.
  Duration get minimumTapDuration;

  /// How long a hold-tap key must be held to count as a hold.
  Duration get tappingTerm;

  /// Timing for keys that repeat while held.
  KeyboardRepeatConfig get repeatConfig;
}
