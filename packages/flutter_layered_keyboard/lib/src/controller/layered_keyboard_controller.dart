import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show TextCapitalization;

import '../composer/input_composer.dart';
import '../devices/device_output.dart';
import '../input/text_target.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_language.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_repeat_config.dart';
import '../models/layered_keyboard_event.dart';
import '../models/sensor_binding.dart';
import '../models/sensor_event.dart';
import 'keyboard_panel_controller.dart';
import 'keyboard_runtime.dart';

/// The state of a `LayeredKeyboard`: its layers, Shift, modifiers and key
/// events.
///
/// The controller holds no text. It reports every key interaction as a
/// [LayeredKeyboardEvent] to `onKeyEvent` and to listeners added with
/// [addKeyEventListener]; your code decides what they do. [attachTarget]
/// does that for a text field, through an [InputComposer].
///
/// Layers work like those of ZMK keyboard firmware. A base layer is always
/// active, and toggled, sticky, held and conditional layers stack on top of it.
final class LayeredKeyboardController extends ChangeNotifier {
  /// Creates a controller for [keymap].
  ///
  /// [clock] replaces [DateTime.now] for the double-tap timing, for tests. A
  /// touch goes by its own time stamp, so two quick taps count as a double tap
  /// also when the app handled them late.
  ///
  /// Pass [deviceOutput] to let the keys drive an output device, and
  /// [output] to choose where text-capable actions go. Without an output,
  /// [output] must stay [KeyboardOutput.textInput]. [minimumTapDuration] is
  /// how long a synthetic device tap, such as a chord in a macro, holds its
  /// keys. [onActivation] hears only taps and repeats, after [onKeyEvent]
  /// listeners.
  LayeredKeyboardController({
    required Keymap keymap,
    ValueChanged<LayeredKeyboardEvent>? onKeyEvent,
    ValueChanged<LayeredKeyboardEvent>? onActivation,
    DeviceOutput? deviceOutput,
    KeyboardOutput? output,
    Duration minimumTapDuration = const Duration(milliseconds: 10),
    bool shouldLatchModifiers = false,
    bool shouldReturnToDefaultLayerOnSpace = false,
    Duration shiftLongPressDuration = const Duration(milliseconds: 600),
    Duration shiftDoubleTapTimeout = const Duration(milliseconds: 300),
    Duration tappingTerm = const Duration(milliseconds: 200),
    KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
    KeyboardClock? clock,
  }) {
    _panels = KeyboardPanelController.internal(
      onChanged: () => _runtime.notifyPanelsChanged(),
    );
    _runtime = KeyboardRuntime(
      this,
      panels: _panels,
      notifyListeners: notifyListeners,
      keymap: keymap,
      deviceOutput: deviceOutput,
      output: output,
      minimumTapDuration: minimumTapDuration,
      shouldLatchModifiers: shouldLatchModifiers,
      shouldReturnToDefaultLayerOnSpace: shouldReturnToDefaultLayerOnSpace,
      shiftLongPressDuration: shiftLongPressDuration,
      shiftDoubleTapTimeout: shiftDoubleTapTimeout,
      tappingTerm: tappingTerm,
      repeatConfig: repeatConfig,
      clock: clock ?? DateTime.now,
    );
    _runtime.startSensorEngines();
    if (onKeyEvent != null) addKeyEventListener(onKeyEvent);
    if (onActivation != null) addActivationListener(onActivation);
  }

  late final KeyboardRuntime _runtime;
  late final KeyboardPanelController _panels;

  /// The panels of this keyboard.
  ///
  /// Open one with [KeyboardPanelController.open], close it with
  /// [KeyboardPanelController.close], and read [KeyboardPanelController.stack]
  /// and [KeyboardPanelController.topPanelId] here.
  KeyboardPanelController get panels => _panels;

  /// How long a synthetic device tap holds its keys.
  ///
  /// It applies to chords fired from a macro or an accessibility tap, and to
  /// the tap of a device hold-tap. A key held by a finger stays held until it
  /// lifts.
  Duration get minimumTapDuration => _runtime.minimumTapDuration;

  /// Whether modifiers stay on until their key is tapped again.
  ///
  /// By default they release after the next character, as on phones. A Shift
  /// key is always released that way; only a `ModifierAction(shift)` key
  /// latches.
  bool get shouldLatchModifiers => _runtime.shouldLatchModifiers;

  set shouldLatchModifiers(bool value) => _runtime.shouldLatchModifiers = value;

  /// Whether Space returns to [Keymap.defaultLayerName], as phone
  /// keyboards do after a symbol.
  bool get shouldReturnToDefaultLayerOnSpace =>
      _runtime.shouldReturnToDefaultLayerOnSpace;

  set shouldReturnToDefaultLayerOnSpace(bool value) =>
      _runtime.shouldReturnToDefaultLayerOnSpace = value;

  /// How long Shift must be held to become Caps Lock.
  Duration get shiftLongPressDuration => _runtime.shiftLongPressDuration;

  /// The longest gap between two Shift taps that turns on Caps Lock.
  Duration get shiftDoubleTapTimeout => _runtime.shiftDoubleTapTimeout;

  /// How long a [HoldTapAction] key must be held to count as a hold, unless the
  /// action sets its own.
  Duration get tappingTerm => _runtime.tappingTerm;

  /// Timing for keys that repeat while held.
  KeyboardRepeatConfig get repeatConfig => _runtime.repeatConfig;

  /// Calls [listener] for every key event until it is removed.
  ///
  /// Does nothing after [dispose].
  void addKeyEventListener(ValueChanged<LayeredKeyboardEvent> listener) =>
      _runtime.addKeyEventListener(listener);

  /// Stops calling [listener].
  void removeKeyEventListener(ValueChanged<LayeredKeyboardEvent> listener) =>
      _runtime.removeKeyEventListener(listener);

  /// Calls [listener] for every tap and repeat, after the key event
  /// listeners, until it is removed.
  ///
  /// Only activations type and run actions, so a listener that only cares
  /// about those can take them alone here. Does nothing after [dispose].
  void addActivationListener(ValueChanged<LayeredKeyboardEvent> listener) =>
      _runtime.addActivationListener(listener);

  /// Stops calling [listener] for activations.
  void removeActivationListener(ValueChanged<LayeredKeyboardEvent> listener) =>
      _runtime.removeActivationListener(listener);

  /// Calls [listener] for what the sensors do, such as a pinch on a touchpad.
  ///
  /// The sensors act on the emulated devices with or without a listener. It is
  /// for an app that wants the exact values. Does nothing after [dispose].
  void addSensorEventListener(ValueChanged<SensorEvent> listener) =>
      _runtime.addSensorEventListener(listener);

  /// Stops calling [listener].
  void removeSensorEventListener(ValueChanged<SensorEvent> listener) =>
      _runtime.removeSensorEventListener(listener);

  /// Routes activation events through a composer into [target], and keeps
  /// automatic Shift in sync with it.
  ///
  /// ```dart
  /// final keyboard = LayeredKeyboardController(keymap: myKeymap);
  /// keyboard.attachTarget(
  ///   TextEditingControllerTarget(textController, focusNode: focusNode),
  ///   capitalization: TextCapitalization.sentences,
  /// );
  /// ```
  ///
  /// [composer] is the pipeline to use; without one a plain [InputComposer]
  /// is made for the attachment. [language]'s typing stages are appended
  /// after the composer's own, for as long as the attachment lasts. One
  /// attachment at a time: attaching again detaches the previous one, and
  /// [dispose] detaches too. The returned attachment's
  /// [KeyboardTextAttachment.detach] stops the routing.
  KeyboardTextAttachment attachTarget(
    TextTarget target, {
    InputComposer? composer,
    TextCapitalization capitalization = TextCapitalization.none,
    KeyboardLanguage? language,
  }) => _runtime.attachTarget(
    target,
    composer: composer,
    capitalization: capitalization,
    language: language,
  );

  /// What the sensor [sensorId] does on the active layers.
  ///
  /// It is the binding of the highest active layer that has one, with the parts
  /// it leaves open filled in from the layers below; see [SensorBinding.over].
  /// Null when no active layer binds the sensor.
  SensorBinding? sensorBinding(String sensorId) =>
      _runtime.sensorBinding(sensorId);

  /// The value of the knob or slider [sensorId] from 0 to 1, or null when the
  /// keymap has none by that id.
  ///
  /// The value belongs to what the control does. A layer that gives it another
  /// binding has another value, which is kept while the layer is off. Pass
  /// [layerName] for the value on that layer instead of the one shown now.
  double? sensorValue(String sensorId, {String? layerName}) =>
      _runtime.sensorValue(sensorId, layerName: layerName);

  /// Moves the knob or slider [sensorId] to [value], clamped from 0 to 1.
  ///
  /// It moves the control's axis, but runs no step action and reports no event,
  /// so an app can show a value that changed elsewhere. Pass [layerName] to set
  /// the value on that layer instead of the one shown now. Does nothing after
  /// [dispose].
  void setSensorValue(String sensorId, double value, {String? layerName}) =>
      _runtime.setSensorValue(sensorId, value, layerName: layerName);

  /// The names of the active layers, from the bottom of the stack to the top.
  ///
  /// 1. [baseLayerName].
  /// 2. [toggledLayerNames], in the order the keymap declares them.
  /// 3. [stickyLayerName].
  /// 4. Held layers, the most recently pressed on top.
  /// 5. Layers whose [Keymap.conditionalLayers] rule is met.
  List<String> get activeLayerNames => _runtime.activeLayerNames;

  /// The layer at the bottom of the stack, changed by [switchLayer].
  String get baseLayerName => _runtime.baseLayerName;

  /// The layers switched on with `&tog`.
  Set<String> get toggledLayerNames => _runtime.toggledLayerNames;

  /// The layer waiting for one key press (`&sl`), if any.
  String? get stickyLayerName => _runtime.stickyLayerName;

  /// Whether [layerName] is anywhere in [activeLayerNames].
  bool isLayerActive(String layerName) => _runtime.isLayerActive(layerName);

  /// The name of the top layer, the one the keyboard shows.
  String get currentLayerName => _runtime.currentLayerName;

  /// Whether Shift is on for the next character. False under Caps Lock.
  bool get isShifted => _runtime.isShifted;

  /// Whether Shift is on because of auto-capitalization, not the user.
  ///
  /// Letters are capitalized either way. Keys with a
  /// [KeyBinding.shiftedAction], such as a digit that becomes a symbol, only
  /// change when the user turned Shift on.
  bool get isShiftAutomatic => _runtime.isShiftAutomatic;

  /// Whether Caps Lock is on.
  bool get isCapsLocked => _runtime.isCapsLocked;

  /// Whether typing is private: nothing is learned from it or kept.
  ///
  /// It is the user's switch ([isPrivateModeOn]) or the focused field's wish:
  /// the field's options ask for it, the field hides its text, or the field
  /// forbids learning. Listeners are notified when either part changes.
  bool get isPrivate => _runtime.isPrivate;

  /// The user's own private switch.
  ///
  /// The package does not save it. An app that wants it kept between runs
  /// saves this value itself and sets it again when it starts.
  bool get isPrivateModeOn => _runtime.isPrivateModeOn;

  /// Turns the user's private switch on or off.
  set isPrivateModeOn(bool value) => _runtime.isPrivateModeOn = value;

  /// Whether the focused field asked for private mode.
  ///
  /// Only `LayeredKeyboardInput` sets it: when a field attaches, and cleared
  /// when none is attached. A panel reads it to know whether the user's
  /// own switch ([isPrivateModeOn]) is what is being shown.
  bool get isFieldPrivate => _runtime.isFieldPrivate;

  /// The device output this controller drives, or null when it has none.
  ///
  /// Keys and sensors send their device actions here.
  DeviceOutput? get deviceOutput => _runtime.deviceOutput;

  /// Where text-capable actions go.
  ///
  /// It defaults to [KeyboardOutput.textInput] without an output and to
  /// [KeyboardOutput.emulatedDevices] with one. Setting
  /// [KeyboardOutput.emulatedDevices] or [KeyboardOutput.both] without an
  /// output throws a [StateError].
  KeyboardOutput get output => _runtime.output;

  set output(KeyboardOutput value) => _runtime.output = value;

  /// Whether Caps Lock shows as on.
  ///
  /// With a device output and target LEDs known, this is the target's
  /// Caps Lock, which may differ from the controller's own [isCapsLocked].
  /// Otherwise it is the local state.
  bool get isCapsLockShown => _runtime.isCapsLockShown;

  /// Whether characters are typed in capitals, by Shift or Caps Lock.
  bool get isUpperCase => _runtime.isUpperCase;

  /// The modifiers that are on, including Shift and Caps Lock as
  /// [ModifierType.shift].
  Set<ModifierType> get activeModifiers => _runtime.activeModifiers;

  /// Whether [type] is in [activeModifiers].
  bool isModifierActive(ModifierType type) => _runtime.isModifierActive(type);

  /// The one-shot modifiers armed for the next content key.
  ///
  /// Latched one-shots (tapped repeatedly) are not included: they stay in
  /// [activeModifiers] until tapped off, like a toggled modifier.
  Set<ModifierType> get oneShotModifiers => _runtime.oneShotModifiers;

  /// The keys that are down right now.
  ///
  /// It is read-only: the returned set cannot be changed, and only the
  /// keyboard adds and removes keys. Listen to it to rebuild when it
  /// changes. A key enters on its press and leaves on its release, whichever
  /// input started it: a pointer, focus activation or a semantics action.
  /// Keys are compared by identity, as the binding instance that was pressed.
  ///
  /// A key pressed twice, such as the same binding under two fingers, stays
  /// until both are released. The set is empty once the controller is
  /// disposed.
  ValueListenable<Set<KeyBinding>> get pressedBindings =>
      _runtime.pressedBindings;

  /// The ids of the slots that look pressed right now.
  ///
  /// It sits next to [pressedBindings] and covers the same presses by
  /// their slot ids: from a touch, from [pressKey], and from
  /// [showPressed], which only changes how a key looks. Listen to it
  /// to rebuild when it changes. It is read-only, and empty once the
  /// controller is disposed.
  ValueListenable<Set<String>> get pressedKeyIds => _runtime.pressedKeyIds;

  /// Turns Shift on or off. Turning it on turns Caps Lock off.
  ///
  /// Pass [isAutomatic] when auto-capitalization does it, so only letters
  /// change; see [isShiftAutomatic]. It never downgrades a Shift the user
  /// turned on.
  void setShift(bool value, {bool isAutomatic = false}) =>
      _runtime.setShift(value, isAutomatic: isAutomatic);

  /// Turns Caps Lock on or off. Turning it on turns Shift off.
  void setCapsLock(bool value) => _runtime.setCapsLock(value);

  /// Switches the overlay [layerName] on or off, like a `&tog` key.
  void toggleLayer(String layerName) => _runtime.toggleLayer(layerName);

  /// Arms [layerName] for the next key press, like a `&sl` key. Null disarms.
  void setStickyLayer(String? layerName) => _runtime.setStickyLayer(layerName);

  /// Returns to [Keymap.defaultLayerName] with no layers on top.
  void resetLayers() => _runtime.resetLayers();

  /// Taps [key]: applies its effect on layers, Shift and modifiers, and sends
  /// a [LayeredKeyboardEventType.keyTap] event.
  ///
  /// [alternate] is the long-press choice that was made, if any.
  /// [actionOverride] runs that action instead of the key's own.
  ///
  /// This is for a host's own buttons — a toolbar undo button, a panel's
  /// choice, a remote's OK on the focused key — that dispatch a binding the
  /// way a key tap would. The keyboard's keys go through its runtime.
  ///
  /// Code has three ways to dispatch a press, by what it holds: this
  /// method taps a [KeyBinding], [tapAction] taps a bare
  /// [KeyboardAction], and [pressKey] with [releaseKey] (or [tapKey])
  /// presses and releases a key of the current layer by its slot id,
  /// through the full press path a touch takes.
  void tapBinding(
    KeyBinding key, {
    KeyAlternate? alternate,
    KeyboardAction? actionOverride,
  }) => _runtime.tapBinding(
    key,
    alternate: alternate,
    actionOverride: actionOverride,
  );

  /// Taps [action]: applies its effect on layers, Shift and modifiers, and
  /// sends a [LayeredKeyboardEventType.keyTap] event, as a short tap of a
  /// key carrying it does.
  ///
  /// This is [tapBinding] of a binding made from [action] alone, for a
  /// host's own buttons that hold a bare action rather than a key.
  void tapAction(KeyboardAction action) =>
      tapBinding(KeyBinding(action: action, label: action.defaultLabel));

  /// Presses the key [keyId] of the current layer from code.
  ///
  /// The binding is resolved on the current layer at press time, as a
  /// touch is, and the press goes through the normal path: layers,
  /// hold-tap, behaviours, one-shot modifiers and device output all
  /// apply, and events are sent. [releaseKey] releases with the
  /// binding pressed here, even if the layer changed in between.
  /// Pressing a key already held from code does nothing. An unknown
  /// [keyId] throws an [ArgumentError] naming the id and the current
  /// layer.
  ///
  /// With [tapBinding] and [tapAction] this completes how code
  /// dispatches presses: by slot id here, by binding and by bare
  /// action there. Unlike them it holds the key down until
  /// [releaseKey], so a hold-tap held past its tapping term presses
  /// its hold side, as a finger would.
  void pressKey(String keyId) => _runtime.pressKey(keyId);

  /// Releases the key [keyId] that [pressKey] pressed, tapping it as
  /// a lift does.
  ///
  /// The release uses the binding that was pressed, even if the
  /// layer changed in between. Without a matching [pressKey] it does
  /// nothing, and never throws for an unknown id.
  void releaseKey(String keyId) => _runtime.releaseKey(keyId);

  /// Taps the key [keyId]: [pressKey], wait [hold], then [releaseKey].
  ///
  /// The wait is a plain timer, so a test's fake async clock drives
  /// it. The default 40 ms is under the usual tapping term, so a
  /// hold-tap key taps; hold it longer than the term to press its
  /// hold side. An unknown [keyId] completes the future with the
  /// [ArgumentError] [pressKey] throws, before anything is pressed.
  Future<void> tapKey(
    String keyId, {
    Duration hold = const Duration(milliseconds: 40),
  }) async {
    pressKey(keyId);
    await Future<void>.delayed(hold);
    releaseKey(keyId);
  }

  /// Releases every key pressed from code with [pressKey], the
  /// normal way.
  ///
  /// [dispose] calls this, so every press from code gets its one
  /// release. Keys a finger holds are not code presses and are left
  /// to their sessions.
  void releaseAllKeys() => _runtime.releaseAllKeys();

  /// Shows the key [keyId] pressed, or not, without pressing it.
  ///
  /// Nothing resolves, no event is sent and no action runs, in any
  /// interaction mode: it is for testers and overlays that mirror a
  /// physical keyboard. [clearShownPressed] clears every id this
  /// set. An unknown id simply shows nothing.
  void showPressed(String keyId, {required bool isPressed}) =>
      _runtime.showPressed(keyId, isPressed: isPressed);

  /// Clears every id [showPressed] set.
  void clearShownPressed() => _runtime.clearShownPressed();

  /// The layers being shown. Assigning another keymap resets layers, panels,
  /// Shift, modifiers and focus.
  Keymap get keymap => _runtime.keymap;

  set keymap(Keymap value) => _runtime.keymap = value;

  /// The top layer, with its transparent keys (`&trans`) filled in from the
  /// layers below.
  ///
  /// A transparent key falls through to the same id lower in the stack: its
  /// own [KeyBinding.fallThroughId], or its slot id when it has none. A slot with no
  /// binding is left out, so it is empty space. What the sensors do is in
  /// [sensorBinding].
  KeyboardLayer get currentLayer => _runtime.currentLayer;

  /// Makes [layerName] the base layer and clears toggled and sticky layers,
  /// like a `&to` key.
  void switchLayer(String layerName) => _runtime.switchLayer(layerName);

  /// The key that has focus under remote or D-pad navigation.
  ///
  /// Read it to show or press the highlighted key, as a remote's OK button
  /// does with [tapBinding]. The keyboard moves it; setting it is the
  /// keyboard's own.
  KeyBinding? get focusedBinding => _runtime.focusedBinding;

  @override
  void dispose() {
    if (_runtime.isDisposed) return;
    _runtime.dispose();
    super.dispose();
  }
}

/// One text target attached to a keyboard with
/// `LayeredKeyboardController.attachTarget`.
///
/// Detaching stops the routing: the composer stops hearing activations, and
/// a composer the attachment made is disposed with it. A composer the host
/// passed in stays the host's to dispose.
final class KeyboardTextAttachment {
  /// Creates an attachment for [composer], typing into [target].
  ///
  /// Only `LayeredKeyboardController.attachTarget` creates one; [onDetach]
  /// stops the routing when it is detached.
  @internal
  factory KeyboardTextAttachment({
    required InputComposer composer,
    required void Function() onDetach,
    required TextTarget target,
    required KeyboardLanguage? language,
  }) => KeyboardTextAttachment._(composer, onDetach, target, language);

  KeyboardTextAttachment._(
    this.composer,
    this._onDetach,
    this._target,
    this._language,
  );

  /// The composer activations are routed through.
  final InputComposer composer;

  final TextTarget _target;
  KeyboardLanguage? _language;

  /// The language whose stages run, if any.
  @internal
  KeyboardLanguage? get language => _language;
  final void Function() _onDetach;
  bool _detached = false;

  /// Switches the attached target to [language]'s typing stages.
  ///
  /// Composition in progress is finished on the target first, the previous
  /// language's stages are disposed, and the stages the host gave the
  /// composer are kept. Does nothing when [language] is already active, or
  /// after [detach].
  void setLanguage(KeyboardLanguage? language) {
    if (_detached || language == _language) return;
    _language = language;
    composer.replaceLanguageStages(
      language?.createInputStages() ?? const [],
      target: _target,
    );
  }

  /// Stops routing activations into the target.
  ///
  /// Detaching again does nothing. Attaching another target to the same
  /// controller, or disposing the controller, detaches too.
  void detach() {
    if (_detached) return;
    _detached = true;
    _onDetach();
  }
}
