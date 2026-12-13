import 'dart:async';
import 'dart:collection' show Queue;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;
import 'package:flutter/services.dart';

import '../devices/emulated_devices.dart';
import '../devices/emulated_gamepad.dart';
import '../devices/emulated_keyboard.dart';
import '../devices/emulated_mouse.dart';
import '../devices/emulation_time.dart';
import '../devices/engines/hat_switch_composer.dart';
import '../devices/host_keyboard_layout.dart';
import '../gestures/sensor_engines/pointing_stick_engine.dart';
import '../gestures/sensor_engines/sensor_engine_host.dart';
import '../gestures/sensor_engines/value_engine.dart';
import '../gestures/sensor_engines/touchpad_engine.dart';
import '../input/text_target.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_sensor.dart';
import '../models/keyboard_repeat_config.dart';
import '../models/layered_keyboard_event.dart';
import '../models/sensor_binding.dart';
import '../models/sensor_event.dart';
import '../models/touchpad_options.dart';

/// The state of a `LayeredKeyboard`: its layers, Shift, modifiers and key
/// events.
///
/// The controller holds no text. It reports every key interaction as a
/// [LayeredKeyboardEvent] to `onKeyEvent` and to listeners added with
/// [addKeyEventListener]; your code decides what they do. `TextInputHandler`
/// does that for text fields.
///
/// Layers work like those of ZMK keyboard firmware. A base layer is always
/// active, and toggled, sticky, held and conditional layers stack on top of it.
class LayeredKeyboardController extends ChangeNotifier {
  /// Creates a controller for [keymap].
  ///
  /// [clock] replaces [DateTime.now] for the double-tap timing, for tests.
  ///
  /// Pass [devices] to let the keys drive emulated input devices, and
  /// [output] to choose where text-capable actions go. Without devices,
  /// [output] must stay [KeyboardOutput.textInput]. [minimumTapDuration] is
  /// how long a synthetic device tap, such as a chord in a macro, holds its
  /// keys.
  LayeredKeyboardController({
    required KeyboardKeymap keymap,
    ValueChanged<LayeredKeyboardEvent>? onKeyEvent,
    EmulatedDevices? devices,
    KeyboardOutput? output,
    this.minimumTapDuration = const Duration(milliseconds: 10),
    this._latchModifiers = false,
    this._returnToDefaultLayerOnSpace = false,
    this.shiftLongPressDuration = const Duration(milliseconds: 600),
    this.shiftDoubleTapTimeout = const Duration(milliseconds: 300),
    this.tappingTerm = const Duration(milliseconds: 200),
    this.repeatConfig = const KeyboardRepeatConfig(),
    DateTime Function()? clock,
  }) : _keymap = keymap,
       _baseLayerName = keymap.defaultLayerName,
       _clock = clock ?? DateTime.now,
       _devices = devices,
       _output =
           output ??
           (devices == null
               ? KeyboardOutput.textInput
               : KeyboardOutput.emulatedDevices) {
    keymap.validate();
    _validateDeviceActions(keymap, devices);
    _validateDeviceSensors(keymap, devices);
    _deviceSource = devices?.attach();
    devices?.keyboard.state.addListener(_onHostLedsChanged);
    _sensorEngines = SensorEngineHost(this);
    if (onKeyEvent != null) {
      addKeyEventListener(onKeyEvent);
    }
  }

  /// The sensor engines of this controller, by sensor id.
  ///
  /// They exist for every sensor of the keymap, with or without devices.
  late final SensorEngineHost _sensorEngines;

  final EmulatedDevices? _devices;

  EmulatedInputSource? _deviceSource;

  KeyboardOutput _output;

  /// How long a synthetic device tap holds its keys.
  ///
  /// It applies to chords fired from a macro or an accessibility tap, and to
  /// the tap of a device hold-tap. A key held by a finger stays held until it
  /// lifts.
  final Duration minimumTapDuration;

  /// The device holds of each key press, so a release sends back exactly what
  /// its press sent.
  final Map<KeyBinding, List<_DeviceHold>> _deviceHolds = Map.identity();

  /// Timers that release scheduled device taps and macro steps.
  final List<EmulationTimer> _deviceTimers = [];
  final Queue<List<_DeviceInput>> _waitingDeviceTaps = Queue();

  /// The one-shot layer that was on when each held key went down, which a
  /// device key ends on its lift.
  final Map<KeyBinding, String> _pressStickyLayers = Map.identity();

  /// When the held device Shift went down, or null once it applied to a key.
  DateTime? _hostShiftPressTime;
  bool _isDeviceTapHeld = false;

  KeyboardKeymap _keymap;

  String _baseLayerName;
  final Set<String> _toggledLayers = {};
  String? _stickyLayer;
  final List<KeyBinding> _momentaryStack = [];
  final Map<KeyBinding, ModifierType> _heldModifiers = {};

  /// One-shot modifiers armed for the next content tap, latched ones,
  /// and their timers and rapid-tap counts. See [OneShotModifierAction].
  final Set<ModifierType> _oneShotArmed = {};
  final Set<ModifierType> _oneShotLatched = {};
  final Map<ModifierType, Timer> _oneShotTimers = {};
  final Map<ModifierType, int> _oneShotTapCounts = {};
  final Map<ModifierType, DateTime> _oneShotLastTap = {};
  final Map<KeyBinding, DateTime> _oneShotPressTimes = {};

  /// When the last key went down, for require-prior-idle decisions.
  DateTime? _lastKeyPressAt;

  /// Records a key going down and returns how long before it the
  /// previous key went down, or null for the first press.
  @internal
  Duration? markKeyPressIdle() {
    final now = _clock();
    final previous = _lastKeyPressAt;
    _lastKeyPressAt = now;
    return previous == null ? null : now.difference(previous);
  }

  /// Activates the hold side of every undecided sensor hold-tap whose
  /// flavor is [HoldTapFlavor.holdPreferred], as a key press does.
  @internal
  void activatePendingSensorHoldTaps() {
    _sensorEngines.activatePendingHoldTaps();
  }

  /// The open panels, bottom to top. Panels are not layers: they leave the
  /// layer stack alone.
  final List<String> _panelStack = [];

  /// The panel that redirected key events, and where it sent them.
  String? _redirectedPanelId;
  TextTarget? _redirectedTextTarget;
  String? _panelBackPanelId;
  bool Function()? _panelBackHandler;

  bool _isShifted = false;
  bool _isShiftAutomatic = false;
  bool _isCapsLocked = false;
  bool _isPrivateModeOn = false;
  bool _isFieldPrivate = false;

  /// Whether Shift was latched by a `ModifierAction(shift)` key. Only that kind
  /// survives a keystroke when [latchModifiers] is set.
  bool _shiftFromModifierAction = false;

  DateTime? _lastShiftTapTime;

  bool _latchModifiers;

  /// Whether modifiers stay on until their key is tapped again.
  ///
  /// By default they release after the next character, as on phones. A Shift
  /// key is always released that way; only a `ModifierAction(shift)` key
  /// latches.
  bool get latchModifiers => _latchModifiers;

  set latchModifiers(bool value) {
    if (_latchModifiers == value) return;
    _latchModifiers = value;
    notifyListeners();
  }

  bool _returnToDefaultLayerOnSpace;

  /// Whether Space returns to [KeyboardKeymap.defaultLayerName], as phone
  /// keyboards do after a symbol.
  bool get returnToDefaultLayerOnSpace => _returnToDefaultLayerOnSpace;

  set returnToDefaultLayerOnSpace(bool value) {
    if (_returnToDefaultLayerOnSpace == value) return;
    _returnToDefaultLayerOnSpace = value;
    notifyListeners();
  }

  /// How long Shift must be held to become Caps Lock.
  final Duration shiftLongPressDuration;

  /// The longest gap between two Shift taps that turns on Caps Lock.
  final Duration shiftDoubleTapTimeout;

  /// How long a [HoldTapAction] key must be held to count as a hold, unless the
  /// action sets its own.
  final Duration tappingTerm;

  /// Timing for keys that repeat while held.
  final KeyboardRepeatConfig repeatConfig;

  final DateTime Function() _clock;

  /// Active modifiers (Ctrl, Alt, Meta, Shift).
  final Set<ModifierType> _activeModifiers = {};

  /// Listeners fired on key interactions.
  final List<ValueChanged<LayeredKeyboardEvent>> _keyEventListeners = [];

  // A control has one value for each thing it does on some layer.
  final Map<(String, SensorBinding?), double> _sensorValues = {};
  final List<ValueChanged<SensorEvent>> _sensorEventListeners = [];
  final Map<String, LayerSensorBinding> _cachedSensorBindings = {};

  List<String>? _cachedActiveLayers;
  KeyboardLayer? _cachedResolvedLayer;

  void _invalidateLayerCache() {
    _cachedActiveLayers = null;
    _cachedResolvedLayer = null;
    _cachedSensorBindings.clear();
  }

  /// Calls [listener] for every key event until it is removed.
  ///
  /// Does nothing after [dispose].
  void addKeyEventListener(ValueChanged<LayeredKeyboardEvent> listener) {
    if (_disposed) return;
    _keyEventListeners.add(listener);
  }

  /// Stops calling [listener].
  void removeKeyEventListener(ValueChanged<LayeredKeyboardEvent> listener) {
    _keyEventListeners.remove(listener);
  }

  /// Calls [listener] for what the sensors do, such as a pinch on a touchpad.
  ///
  /// The sensors act on the emulated devices with or without a listener. It is
  /// for an app that wants the exact values. Does nothing after [dispose].
  void addSensorEventListener(ValueChanged<SensorEvent> listener) {
    if (_disposed) return;
    _sensorEventListeners.add(listener);
  }

  /// Stops calling [listener].
  void removeSensorEventListener(ValueChanged<SensorEvent> listener) {
    _sensorEventListeners.remove(listener);
  }

  /// Reports [event] to the sensor event listeners.
  @internal
  void emitSensorEvent(SensorEvent event) {
    if (_disposed) return;
    for (final listener in List.of(_sensorEventListeners)) {
      listener(event);
    }
  }

  /// What the sensor [sensorId] does on the active layers.
  ///
  /// It is the binding of the highest active layer that has one, with the parts
  /// it leaves open filled in from the layers below; see [SensorBinding.over].
  /// Null when no active layer binds the sensor.
  SensorBinding? sensorBinding(String sensorId) =>
      layerSensorBinding(sensorId).binding;

  /// What the sensor [sensorId] does, and the layer that says so.
  @internal
  LayerSensorBinding layerSensorBinding(String sensorId) =>
      _cachedSensorBindings[sensorId] ??= _resolveSensorBinding(sensorId);

  LayerSensorBinding _resolveSensorBinding(String sensorId) {
    SensorBinding? result;
    String? layerName;
    for (final name in activeLayerNames.reversed) {
      final binding = _keymap.layers[name]?.sensorBindings[sensorId];
      if (binding == null) continue;
      if (result == null) {
        result = binding;
        layerName = name;
      } else if (binding.runtimeType != result.runtimeType) {
        // Another kind of binding has nothing to fill in.
        break;
      } else {
        result = result.over(binding);
      }
    }
    return (binding: result, layerName: layerName);
  }

  /// The key that pressing [sensor] presses on the active layers, if any.
  ///
  /// The highest layer that binds its `pressKey` wins. A transparent key falls
  /// through.
  @internal
  KeyBinding? keyOfSensor(KeyboardSensor sensor) {
    final id = sensor.pressKey;
    if (id == null) return null;
    for (final name in activeLayerNames.reversed) {
      final key = _keymap.layers[name]?.bindings[id];
      if (key != null && key.action is! TransparentAction) return key;
    }
    return null;
  }

  /// The value of the knob or slider [sensorId] from 0 to 1, or null when the
  /// keymap has none by that id.
  ///
  /// The value belongs to what the control does. A layer that gives it another
  /// binding has another value, which is kept while the layer is off. Pass
  /// [layerName] for the value on that layer instead of the one shown now.
  double? sensorValue(String sensorId, {String? layerName}) =>
      switch (_keymap.sensors[sensorId]) {
        ValueSensor(:final initialValue) =>
          _sensorValues[(sensorId, _valueBinding(sensorId, layerName))] ??
              initialValue,
        _ => null,
      };

  /// Moves the knob or slider [sensorId] to [value], clamped from 0 to 1.
  ///
  /// It moves the control's axis, but runs no step action and reports no event,
  /// so an app can show a value that changed elsewhere. Pass [layerName] to set
  /// the value on that layer instead of the one shown now. Does nothing after
  /// [dispose].
  void setSensorValue(String sensorId, double value, {String? layerName}) {
    if (_disposed) return;
    if (value.isNaN) {
      throw ArgumentError.value(value, 'value', 'must be a number');
    }
    final binding = _valueBinding(sensorId, layerName);
    final clamped = value.clamp(0.0, 1.0);
    _sensorValues[(sensorId, binding)] = clamped;
    if (_sensorEngines.engineFor(sensorId) case final ValueEngine engine) {
      engine.handleValueSet(binding, clamped);
    }
  }

  SensorBinding? _valueBinding(String sensorId, String? layerName) {
    if (layerName == null) return sensorBinding(sensorId);
    final binding = _keymap.layers[layerName]?.sensorBindings[sensorId];
    if (binding == null) {
      throw ArgumentError.value(
        layerName,
        'layerName',
        'No such layer binds the sensor "$sensorId"',
      );
    }
    return binding;
  }

  /// The value that [sensorId] was given for [binding], or null before the
  /// first change.
  @internal
  double? storedSensorValue(String sensorId, SensorBinding? binding) =>
      _sensorValues[(sensorId, binding)];

  /// Keeps the [value] a finger gave [sensorId] for [binding].
  @internal
  void storeSensorValue(
    String sensorId,
    SensorBinding? binding,
    double value,
  ) => _sensorValues[(sensorId, binding)] = value;

  /// The long-lived engines of the sensors, by sensor id.
  ///
  /// The keyboard's region widgets route their pointers here, and this
  /// controller owns their lifetime.
  @internal
  SensorEngineHost get sensorEngines => _sensorEngines;

  /// Releases every device output held by the keyboard, keys and sensors.
  ///
  /// The keyboard calls it when the app is paused or hidden, so nothing stays
  /// down on the other side of the emulated connection.
  @internal
  void releaseAllDevices() {
    _waitingDeviceTaps.clear();
    _sensorEngines.releaseAll();
    _devices?.releaseAll();
  }

  static String? _momentaryLayerNameFor(KeyBinding key) => switch (key.action) {
    LayerMomentaryAction(:final layerName) => layerName,
    HoldTapAction(hold: LayerMomentaryAction(:final layerName)) => layerName,
    _ => null,
  };

  /// The names of the active layers, from the bottom of the stack to the top.
  ///
  /// 1. [baseLayerName].
  /// 2. [toggledLayerNames], in the order the keymap declares them.
  /// 3. [stickyLayerName].
  /// 4. Held layers, the most recently pressed on top.
  /// 5. Layers whose [KeyboardKeymap.conditionalLayers] rule is met.
  List<String> get activeLayerNames {
    final cached = _cachedActiveLayers;
    if (cached != null) return cached;

    final stack = <String>[_baseLayerName];

    for (final name in _keymap.layers.keys) {
      if (_toggledLayers.contains(name) && !stack.contains(name)) {
        stack.add(name);
      }
    }

    final sticky = _stickyLayer;
    if (sticky != null &&
        _keymap.layers.containsKey(sticky) &&
        !stack.contains(sticky)) {
      stack.add(sticky);
    }

    for (final key in _momentaryStack) {
      final layerName = _momentaryLayerNameFor(key);
      if (layerName != null && _keymap.layers.containsKey(layerName)) {
        stack.remove(layerName);
        stack.add(layerName);
      }
    }

    if (_keymap.conditionalLayers.isNotEmpty) {
      final activeSet = stack.toSet();
      var added = true;
      var iterations = 0;
      while (added && iterations < _keymap.conditionalLayers.length) {
        added = false;
        iterations++;
        for (final rule in _keymap.conditionalLayers) {
          if (!activeSet.contains(rule.thenLayer) &&
              _keymap.layers.containsKey(rule.thenLayer) &&
              rule.ifLayers.isNotEmpty &&
              rule.ifLayers.every(activeSet.contains)) {
            stack.add(rule.thenLayer);
            activeSet.add(rule.thenLayer);
            added = true;
          }
        }
      }
    }

    final result = List<String>.unmodifiable(stack);
    _cachedActiveLayers = result;
    return result;
  }

  /// The layer at the bottom of the stack, changed by [switchLayer].
  String get baseLayerName => _baseLayerName;

  /// The layers switched on with `&tog`.
  Set<String> get toggledLayerNames => Set.unmodifiable(_toggledLayers);

  /// The layer waiting for one key press (`&sl`), if any.
  String? get stickyLayerName => _stickyLayer;

  /// Whether [layerName] is anywhere in [activeLayerNames].
  bool isLayerActive(String layerName) => activeLayerNames.contains(layerName);

  /// The name of the top layer, the one the keyboard shows.
  String get currentLayerName => activeLayerNames.last;

  /// Whether Shift is on for the next character. False under Caps Lock.
  bool get isShifted => _isShifted;

  /// Whether Shift is on because of auto-capitalization, not the user.
  ///
  /// Letters are capitalized either way. Keys with a
  /// [KeyBinding.shiftedAction], such as a digit that becomes a symbol, only
  /// change when the user turned Shift on.
  bool get isShiftAutomatic => _isShifted && _isShiftAutomatic;

  /// Whether Caps Lock is on.
  bool get isCapsLocked => _isCapsLocked;

  /// Whether typing is private: nothing is learned from it or kept.
  ///
  /// It is the user's switch ([isPrivateModeOn]) or the focused field's wish:
  /// the field's options ask for it, the field hides its text, or the field
  /// forbids learning. Listeners are notified when either part changes.
  bool get isPrivate => _isPrivateModeOn || _isFieldPrivate;

  /// The user's own private switch.
  ///
  /// The package does not save it. An app that wants it kept between runs
  /// saves this value itself and sets it again when it starts.
  bool get isPrivateModeOn => _isPrivateModeOn;

  /// Turns the user's private switch on or off.
  set isPrivateModeOn(bool value) {
    if (_isPrivateModeOn == value) return;
    _isPrivateModeOn = value;
    notifyListeners();
  }

  /// Whether the focused field asked for private mode.
  ///
  /// Only `LayeredKeyboardInput` sets it: when a field attaches, and cleared
  /// when none is attached. A panel reads it to know whether the user's
  /// own switch ([isPrivateModeOn]) is what is being shown.
  bool get isFieldPrivate => _isFieldPrivate;

  /// Sets whether the focused field asked for private mode. See
  /// [isFieldPrivate].
  @internal
  set isFieldPrivate(bool value) {
    // The keyboard clears it after the frame that removed it, when the app
    // may have disposed the controller already.
    if (_disposed || _isFieldPrivate == value) return;
    _isFieldPrivate = value;
    notifyListeners();
  }

  /// The emulated devices this controller drives, or null when it has none.
  EmulatedDevices? get devices => _devices;

  /// The input source this controller's regions and keys drive the devices
  /// with, or null without devices.
  @internal
  EmulatedInputSource? get deviceSource => _deviceSource;

  /// Where text-capable actions go.
  ///
  /// It defaults to [KeyboardOutput.textInput] without devices and to
  /// [KeyboardOutput.emulatedDevices] with them. Setting
  /// [KeyboardOutput.emulatedDevices] or [KeyboardOutput.both] without devices
  /// throws a [StateError].
  KeyboardOutput get output => _output;

  set output(KeyboardOutput value) {
    if (value != KeyboardOutput.textInput && _devices == null) {
      throw StateError(
        'KeyboardOutput.${value.name} needs EmulatedDevices. '
        'Pass them to the LayeredKeyboardController constructor.',
      );
    }
    if (_output == value) return;
    _output = value;
    notifyListeners();
  }

  /// Whether Caps Lock shows as on.
  ///
  /// With a device output and host LEDs known, this is the host's Caps Lock,
  /// which may differ from the controller's own [isCapsLocked]. Otherwise it
  /// is the local state.
  bool get isCapsLockShown {
    if (_output == KeyboardOutput.textInput) return _isCapsLocked;
    final hostLeds = _devices?.keyboard.state.value.hostLeds;
    return hostLeds?.isCapsLock ?? _isCapsLocked;
  }

  KeyboardLeds? _lastHostLeds;

  void _onHostLedsChanged() {
    if (_disposed) return;
    // The keyboard state also changes on every held key; only the host LEDs
    // matter here.
    final hostLeds = _devices?.keyboard.state.value.hostLeds;
    if (hostLeds == _lastHostLeds) return;
    _lastHostLeds = hostLeds;
    if (_output == KeyboardOutput.textInput) return;
    notifyListeners();
  }

  /// Whether characters are typed in capitals, by Shift or Caps Lock.
  bool get isUpperCase => _isCapsLocked || _isShifted;

  /// The modifiers that are on, including Shift and Caps Lock as
  /// [ModifierType.shift].
  Set<ModifierType> get activeModifiers => Set.unmodifiable(_activeModifiers);

  /// Whether [type] is in [activeModifiers].
  bool isModifierActive(ModifierType type) => _activeModifiers.contains(type);

  /// The one-shot modifiers armed for the next content key.
  ///
  /// Latched one-shots (tapped repeatedly) are not included: they stay in
  /// [activeModifiers] until tapped off, like a toggled modifier.
  Set<ModifierType> get oneShotModifiers => Set.unmodifiable(_oneShotArmed);

  /// Arms, latches or disarms a one-shot modifier for a tap of its key.
  void _armOneShotModifier(OneShotModifierAction action) {
    final type = action.type;
    if (_oneShotLatched.remove(type)) {
      // Tapping a latched one-shot turns it fully off.
      _oneShotArmed.remove(type);
      _oneShotTimers.remove(type)?.cancel();
      _oneShotTapCounts.remove(type);
      _oneShotLastTap.remove(type);
      if (!_heldModifiers.values.contains(type)) {
        _activeModifiers.remove(type);
      }
      if (type == ModifierType.shift && !_isCapsLocked) {
        _isShifted = false;
        _shiftFromModifierAction = false;
      }
      _syncShiftModifier();
      return;
    }
    final now = _clock();
    final lastTap = _oneShotLastTap[type];
    final rapid = lastTap != null && now.difference(lastTap) < tappingTerm;
    final count = rapid ? (_oneShotTapCounts[type] ?? 0) + 1 : 1;
    _oneShotTapCounts[type] = count;
    _oneShotLastTap[type] = now;
    _activeModifiers.add(type);
    if (type == ModifierType.shift) {
      _isShifted = true;
      _isShiftAutomatic = false;
      _shiftFromModifierAction = true;
      _isCapsLocked = false;
    }
    _syncShiftModifier();
    if (count >= action.tapToggleCount) {
      _oneShotLatched.add(type);
      _oneShotArmed.remove(type);
      _oneShotTimers.remove(type)?.cancel();
    } else {
      _oneShotArmed.add(type);
      _oneShotTimers[type]?.cancel();
      _oneShotTimers[type] = Timer(
        action.timeout,
        () => _expireOneShotModifier(type),
      );
    }
  }

  /// Disarms an armed one-shot whose timeout ran out.
  void _expireOneShotModifier(ModifierType type) {
    _oneShotTimers.remove(type);
    if (!_oneShotArmed.remove(type)) return;
    _oneShotTapCounts.remove(type);
    _oneShotLastTap.remove(type);
    if (!_oneShotLatched.contains(type) &&
        !_heldModifiers.values.contains(type)) {
      _activeModifiers.remove(type);
    }
    if (type == ModifierType.shift &&
        !_isCapsLocked &&
        !_heldModifiers.values.contains(ModifierType.shift)) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    _syncShiftModifier();
    if (!_disposed) notifyListeners();
  }

  /// Spends the one-shots armed before [preEmitArmed] on a content tap.
  void _consumeOneShots(
    Set<ModifierType> preEmitArmed,
    KeyboardAction effectiveAction,
  ) {
    if (preEmitArmed.isEmpty) return;
    // Modifier, layer and panel taps keep an arm alive, as they keep a
    // sticky layer: arming several in a row combines them.
    if (effectiveAction is ShiftAction ||
        effectiveAction is CapsLockAction ||
        effectiveAction is ModifierAction ||
        effectiveAction is OneShotModifierAction ||
        effectiveAction is LayerToAction ||
        effectiveAction is LayerMomentaryAction ||
        effectiveAction is LayerToggleAction ||
        effectiveAction is LayerStickyAction ||
        effectiveAction is HoldTapAction ||
        effectiveAction is TransparentAction ||
        effectiveAction is OpenPanelAction ||
        effectiveAction is ClosePanelAction ||
        effectiveAction is NoopAction) {
      return;
    }
    for (final type in preEmitArmed) {
      if (_oneShotLatched.contains(type)) continue;
      _oneShotArmed.remove(type);
      _oneShotTimers.remove(type)?.cancel();
      _oneShotTapCounts.remove(type);
      _oneShotLastTap.remove(type);
      if (!_heldModifiers.values.contains(type)) {
        _activeModifiers.remove(type);
      }
      if (type == ModifierType.shift &&
          !_isCapsLocked &&
          !_heldModifiers.values.contains(ModifierType.shift)) {
        _isShifted = false;
        _shiftFromModifierAction = false;
      }
    }
    _syncShiftModifier();
  }

  /// Keeps [ModifierType.shift] in [_activeModifiers] in sync with
  /// [_isShifted] and [_isCapsLocked].
  void _syncShiftModifier() {
    if (_isShifted || _isCapsLocked) {
      _activeModifiers.add(ModifierType.shift);
    } else {
      _activeModifiers.remove(ModifierType.shift);
    }
  }

  bool _disposed = false;

  final _PressedKeys _pressedKeys = _PressedKeys();

  /// The keys that are down right now.
  ///
  /// It is read-only: the returned set cannot be changed, and only the
  /// controller adds and removes keys. Listen to it to rebuild when it
  /// changes. A key enters on its press and leaves on its release, whichever
  /// input started it: a pointer, focus activation, a semantics action or a
  /// direct [pressKey] call. Keys are compared by identity, as the binding
  /// instance that was pressed.
  ///
  /// A key pressed twice, such as the same binding under two fingers, stays
  /// until both are released. The set is empty once the controller is
  /// disposed.
  ValueListenable<Set<KeyBinding>> get pressedKeys => _pressedKeys;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sensorEngines.dispose();
    _devices?.keyboard.state.removeListener(_onHostLedsChanged);
    for (final timer in _deviceTimers) {
      timer.cancel();
    }
    _deviceTimers.clear();
    _waitingDeviceTaps.clear();
    _deviceHolds.clear();
    // Releases everything this controller still holds on the devices, before
    // the host goes away.
    _deviceSource?.detach();
    _deviceSource = null;
    _pressedKeys
      ..clearForDispose()
      ..dispose();
    _shiftLongPressTimer?.cancel();
    _shiftLongPressTimer = null;
    for (final timer in _oneShotTimers.values) {
      timer.cancel();
    }
    _oneShotTimers.clear();
    _oneShotArmed.clear();
    _oneShotLatched.clear();
    _oneShotTapCounts.clear();
    _oneShotLastTap.clear();
    _oneShotPressTimes.clear();
    _keyEventListeners.clear();
    _sensorEventListeners.clear();
    _panelStack.clear();
    _clearPanelRedirect();
    super.dispose();
  }

  void _emitEvent(
    LayeredKeyboardEventType type,
    KeyBinding key, {
    String? character,
    KeyAlternate? alternate,
    KeyboardAction? actionOverride,
    bool? isShifted,
    bool? isCapsLocked,
    Set<ModifierType>? modifiers,
    String? layerName,
  }) {
    if (_disposed) return;
    final event = LayeredKeyboardEvent(
      type: type,
      key: key,
      layerName: layerName ?? currentLayerName,
      character: character,
      isShifted: isShifted ?? _isShifted,
      isCapsLocked: isCapsLocked ?? _isCapsLocked,
      modifiers: modifiers ?? activeModifiers,
      alternate: alternate,
      actionOverride: actionOverride,
    );

    for (final listener in List.of(_keyEventListeners)) {
      listener(event);
    }
  }

  /// Turns Shift on or off. Turning it on turns Caps Lock off.
  ///
  /// Pass [isAutomatic] when auto-capitalization does it, so only letters
  /// change; see [isShiftAutomatic]. It never downgrades a Shift the user
  /// turned on.
  void setShift(bool value, {bool isAutomatic = false}) {
    if (_isShifted == value && !(value && _isCapsLocked)) {
      if (!value || isAutomatic || !_isShiftAutomatic) return;
    }
    _isShifted = value;
    _isShiftAutomatic = value && isAutomatic;
    if (value) {
      _isCapsLocked = false;
    } else {
      _shiftFromModifierAction = false;
    }
    _syncShiftModifier();
    notifyListeners();
  }

  /// Turns Caps Lock on or off. Turning it on turns Shift off.
  void setCapsLock(bool value) {
    if (_isCapsLocked == value) return;
    _isCapsLocked = value;
    if (value) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    _syncShiftModifier();
    notifyListeners();
  }

  /// Switches the overlay [layerName] on or off, like a `&tog` key.
  void toggleLayer(String layerName) {
    if (!_keymap.layers.containsKey(layerName)) return;
    if (_toggleLayerInternal(layerName)) {
      _invalidateLayerCache();
      notifyListeners();
    }
  }

  bool _toggleLayerInternal(String layerName) {
    if (_toggledLayers.contains(layerName)) {
      _toggledLayers.remove(layerName);
      return true;
    }
    if (layerName == _baseLayerName) {
      if (_baseLayerName != _keymap.defaultLayerName) {
        _baseLayerName = _keymap.defaultLayerName;
        return true;
      }
      return false;
    }
    _toggledLayers.add(layerName);
    return true;
  }

  /// Arms [layerName] for the next key press, like a `&sl` key. Null disarms.
  void setStickyLayer(String? layerName) {
    if (layerName != null && !_keymap.layers.containsKey(layerName)) return;
    if (_stickyLayer == layerName) return;
    _stickyLayer = layerName;
    _invalidateLayerCache();
    notifyListeners();
  }

  /// Returns to [KeyboardKeymap.defaultLayerName] with no layers on top.
  void resetLayers() {
    if (_baseLayerName == _keymap.defaultLayerName &&
        _toggledLayers.isEmpty &&
        _stickyLayer == null &&
        _momentaryStack.isEmpty) {
      return;
    }
    _baseLayerName = _keymap.defaultLayerName;
    _toggledLayers.clear();
    _stickyLayer = null;
    _momentaryStack.clear();
    _invalidateLayerCache();
    notifyListeners();
  }

  /// The ids of the open panels, from the bottom of the stack to the top.
  ///
  /// Panels are not layers: they stack beside the layer stack and never change
  /// it. The list is a read-only copy; listen to the controller for changes.
  List<String> get panelStack => List<String>.unmodifiable(_panelStack);

  /// The id of the panel on top, or null when no panel is open.
  String? get topPanelId => _panelStack.isEmpty ? null : _panelStack.last;

  Set<String> _registeredPanelIds = const {};

  /// Records the ids of the panels the keyboard widget can show.
  ///
  /// The widget syncs this from its panels map, so gestures that open a
  /// panel by id (the spacebar's long press opening the language
  /// picker) can tell a registered panel from one that would only be
  /// popped again unshown.
  @internal
  void setRegisteredPanelIds(Set<String> ids) {
    if (_registeredPanelIds.length == ids.length &&
        _registeredPanelIds.containsAll(ids)) {
      return;
    }
    _registeredPanelIds = Set.unmodifiable(ids);
  }

  /// Whether the keyboard widget has a panel registered as [panelId].
  @internal
  bool hasRegisteredPanel(String panelId) =>
      _registeredPanelIds.contains(panelId);

  /// Whether at least one panel is open.
  bool get hasOpenPanel => _panelStack.isNotEmpty;

  /// The text target the top panel redirected key events to, if any.
  ///
  /// A panel sets it with `KeyboardPanelContext.redirectTextTo`. It is null
  /// while no panel redirects, so keys edit the focused field as usual.
  TextTarget? get redirectedTextTarget => _redirectedTextTarget;

  /// Opens the panel [panelId] on top of the stack.
  ///
  /// Opening the panel that is already on top does nothing. Opening another
  /// panel keeps the one below it in the stack, and drops any text redirect of
  /// the panel that was on top. Opening a panel that is already in the stack
  /// returns to it, dropping the panels above it, so reopening it never
  /// nests a second copy — the emoji key while its search panel is open
  /// lands back on the picker.
  ///
  /// The keyboard shows the panel of [topPanelId] from its
  /// `LayeredKeyboard.panels` map. A stack change clears the redirect, so a
  /// closed or replaced panel never keeps receiving keys.
  void openPanel(String panelId) {
    if (_pushPanel(panelId)) notifyListeners();
  }

  /// Closes the panel on top, if any.
  ///
  /// Back on the keyboard closes a panel before it hides the keyboard.
  void closePanel() {
    if (_popPanel()) notifyListeners();
  }

  /// Closes every panel.
  void closeAllPanels() {
    if (_clearPanels()) notifyListeners();
  }

  /// Replaces the panel on top with [panelId], keeping any panel below it.
  ///
  /// The menu opens its panels this way: the panel takes the menu's place,
  /// so closing it returns to what was below the menu instead of reopening
  /// the menu. A panel opened over another in the usual way still stacks,
  /// so closing it returns to the panel below. With no panel open this is
  /// [openPanel]; replacing the panel on top with itself does nothing.
  void replaceTopPanel(String panelId) {
    if (_replaceTopPanel(panelId)) notifyListeners();
  }

  /// Points keys at [target] for the panel [panelId], or clears it.
  ///
  /// `KeyboardPanelContext.redirectTextTo` is the public way in. It does
  /// nothing when [panelId] is not the top panel, so a disposing panel cannot
  /// take over the redirect of the panel that replaced it.
  @internal
  void redirectPanelText(String panelId, TextTarget? target) {
    if (panelId != topPanelId) return;
    if (identical(_redirectedTextTarget, target) &&
        _redirectedPanelId == (target == null ? null : panelId)) {
      return;
    }
    _redirectedPanelId = target == null ? null : panelId;
    _redirectedTextTarget = target;
  }

  /// Registers [handler] as what back does first for the panel [panelId],
  /// or clears it when [handler] is null.
  ///
  /// A panel in a mode of its own, such as selecting several items, takes
  /// back for itself before the panel as a whole closes. It does nothing
  /// when [panelId] is not the top panel, so a panel that is gone or
  /// covered cannot keep taking back from the one above it. Clearing only
  /// clears this panel's own handler.
  void setPanelBackHandler(String panelId, bool Function()? handler) {
    if (handler == null) {
      if (_panelBackPanelId == panelId) {
        _panelBackPanelId = null;
        _panelBackHandler = null;
      }
      return;
    }
    if (panelId != topPanelId) return;
    _panelBackPanelId = panelId;
    _panelBackHandler = handler;
  }

  /// Asks the top panel's back handler, if it registered one, to take back.
  ///
  /// True means the handler took it and the panel stays open. Back route
  /// handlers call this before closing the panel.
  @internal
  bool handlePanelBack() {
    final handler = _panelBackHandler;
    if (handler == null || _panelBackPanelId != topPanelId) return false;
    return handler();
  }

  bool _pushPanel(String panelId) {
    if (_panelStack.isNotEmpty && _panelStack.last == panelId) return false;
    final existing = _panelStack.indexOf(panelId);
    if (existing >= 0) {
      _panelStack.removeRange(existing + 1, _panelStack.length);
    } else {
      _panelStack.add(panelId);
    }
    _clearPanelRedirect();
    return true;
  }

  bool _replaceTopPanel(String panelId) {
    if (_panelStack.isEmpty) {
      _panelStack.add(panelId);
    } else if (_panelStack.last == panelId) {
      return false;
    } else {
      _panelStack[_panelStack.length - 1] = panelId;
    }
    _clearPanelRedirect();
    return true;
  }

  bool _popPanel() {
    if (_panelStack.isEmpty) return false;
    _panelStack.removeLast();
    _clearPanelRedirect();
    return true;
  }

  bool _clearPanels() {
    if (_panelStack.isEmpty && _redirectedTextTarget == null) return false;
    _panelStack.clear();
    _clearPanelRedirect();
    return true;
  }

  void _clearPanelRedirect() {
    _redirectedPanelId = null;
    _redirectedTextTarget = null;
    _panelBackPanelId = null;
    _panelBackHandler = null;
  }

  static bool _keepsStickyLayer(KeyboardAction action) =>
      action is ShiftAction ||
      action is CapsLockAction ||
      action is ModifierAction ||
      action is OneShotModifierAction ||
      action is DelayAction ||
      action is LayerToAction ||
      action is LayerMomentaryAction ||
      action is LayerToggleAction ||
      action is LayerStickyAction ||
      action is TransparentAction ||
      action is OpenPanelAction ||
      action is ClosePanelAction ||
      action is NoopAction;

  /// Taps [key]: applies its effect on layers, Shift and modifiers, and sends
  /// a [LayeredKeyboardEventType.keyTap] event.
  ///
  /// [alternate] is the long-press choice that was made, if any.
  /// [actionOverride] runs that action instead of the key's own.
  void tapKey(
    KeyBinding key, {
    KeyAlternate? alternate,
    KeyboardAction? actionOverride,
  }) {
    final initialActiveLayers = activeLayerNames;
    final initialIsShifted = _isShifted;
    final initialIsCapsLocked = _isCapsLocked;
    final initialModifiers = Set<ModifierType>.from(_activeModifiers);
    final preEmitOneShots = Set<ModifierType>.from(_oneShotArmed);
    final initialPanels = List<String>.of(_panelStack);
    final preEmitLayerName = initialActiveLayers.last;
    final preEmitStickyLayer = _stickyLayer;

    final effectiveAction =
        actionOverride ??
        alternate?.action ??
        key.resolveTapAction(
          isShifted: _isShifted,
          isShiftAutomatic: _isShiftAutomatic,
        );
    String? character;

    if (effectiveAction is! ShiftAction) {
      _hostShiftPressTime = null;
      _lastShiftTapTime = null;
      _shiftLongPressFired = false;
    }

    // Panels stack beside layers, so they are handled before the layer actions
    // rather than as one of them.
    if (effectiveAction case OpenPanelAction(:final panelId)) {
      _pushPanel(panelId);
    } else if (effectiveAction is ClosePanelAction) {
      _popPanel();
    }

    switch (effectiveAction) {
      case CharacterAction():
        character = isUpperCase && effectiveAction.value.length == 1
            ? effectiveAction.value.toUpperCase()
            : effectiveAction.value;
      case MultiTapAction(:final characters):
        // The first press decides the case and uses up a one-shot Shift, as
        // a character key does; later presses of the cycle keep it.
        if (characters.isNotEmpty) {
          final first = characters.first;
          character = isUpperCase && first.length == 1
              ? first.toUpperCase()
              : first;
        }
      case MacroAction():
      case MacroSequenceAction():
        break;
      case ShiftAction():
        _shiftFromModifierAction = false;
        // Emulated output holds the device's Shift: Caps Lock timing and
        // double-tap belong to the host, not the on-screen key.
        if (_output == KeyboardOutput.emulatedDevices) {
          _toggleHostShiftLatch();
          break;
        }
        if (_shiftLongPressFired) {
          _shiftLongPressFired = false;
          _shiftLongPressTimer?.cancel();
          _shiftLongPressTimer = null;
          break;
        }
        _shiftLongPressFired = false;
        final now = _clock();
        if (_isCapsLocked || (_isShifted && _lastShiftTapTime == null)) {
          _isShifted = false;
          _isCapsLocked = false;
        } else if (_isShifted) {
          if (_lastShiftTapTime != null &&
              now.difference(_lastShiftTapTime!) < shiftDoubleTapTimeout) {
            _isCapsLocked = true;
            _isShifted = false;
          } else {
            _isShifted = false;
          }
        } else {
          _isShifted = true;
          _isShiftAutomatic = false;
        }
        _lastShiftTapTime = now;
      case CapsLockAction():
        _isCapsLocked = !_isCapsLocked;
        _isShifted = false;
        _shiftFromModifierAction = false;
      case ModifierAction(:final type):
        if (_activeModifiers.contains(type)) {
          _activeModifiers.remove(type);
        } else {
          _activeModifiers.add(type);
        }
        if (type == ModifierType.shift) {
          _isShifted = _activeModifiers.contains(ModifierType.shift);
          _isShiftAutomatic = false;
          _shiftFromModifierAction = _isShifted;
          if (!_isShifted) _isCapsLocked = false;
        }
      case OneShotModifierAction():
        // A short press arms (or, repeated, latches); a press held past
        // the tapping term was a plain held modifier and arms nothing.
        final pressTime = _oneShotPressTimes[key];
        final isTap =
            pressTime == null || _clock().difference(pressTime) < tappingTerm;
        if (isTap) _armOneShotModifier(effectiveAction);
      case DelayAction():
        break;
      case LayerToAction(:final layerName):
        if (_keymap.layers.containsKey(layerName)) {
          _baseLayerName = layerName;
          _toggledLayers.clear();
          _stickyLayer = null;
          _invalidateLayerCache();
        }
      case LayerToggleAction(:final layerName):
        if (_keymap.layers.containsKey(layerName)) {
          _toggleLayerInternal(layerName);
          _invalidateLayerCache();
        }
      case LayerStickyAction(:final layerName):
        if (_keymap.layers.containsKey(layerName)) {
          _stickyLayer = _stickyLayer == layerName ? null : layerName;
          _invalidateLayerCache();
        }
      case LayerMomentaryAction():
      case TransparentAction():
      case HoldTapAction():
      case BackspaceAction():
      case DeleteWordAction():
      case EnterAction():
      case SpaceAction():
      case ArrowLeftAction():
      case ArrowRightAction():
      case ArrowUpAction():
      case ArrowDownAction():
      case HomeAction():
      case EndAction():
      case PageUpAction():
      case PageDownAction():
      case NoopAction():
      case CustomAction():
      case TabAction():
      case SelectAllAction():
      case UndoAction():
      case RedoAction():
      case CutAction():
      case CopyAction():
      case PasteAction():
      case ClearAction():
      case DismissKeyboardAction():
      case OpenPanelAction():
      case ClosePanelAction():
      case KeyAction():
      case KeyChordAction():
      case MouseButtonAction():
      case GamepadButtonAction():
      case GamepadDPadAction():
      case TouchpadClickAction():
        break;
    }

    // The Caps Lock key reaches the host by itself.
    if (effectiveAction is! CapsLockAction) {
      _matchHostCapsLock(wasCapsLocked: initialIsCapsLocked);
    }
    _handleDeviceTap(key, effectiveAction);
    _syncShiftModifier();

    final preEmitIsShifted = _isShifted;
    final preEmitIsCapsLocked = _isCapsLocked;
    final preEmitModifiers = Set<ModifierType>.from(_activeModifiers);
    final preEmitShiftFromModifier = _shiftFromModifierAction;
    final emitLayerName =
        (effectiveAction is LayerToAction ||
            effectiveAction is LayerToggleAction ||
            effectiveAction is LayerStickyAction)
        ? currentLayerName
        : preEmitLayerName;

    // Left null for a plain tap, so such events compare equal to ones built by
    // hand.
    final resolvedOverride = alternate == null && effectiveAction != key.action
        ? effectiveAction
        : null;

    _emitEvent(
      LayeredKeyboardEventType.keyTap,
      key,
      character: character,
      alternate: alternate,
      actionOverride: resolvedOverride,
      isShifted: preEmitIsShifted,
      isCapsLocked: preEmitIsCapsLocked,
      modifiers: Set.unmodifiable(preEmitModifiers),
      layerName: emitLayerName,
    );

    final isTextKey =
        effectiveAction is CharacterAction ||
        effectiveAction is MultiTapAction ||
        effectiveAction is MacroAction ||
        effectiveAction is MacroSequenceAction;
    final keepStickyShift =
        (_latchModifiers && preEmitShiftFromModifier) ||
        _oneShotLatched.contains(ModifierType.shift);
    final consumeShift =
        preEmitIsShifted && !preEmitIsCapsLocked && !keepStickyShift;

    if (isTextKey && consumeShift) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    if (!_latchModifiers && effectiveAction is TabAction && consumeShift) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    if (!_latchModifiers &&
        (isTextKey ||
            effectiveAction is SpaceAction ||
            effectiveAction is EnterAction ||
            effectiveAction is TabAction)) {
      _activeModifiers.removeAll(
        preEmitModifiers.where((type) => !_oneShotLatched.contains(type)),
      );
    }
    _consumeOneShots(preEmitOneShots, effectiveAction);

    // Auto-pop one-shot sticky layer after a real key action (only if the
    // listener didn't explicitly switch sticky layers during dispatch).
    if (preEmitStickyLayer != null &&
        _stickyLayer == preEmitStickyLayer &&
        !_keepsStickyLayer(effectiveAction)) {
      _stickyLayer = null;
      _invalidateLayerCache();
    }

    _returnToDefaultLayerAfter(effectiveAction);

    _syncShiftModifier();
    final currentLayersNow = activeLayerNames;
    final stateChanged =
        !const ListEquality<String>().equals(
          initialActiveLayers,
          currentLayersNow,
        ) ||
        _isShifted != initialIsShifted ||
        _isCapsLocked != initialIsCapsLocked ||
        !const SetEquality<ModifierType>().equals(
          initialModifiers,
          _activeModifiers,
        ) ||
        !const ListEquality<String>().equals(initialPanels, _panelStack);
    if (stateChanged) notifyListeners();
  }

  /// Goes back to the default layer when [action] is a space and
  /// [returnToDefaultLayerOnSpace] asks for it.
  void _returnToDefaultLayerAfter(KeyboardAction action) {
    if (!_returnToDefaultLayerOnSpace ||
        action is! SpaceAction ||
        _momentaryStack.isNotEmpty) {
      return;
    }
    if (_baseLayerName == _keymap.defaultLayerName &&
        _toggledLayers.isEmpty &&
        _stickyLayer == null) {
      return;
    }
    _baseLayerName = _keymap.defaultLayerName;
    _toggledLayers.clear();
    _stickyLayer = null;
    _invalidateLayerCache();
  }

  /// Whether holding Shift has already turned on Caps Lock.
  bool _shiftLongPressFired = false;

  /// The keys holding a layer right now, the most recent last.
  @internal
  List<KeyBinding> get heldMomentaryKeys => List.unmodifiable(_momentaryStack);

  Timer? _shiftLongPressTimer;

  void _pushMomentary(KeyBinding key, String layerName) {
    if (!_keymap.layers.containsKey(layerName)) return;
    final alreadyHeld = _momentaryStack.any((k) => identical(k, key));
    if (!alreadyHeld) {
      _momentaryStack.add(key);
      _invalidateLayerCache();
      notifyListeners();
    }
  }

  void _popMomentary(KeyBinding key) {
    final idx = _momentaryStack.indexWhere((k) => identical(k, key));
    if (idx != -1) {
      _momentaryStack.removeAt(idx);
      _invalidateLayerCache();
      notifyListeners();
    }
  }

  /// Starts [holdAction], the hold part of a [HoldTapAction] key held past its
  /// tapping term.
  void activateHold(KeyBinding key, KeyboardAction holdAction) {
    if (_disposed) return;
    if (_isDeviceCapable(holdAction)) {
      switch (holdAction) {
        case LayerMomentaryAction(:final layerName):
          _pushMomentary(key, layerName);
        case ShiftAction():
          _heldModifiers[key] = ModifierType.shift;
          _isShifted = true;
          _isShiftAutomatic = false;
          _isCapsLocked = false;
          _syncShiftModifier();
          notifyListeners();
        case ModifierAction(:final type) || OneShotModifierAction(:final type):
          _heldModifiers[key] = type;
          final changed = _activeModifiers.add(type);
          if (type == ModifierType.shift) {
            _isShifted = true;
            _isShiftAutomatic = false;
            _isCapsLocked = false;
          }
          _syncShiftModifier();
          if (changed || type == ModifierType.shift) notifyListeners();
        default:
          break;
      }
      final action = holdAction;
      if (action is MacroSequenceAction) {
        _playMacroSequence(action.actions);
      } else {
        final inputs = _deviceInputsFor(action);
        if (inputs != null && inputs.isNotEmpty) {
          _holdDevice(key, _DeviceHold(inputs));
        }
      }
      return;
    }
    switch (holdAction) {
      case LayerMomentaryAction(:final layerName):
        _pushMomentary(key, layerName);
      case ModifierAction(:final type) || OneShotModifierAction(:final type):
        _heldModifiers[key] = type;
        final changed = _activeModifiers.add(type);
        if (type == ModifierType.shift) {
          _isShifted = true;
          _isShiftAutomatic = false;
          _isCapsLocked = false;
        }
        _syncShiftModifier();
        if (changed || type == ModifierType.shift) notifyListeners();
      default:
        tapKey(key, actionOverride: holdAction);
    }
  }

  /// Ends what [activateHold] started.
  void releaseHold(KeyBinding key, KeyboardAction holdAction) {
    if (_disposed) return;
    switch (holdAction) {
      case LayerMomentaryAction():
        _popMomentary(key);
      case OneShotModifierAction(:final type):
        if (_removeHeldModifierEntry(key) &&
            !_heldModifiers.values.contains(type) &&
            !_oneShotArmed.contains(type) &&
            !_oneShotLatched.contains(type)) {
          _activeModifiers.remove(type);
          if (type == ModifierType.shift) {
            _isShifted = false;
            _shiftFromModifierAction = false;
          }
          _syncShiftModifier();
          notifyListeners();
        }
      case ModifierAction(:final type):
        final hadHeld = _removeHeldModifierEntry(key);
        if (hadHeld && !_heldModifiers.values.contains(type)) {
          _activeModifiers.remove(type);
          if (type == ModifierType.shift) {
            _isShifted = false;
            _shiftFromModifierAction = false;
          }
          _syncShiftModifier();
          notifyListeners();
        }
      case ShiftAction():
        if (_removeHeldModifierEntry(key) &&
            !_heldModifiers.values.contains(ModifierType.shift)) {
          _isShifted = false;
          _shiftFromModifierAction = false;
          _syncShiftModifier();
          notifyListeners();
        }
      default:
        break;
    }
    _releaseLastDeviceHold(key);
  }

  bool _removeHeldModifierEntry(KeyBinding key) {
    for (final k in _heldModifiers.keys) {
      if (identical(k, key)) {
        _heldModifiers.remove(k);
        return true;
      }
    }
    return false;
  }

  /// Reports that [key] went down.
  ///
  /// Starts a `&mo` layer and, unless the output is only emulated devices, the
  /// timer that turns a held
  /// Shift into Caps Lock. A [HoldTapAction] key waits for [activateHold]. The
  /// key is added to [pressedKeys] until its release.
  void pressKey(KeyBinding key) {
    if (_disposed) return;
    _pressedKeys.press(key);
    final action = key.action;
    if (action is LayerMomentaryAction) {
      _pushMomentary(key, action.layerName);
    }

    if (action is ShiftAction && _output != KeyboardOutput.emulatedDevices) {
      _shiftLongPressFired = false;
      _shiftLongPressTimer?.cancel();
      _shiftLongPressTimer = Timer(shiftLongPressDuration, () {
        _shiftLongPressFired = true;
        final wasCapsLocked = _isCapsLocked;
        _isCapsLocked = true;
        _matchHostCapsLock(wasCapsLocked: wasCapsLocked);
        _isShifted = false;
        _shiftFromModifierAction = false;
        _syncShiftModifier();
        notifyListeners();
      });
    }

    if (action is OneShotModifierAction) {
      // Held, a one-shot modifier is a plain held modifier; the tap on
      // release decides whether it also arms for the next key.
      _heldModifiers[key] = action.type;
      _oneShotPressTimes[key] = _clock();
      final changed = _activeModifiers.add(action.type);
      if (action.type == ModifierType.shift) {
        _isShifted = true;
        _isShiftAutomatic = false;
        _isCapsLocked = false;
      }
      _syncShiftModifier();
      if (changed || action.type == ModifierType.shift) notifyListeners();
    }

    _pressDevicePart(key, action);
    if (_stickyLayer case final layerName?) _pressStickyLayers[key] = layerName;
    if (action is ShiftAction && _latchesHostShift) {
      _hostShiftPressTime = _clock();
    }

    _emitEvent(LayeredKeyboardEventType.keyDown, key);
  }

  /// Reports that [key] came up, ending a held layer.
  ///
  /// Removes one press of [key] from [pressedKeys].
  void releaseKey(KeyBinding key) {
    if (_disposed) return;
    _pressedKeys.release(key);
    final action = key.action;
    if (action is LayerMomentaryAction ||
        (action is HoldTapAction && action.hold is LayerMomentaryAction)) {
      _popMomentary(key);
    }

    if (action is ShiftAction) {
      _shiftLongPressTimer?.cancel();
      _shiftLongPressTimer = null;
      if (_shiftLongPressFired) {
        _shiftLongPressFired = false;
      }
    }

    if (action is OneShotModifierAction) {
      _oneShotPressTimes.remove(key);
      final type = action.type;
      final hadHeld = _removeHeldModifierEntry(key);
      if (hadHeld &&
          !_heldModifiers.values.contains(type) &&
          !_oneShotArmed.contains(type) &&
          !_oneShotLatched.contains(type)) {
        _activeModifiers.remove(type);
        if (type == ModifierType.shift && !_isCapsLocked) {
          _isShifted = false;
          _shiftFromModifierAction = false;
        }
        _syncShiftModifier();
        notifyListeners();
      }
    }

    _releaseLastDeviceHold(key);
    _pressStickyLayers.remove(key);

    _emitEvent(LayeredKeyboardEventType.keyUp, key);
  }

  /// Ends a press of the device key [key] that ran no [tapKey], just before its
  /// [releaseKey].
  ///
  /// Such a key acts when it goes down, so its effects on the keyboard itself
  /// are left for its lift: a tapped Shift latches and a one-shot layer ends. A
  /// cancelled press skips this.
  @internal
  void completeDevicePress(KeyBinding key) {
    if (_disposed) return;
    final action = key.action;
    if (action is ShiftAction) {
      final pressTime = _hostShiftPressTime;
      _hostShiftPressTime = null;
      if (pressTime == null) return;
      // A Shift held for something else, such as a click, is no tap. Text under
      // another finger is: it types on its own lift and still needs the Shift.
      final isTap =
          _clock().difference(pressTime) < shiftLongPressDuration ||
          _pressedKeys.value.any((pressed) => typesOnHost(pressed.action));
      if (!isTap) return;
    }
    _applyDeviceTap(action, stickyLayerName: _pressStickyLayers.remove(key));
  }

  /// Applies to the keyboard what a tap of [action] on the devices means.
  void _applyDeviceTap(KeyboardAction action, {String? stickyLayerName}) {
    final layersBefore = activeLayerNames;
    final wasShifted = _isShifted;
    if (action is ShiftAction) {
      _toggleHostShiftLatch();
    } else if (action is MacroSequenceAction && _latchesHostShift) {
      _isShifted = false;
    }
    if (stickyLayerName != null &&
        _stickyLayer == stickyLayerName &&
        !_keepsStickyLayer(action)) {
      _stickyLayer = null;
      _invalidateLayerCache();
    }
    _returnToDefaultLayerAfter(action);
    if (_isShifted == wasShifted &&
        listEquals(layersBefore, activeLayerNames)) {
      return;
    }
    _syncShiftModifier();
    notifyListeners();
  }

  /// Whether a Shift tap latches for the next character typed on the host.
  ///
  /// It must, because a tapped Shift holds no key by the time that character
  /// goes out.
  bool get _latchesHostShift =>
      _output == KeyboardOutput.emulatedDevices &&
      _devices?.keyboard.config.hostLayout != null;

  void _toggleHostShiftLatch() {
    if (!_latchesHostShift) return;
    _isShifted = !_isShifted;
    _isShiftAutomatic = false;
    _lastShiftTapTime = null;
  }

  /// Taps the host's Caps Lock when a Shift gesture changed the local one.
  ///
  /// The host flips letters by its own Caps Lock, so text in the field and on
  /// the host agree only while both have the same one.
  void _matchHostCapsLock({required bool wasCapsLocked}) {
    if (_output != KeyboardOutput.both || _isCapsLocked == wasCapsLocked) {
      return;
    }
    final keyboard = _devices?.keyboard;
    if (keyboard == null || keyboard.config.hostLayout == null) return;
    if (keyboard.state.value.hostLeds?.isCapsLock == _isCapsLocked) return;
    _tapDeviceInputs(const [_KeyInput(PhysicalKeyboardKey.capsLock)]);
  }

  /// Reports a long press on a [key] that has no alternates.
  void longPressKey(KeyBinding key) {
    _emitEvent(LayeredKeyboardEventType.keyLongPress, key);
  }

  /// Reports that the held [key] repeated.
  void repeatKey(KeyBinding key) {
    if (_output == KeyboardOutput.emulatedDevices &&
        _isDeviceCapable(key.action)) {
      return;
    }
    final resolvedAction = key.resolveTapAction(
      isShifted: _isShifted,
      isShiftAutomatic: _isShiftAutomatic,
    );
    String? character;
    if (resolvedAction is CharacterAction) {
      character = isUpperCase && resolvedAction.value.length == 1
          ? resolvedAction.value.toUpperCase()
          : resolvedAction.value;
    } else if (resolvedAction is MultiTapAction &&
        resolvedAction.characters.isNotEmpty) {
      final first = resolvedAction.characters.first;
      character = isUpperCase && first.length == 1
          ? first.toUpperCase()
          : first;
    }
    final resolvedOverride = resolvedAction != key.action
        ? resolvedAction
        : null;
    _emitEvent(
      LayeredKeyboardEventType.keyRepeat,
      key,
      character: character,
      actionOverride: resolvedOverride,
    );
  }

  // Device output.

  /// Whether presses of [key] drive the emulated devices.
  ///
  /// It is true when the resolved action is a device action, or when the
  /// output is not [KeyboardOutput.textInput] and the action maps through the
  /// fixed structural table.
  @internal
  bool isDeviceKey(KeyBinding key) => _isDeviceCapable(key.action);

  /// Whether [action] is one of the actions that name a device input directly,
  /// such as `KeyboardAction.key` or `KeyboardAction.mouseButton`.
  @internal
  bool isExplicitDeviceAction(KeyboardAction action) =>
      _isExplicitDeviceAction(action);

  /// Sends [key] as a synthetic device tap for accessibility activation.
  ///
  /// A key that is not a device key runs its normal tap instead.
  @internal
  void activateDeviceKey(KeyBinding key) {
    if (_disposed) return;
    final action = key.action;
    if (action is HoldTapAction || action is MacroSequenceAction) {
      tapKeyForOutput(key);
      return;
    }
    // Text is a tap of the keys that type it, wherever the text goes.
    if (typesOnHost(_resolvedTapAction(key))) {
      tapKey(key);
      return;
    }
    pressKey(key);
    if (_output == KeyboardOutput.both && !_isExplicitDeviceAction(action)) {
      tapKey(key);
    } else {
      completeDevicePress(key);
    }
    _scheduleDevice(minimumTapDuration, () => releaseKey(key));
  }

  KeyboardAction _resolvedTapAction(KeyBinding key) => key.resolveTapAction(
    isShifted: _isShifted,
    isShiftAutomatic: _isShiftAutomatic,
  );

  /// Sends one tap of [action] through the devices.
  ///
  /// A chord holds all its keys for [minimumTapDuration]. A macro sequence
  /// plays one step after another, and so does text, one character at a time.
  @internal
  void tapDeviceAction(KeyboardAction action) =>
      _tapDeviceAction(action, includeStructural: true);

  /// Taps [key] once the way the output wants, for hold-taps and for sensors
  /// that tap actions.
  ///
  /// A device key taps the emulated devices for [minimumTapDuration]. With
  /// [KeyboardOutput.both], a device key that also types, such as an arrow,
  /// runs its text tap too. Any other key runs its normal tap.
  @internal
  void tapKeyForOutput(KeyBinding key) {
    if (_disposed) return;
    final action = key.action;
    final tap = action is HoldTapAction ? action.tap : action;
    final isDevice = _isDeviceCapable(tap);
    final typesText =
        _output == KeyboardOutput.both && !_isExplicitDeviceAction(tap);
    if (!isDevice || typesText || typesOnHost(tap)) {
      // The tap sends text and macros to the host itself, except a macro under
      // a key that is still down.
      final isSentByTap =
          typesOnHost(tap) ||
          (tap is MacroSequenceAction && !_pressedKeys.value.contains(key));
      if (isDevice && !isSentByTap) tapDeviceAction(tap);
      tapKey(key);
      return;
    }
    final stickyLayerName = _stickyLayer;
    tapDeviceAction(tap);
    _applyDeviceTap(tap, stickyLayerName: stickyLayerName);
  }

  void _pressDevicePart(KeyBinding key, KeyboardAction action) {
    // A hold-tap decides on its timer: nothing is sent on down.
    if (action is HoldTapAction) return;
    if (action is MacroSequenceAction) {
      if (_isDeviceCapable(action)) _playMacroSequence(action.actions);
      return;
    }
    // Text goes out when the key is lifted, like the tap it is, so a press
    // cannot send it twice or make the host repeat it.
    if (action is CharacterAction ||
        action is MultiTapAction ||
        action is MacroAction) {
      return;
    }
    final inputs = _deviceInputsFor(action);
    if (inputs == null || inputs.isEmpty) return;
    _holdDevice(key, _DeviceHold(inputs));
  }

  void _holdDevice(KeyBinding key, _DeviceHold hold) {
    final devices = _devices;
    final source = _deviceSource;
    if (devices == null || source == null) return;
    _hostShiftPressTime = null;
    hold.press(devices, source);
    (_deviceHolds[key] ??= []).add(hold);
  }

  void _releaseLastDeviceHold(KeyBinding key) {
    final holds = _deviceHolds[key];
    if (holds == null || holds.isEmpty) return;
    final hold = holds.removeLast();
    final devices = _devices;
    final source = _deviceSource;
    if (devices != null && source != null) hold.release(devices, source);
    if (holds.isEmpty) _deviceHolds.remove(key);
  }

  void _tapDeviceInputs(List<_DeviceInput> inputs) {
    final devices = _devices;
    final source = _deviceSource;
    if (devices == null || source == null) return;
    // Taps of a fast wheel or knob come in the same moment. Overlapping ones
    // would merge into a single press, so each waits for the one before.
    if (_isDeviceTapHeld) {
      _waitingDeviceTaps.add(inputs);
      return;
    }
    final hold = _DeviceHold(inputs)..press(devices, source);
    _isDeviceTapHeld = true;
    _scheduleDevice(minimumTapDuration, () {
      hold.release(devices, source);
      _isDeviceTapHeld = false;
      if (_waitingDeviceTaps.isNotEmpty) {
        _tapDeviceInputs(_waitingDeviceTaps.removeFirst());
      }
    });
  }

  void _playMacroSequence(List<KeyboardAction> actions) {
    final steps = _deviceMacroSteps(actions);
    if (steps.isEmpty) return;
    _runMacroStep(steps, 0);
  }

  List<Object> _deviceMacroSteps(List<KeyboardAction> actions) {
    final steps = <Object>[];
    for (final action in actions) {
      if (action is MacroSequenceAction) {
        steps.addAll(_deviceMacroSteps(action.actions));
        continue;
      }
      if (action is DelayAction) {
        steps.add(action.duration);
        continue;
      }
      // Text is one step per character, so each one is typed in turn.
      final text = _hostTextInputs(action);
      if (text != null) {
        steps.addAll([
          for (final input in text) [input],
        ]);
        continue;
      }
      final inputs = _deviceInputsFor(action);
      if (inputs != null && inputs.isNotEmpty) {
        steps.add(inputs);
      } else {
        _warnIfDropped(action);
      }
    }
    return steps;
  }

  void _runMacroStep(List<Object> steps, int index) {
    if (_disposed || index >= steps.length) return;
    final step = steps[index];
    if (step is Duration) {
      _scheduleDevice(step, () => _runMacroStep(steps, index + 1));
      return;
    }
    final devices = _devices;
    final source = _deviceSource;
    if (devices == null || source == null) return;
    final hold = _DeviceHold(step as List<_DeviceInput>)
      ..press(devices, source);
    _scheduleDevice(minimumTapDuration, () {
      hold.release(devices, source);
      _runMacroStep(steps, index + 1);
    });
  }

  void _scheduleDevice(Duration delay, void Function() callback) {
    final scheduler = _devices?.scheduler;
    if (scheduler == null) {
      callback();
      return;
    }
    late final EmulationTimer timer;
    timer = scheduler.schedule(delay, () {
      _deviceTimers.remove(timer);
      if (_disposed) return;
      callback();
    });
    _deviceTimers.add(timer);
  }

  void _handleDeviceTap(KeyBinding key, KeyboardAction action) {
    if (action is MacroSequenceAction) {
      // A held macro already played on its press, so a tap of the same held
      // key must not play it twice.
      if (!_pressedKeys.value.contains(key)) {
        _playMacroSequence(action.actions);
      }
      return;
    }
    _tapDeviceAction(action, includeStructural: false);
  }

  /// Taps [action] once, typing it when it holds text.
  ///
  /// A tap of a device key has no press to pair with, so [includeStructural]
  /// leaves out the fixed table: a structural action that a press already sent
  /// would otherwise go to the host twice.
  void _tapDeviceAction(
    KeyboardAction action, {
    required bool includeStructural,
  }) {
    if (_disposed) return;
    if (action is MacroSequenceAction) {
      _playMacroSequence(action.actions);
      return;
    }
    final text = _hostTextInputs(action);
    if (text != null) {
      // Each character is a tap of its own in the queue, so it keeps its order
      // with the taps around it.
      for (final input in text) {
        _tapDeviceInputs([input]);
      }
      return;
    }
    final inputs = includeStructural
        ? _deviceInputsFor(action)
        : _explicitDeviceInputsFor(action);
    if (inputs != null && inputs.isNotEmpty) {
      _tapDeviceInputs(inputs);
      return;
    }
    _warnIfDropped(action);
  }

  List<_DeviceInput>? _deviceInputsFor(KeyboardAction action) {
    final explicit = _explicitDeviceInputsFor(action);
    if (explicit != null) return explicit;
    if (_output == KeyboardOutput.textInput) return null;
    return _structuralInputsFor(action);
  }

  /// The key strokes that type [action] on the host, one for each character.
  ///
  /// Null when [action] holds no text, the output leaves out the devices, no
  /// host layout is set, or the layout cannot type one of the characters: text
  /// types whole or not at all, so a host never sees half of it.
  List<_DeviceInput>? _hostTextInputs(KeyboardAction action) {
    if (_output == KeyboardOutput.textInput) return null;
    final layout = _devices?.keyboard.config.hostLayout;
    if (layout == null) return null;
    final text = switch (action) {
      CharacterAction(:final value) => _hostCharacter(value),
      // A multi-tap key types its last character: a host cannot take a
      // shown letter back when the key is pressed again.
      MultiTapAction(:final characters) =>
        characters.isEmpty ? null : _hostCharacter(characters.last),
      // A macro types what it says, as it does in a text field.
      MacroAction(:final value) => value,
      _ => null,
    };
    if (text == null || text.isEmpty) return null;
    final inputs = <_DeviceInput>[];
    for (final rune in text.runes) {
      final stroke = layout.strokeFor(String.fromCharCode(rune));
      if (stroke == null) return null;
      inputs.add(_TextInput(stroke));
    }
    return inputs;
  }

  /// [character] as the host types it, which is upper case while the local
  /// Shift is on.
  ///
  /// Caps Lock is the host's: with it on the host flips letters itself, and a
  /// Shift would flip them back.
  String _hostCharacter(String character) {
    if (character.length != 1 || !isUpperCase || isCapsLockShown) {
      return character;
    }
    final upper = character.toUpperCase();
    return upper.length == 1 ? upper : character;
  }

  /// Whether [action] types text on the emulated keyboard's host.
  ///
  /// That needs a host layout that can type every character of the action.
  @internal
  bool typesOnHost(KeyboardAction action) => _hostTextInputs(action) != null;

  /// The device inputs of [action] that need this controller's sensors.
  List<_DeviceInput>? _explicitDeviceInputsFor(KeyboardAction action) {
    if (action is TouchpadClickAction) {
      return [_TouchpadClickInput(_sensorEngines)];
    }
    if (action is MouseButtonAction && action.button == MouseButton.middle) {
      return [_PointingStickMiddleInput(_sensorEngines)];
    }
    return _explicitDeviceInputs(action);
  }

  static List<_DeviceInput>? _explicitDeviceInputs(KeyboardAction action) =>
      switch (action) {
        KeyAction(:final key) => [_KeyInput(key)],
        KeyChordAction(:final keys) when keys.isNotEmpty => [_ChordInput(keys)],
        MouseButtonAction(:final button) => [_MouseButtonInput(button)],
        GamepadButtonAction(:final button) => [_GamepadButtonInput(button)],
        GamepadDPadAction(:final direction) => [_DPadInput(direction)],
        _ => null,
      };

  /// The fixed table from structural actions to device keys.
  ///
  /// The Ctrl chords assume a Windows or Linux host, where Ctrl is the
  /// shortcut modifier.
  static List<_DeviceInput>? _structuralInputsFor(KeyboardAction action) {
    return switch (action) {
      EnterAction() => [const _KeyInput(PhysicalKeyboardKey.enter)],
      BackspaceAction() => [const _KeyInput(PhysicalKeyboardKey.backspace)],
      DeleteWordAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.backspace,
        ]),
      ],
      TabAction() => [const _KeyInput(PhysicalKeyboardKey.tab)],
      SpaceAction() => [const _KeyInput(PhysicalKeyboardKey.space)],
      ArrowLeftAction() => [const _KeyInput(PhysicalKeyboardKey.arrowLeft)],
      ArrowRightAction() => [const _KeyInput(PhysicalKeyboardKey.arrowRight)],
      ArrowUpAction() => [const _KeyInput(PhysicalKeyboardKey.arrowUp)],
      ArrowDownAction() => [const _KeyInput(PhysicalKeyboardKey.arrowDown)],
      HomeAction() => [const _KeyInput(PhysicalKeyboardKey.home)],
      EndAction() => [const _KeyInput(PhysicalKeyboardKey.end)],
      PageUpAction() => [const _KeyInput(PhysicalKeyboardKey.pageUp)],
      PageDownAction() => [const _KeyInput(PhysicalKeyboardKey.pageDown)],
      CapsLockAction() => [const _KeyInput(PhysicalKeyboardKey.capsLock)],
      ShiftAction() => [const _KeyInput(PhysicalKeyboardKey.shiftLeft)],
      ModifierAction(:final type) => [
        _KeyInput(switch (type) {
          ModifierType.ctrl => PhysicalKeyboardKey.controlLeft,
          ModifierType.alt => PhysicalKeyboardKey.altLeft,
          ModifierType.meta => PhysicalKeyboardKey.metaLeft,
          ModifierType.shift => PhysicalKeyboardKey.shiftLeft,
        }),
      ],
      SelectAllAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyA,
        ]),
      ],
      UndoAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyZ,
        ]),
      ],
      RedoAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyY,
        ]),
      ],
      CutAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyX,
        ]),
      ],
      CopyAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyC,
        ]),
      ],
      PasteAction() => [
        const _ChordInput([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyV,
        ]),
      ],
      _ => null,
    };
  }

  bool _isDeviceCapable(KeyboardAction action) {
    if (action is TouchpadClickAction) return true;
    if (_explicitDeviceInputs(action) != null) return true;
    switch (action) {
      case HoldTapAction(:final tap, :final hold):
        return _isDeviceCapable(tap) || _isDeviceCapable(hold);
      case MacroSequenceAction(:final actions):
        if (_output != KeyboardOutput.textInput &&
            actions.any(_isDeviceCapable)) {
          return true;
        }
        return actions.any(_isExplicitDeviceAction);
      default:
        return _output != KeyboardOutput.textInput &&
            (_structuralInputsFor(action) != null ||
                _hostTextInputs(action) != null);
    }
  }

  static bool _isExplicitDeviceAction(KeyboardAction action) =>
      action is KeyAction ||
      action is KeyChordAction ||
      action is MouseButtonAction ||
      action is GamepadButtonAction ||
      action is GamepadDPadAction ||
      action is TouchpadClickAction;

  void _warnIfDropped(KeyboardAction action) {
    if (_output != KeyboardOutput.emulatedDevices) return;
    final hasLayout = _devices?.keyboard.config.hostLayout != null;
    final reason = switch (action) {
      CharacterAction(:final value) || MacroAction(:final value) =>
        hasLayout
            ? 'the host layout cannot type "$value"'
            : 'characters need EmulatedKeyboardConfig.hostLayout',
      MultiTapAction(:final characters) =>
        hasLayout
            ? 'the host layout cannot type '
                  '"${characters.isEmpty ? '' : characters.last}"'
            : 'characters need EmulatedKeyboardConfig.hostLayout',
      DismissKeyboardAction() => 'it has no device meaning',
      ClearAction() => 'it has no device meaning',
      OpenPanelAction() => 'it has no device meaning',
      ClosePanelAction() => 'it has no device meaning',
      _ => null,
    };
    if (reason == null) return;
    debugPrint(
      'LayeredKeyboard: dropped ${action.runtimeType} from device output: '
      '$reason.',
    );
  }

  /// Validates that every binding's device actions have their device.
  static void _validateDeviceActions(
    KeyboardKeymap keymap,
    EmulatedDevices? devices,
  ) {
    void validate(KeyboardAction action) {
      switch (action) {
        case HoldTapAction(:final tap, :final hold):
          validate(tap);
          validate(hold);
        case MacroSequenceAction(:final actions):
          actions.forEach(validate);
        case KeyAction(:final key):
          EmulatedDevices.validateKey(key);
        case KeyChordAction(:final keys):
          if (keys.isEmpty) {
            throw ArgumentError.value(
              keys,
              'KeyboardAction.keyChord',
              'needs at least one key',
            );
          }
          keys.forEach(EmulatedDevices.validateKey);
        case MouseButtonAction():
          if (devices?.mouse == null) {
            throw StateError(
              'KeyboardAction.mouseButton needs a mouse. '
              'Pass an EmulatedMouseConfig to EmulatedDevices.',
            );
          }
        case GamepadButtonAction():
        case GamepadDPadAction():
          if (devices?.gamepad == null) {
            throw StateError(
              '${action.runtimeType} needs a gamepad. '
              'Pass an EmulatedGamepadConfig to EmulatedDevices.',
            );
          }
        case TouchpadClickAction():
          if (devices?.touchpad == null && devices?.mouse == null) {
            throw StateError(
              'KeyboardAction.touchpadClick needs a touchpad, or a mouse to '
              'click. Pass an EmulatedTouchpadConfig or an '
              'EmulatedMouseConfig to EmulatedDevices.',
            );
          }
        case MultiTapAction():
          // Text, like a character key: it needs no device of its own.
          break;
        default:
          break;
      }
    }

    for (final layer in keymap.layers.values) {
      for (final binding in layer.bindings.values) {
        validate(binding.action);
        final shifted = binding.shiftedAction;
        if (shifted != null) validate(shifted);
        for (final alternate in binding.alternates) {
          validate(alternate.action);
        }
      }
      for (final binding in layer.sensorBindings.values) {
        binding.actions.forEach(validate);
      }
    }
  }

  /// Validates that every sensor binding has the device it drives.
  ///
  /// Bindings name devices like keys do, so one that moves a gamepad axis needs
  /// a gamepad with that axis, and one that scrolls needs a mouse with the
  /// wheel it turns.
  static void _validateDeviceSensors(
    KeyboardKeymap keymap,
    EmulatedDevices? devices,
  ) {
    void requireDevice(bool hasDevice, String what, String device) {
      if (hasDevice) return;
      throw StateError(
        '$what needs a ${device.toLowerCase()}. '
        'Pass an Emulated${device}Config to EmulatedDevices.',
      );
    }

    void requireAxis(AuxiliaryAxis? axis, String what) {
      if (axis == null) return;
      requireDevice(devices?.gamepad != null, what, 'Gamepad');
      if (!devices!.gamepad!.config.auxiliaryAxes.containsKey(axis)) {
        throw StateError(
          '$what needs the ${axis.name} auxiliary axis. '
          'Declare it in EmulatedGamepadConfig.auxiliaryAxes.',
        );
      }
    }

    void validate(String what, KeyboardSensor? sensor, SensorBinding binding) {
      final hasMouse = devices?.mouse != null;
      final hasTouchpad = devices?.touchpad != null;
      switch (binding) {
        case LeftStickMotionBinding() ||
            RightStickMotionBinding() ||
            LeftTriggerMotionBinding() ||
            RightTriggerMotionBinding():
          requireDevice(devices?.gamepad != null, what, 'Gamepad');
        case AxesMotionBinding(:final x, :final y):
          requireAxis(x, what);
          requireAxis(y, what);
        case AxisMotionBinding(:final axis):
          requireAxis(axis, what);
        case MouseMotionBinding():
          requireDevice(hasMouse, what, 'Mouse');
        case ScrollMotionBinding():
          requireDevice(hasMouse, what, 'Mouse');
          if (sensor is WheelSensor &&
              sensor.axis == Axis.horizontal &&
              !devices!.mouse!.config.hasHorizontalWheel) {
            throw StateError(
              '$what scrolls sideways, which needs a mouse with a horizontal '
              'wheel. Pass EmulatedMouseConfig(hasHorizontalWheel: true).',
            );
          }
        case TouchpadBinding(motion: TouchpadMotion.multiTouch):
          requireDevice(hasTouchpad, what, 'Touchpad');
        // Another layer may say that the fingers go to the touchpad.
        case TouchpadBinding(motion: null):
          requireDevice(hasMouse || hasTouchpad, what, 'Mouse');
        case TouchpadBinding():
          requireDevice(hasMouse, what, 'Mouse');
        case StepBinding() ||
            DirectionBinding() ||
            RadialMenuBinding() ||
            NoSensorBinding():
          break;
      }
    }

    for (final layer in keymap.layers.values) {
      for (final MapEntry(key: id, value: binding)
          in layer.sensorBindings.entries) {
        validate(
          'Sensor "$id" on layer "${layer.name}"',
          keymap.sensors[id],
          binding,
        );
      }
    }
  }

  /// The layers being shown. Assigning another keymap resets layers, panels,
  /// Shift, modifiers and focus.
  KeyboardKeymap get keymap => _keymap;

  set keymap(KeyboardKeymap value) {
    value.validate();
    _validateDeviceActions(value, _devices);
    _validateDeviceSensors(value, _devices);
    _keymap = value;
    _baseLayerName = value.defaultLayerName;
    _toggledLayers.clear();
    _stickyLayer = null;
    _momentaryStack.clear();
    _heldModifiers.clear();
    // A panel belongs to the keyboard it was opened on: another keymap may not
    // have the layers or keys it was built for, so it closes instead of
    // silently staying open.
    _panelStack.clear();
    _clearPanelRedirect();
    _isShifted = false;
    _isCapsLocked = false;
    _shiftFromModifierAction = false;
    _activeModifiers.clear();
    for (final timer in _oneShotTimers.values) {
      timer.cancel();
    }
    _oneShotTimers.clear();
    _oneShotArmed.clear();
    _oneShotLatched.clear();
    _oneShotTapCounts.clear();
    _oneShotLastTap.clear();
    _oneShotPressTimes.clear();
    _lastShiftTapTime = null;
    _hostShiftPressTime = null;
    _shiftLongPressFired = false;
    _shiftLongPressTimer?.cancel();
    _shiftLongPressTimer = null;
    _focusedKey = null;
    _invalidateLayerCache();
    notifyListeners();
  }

  /// The top layer, with its transparent keys (`&trans`) filled in from the
  /// layers below.
  ///
  /// A transparent key falls through to the same id lower in the stack: its
  /// own [KeyBinding.id], or its slot id when it has none. A slot with no
  /// binding is left out, so it is empty space. What the sensors do is in
  /// [sensorBinding].
  KeyboardLayer get currentLayer {
    final cached = _cachedResolvedLayer;
    if (cached != null) return cached;

    final layers = activeLayerNames;
    final topName = layers.last;
    final topLayer = _keymap.layerFor(topName);
    final layout = _keymap.layoutFor(topLayer.layoutId);

    final hasTransparentKey = topLayer.bindings.values.any(
      (k) => k.action is TransparentAction,
    );
    if (!hasTransparentKey) {
      _cachedResolvedLayer = topLayer;
      return topLayer;
    }

    final resolvedBindings = <KeyId, KeyBinding>{};
    if (layout != null) {
      for (final slotId in layout.keyIds) {
        final binding = topLayer.bindings[slotId];
        if (binding == null) continue;
        resolvedBindings[slotId] = binding.action is TransparentAction
            ? _resolveTransparentSlot(layers, slotId, binding)
            : binding;
      }
    } else {
      resolvedBindings.addAll(topLayer.bindings);
    }

    final layer = KeyboardLayer(
      name: topLayer.name,
      layoutId: topLayer.layoutId,
      bindings: Map<KeyId, KeyBinding>.unmodifiable(resolvedBindings),
      sensorBindings: topLayer.sensorBindings,
    );
    _cachedResolvedLayer = layer;
    return layer;
  }

  KeyBinding _resolveTransparentSlot(
    List<String> layers,
    KeyId slotId,
    KeyBinding topBinding,
  ) {
    // A key with an id is found by id, so layers may arrange their keys
    // differently.
    var id = topBinding.id;
    for (var i = layers.length - 2; i >= 0; i--) {
      final lower = _keymap.layers[layers[i]];
      if (lower == null) continue;
      final candidate = id == null
          ? lower.bindings[slotId]
          : _keyWithId(lower, id);
      if (candidate == null) continue;
      if (candidate.action is TransparentAction) {
        // A lower layer may redirect this slot to another id.
        if (id == null && candidate.id != null) id = candidate.id;
        continue;
      }
      return candidate;
    }
    return const KeyBinding.noop();
  }

  /// The first real key of [layer] with [id], in reading order. Transparent
  /// keys are skipped, so a match never hides a real key further along the
  /// layer.
  KeyBinding? _keyWithId(KeyboardLayer layer, KeyId id) {
    final layout = _keymap.layoutFor(layer.layoutId);
    if (layout == null) return null;
    for (final slotId in layout.keyIds) {
      final key = layer.bindings[slotId];
      if (key != null && key.id == id && key.action is! TransparentAction) {
        return key;
      }
    }
    return null;
  }

  /// Makes [layerName] the base layer and clears toggled and sticky layers,
  /// like a `&to` key.
  void switchLayer(String layerName) {
    if (!_keymap.layers.containsKey(layerName)) return;
    if (layerName == _baseLayerName &&
        _toggledLayers.isEmpty &&
        _stickyLayer == null) {
      return;
    }
    _baseLayerName = layerName;
    _toggledLayers.clear();
    _stickyLayer = null;
    _invalidateLayerCache();
    notifyListeners();
  }

  KeyBinding? _focusedKey;

  /// The key that has focus under remote or D-pad navigation.
  KeyBinding? get focusedKey => _focusedKey;

  set focusedKey(KeyBinding? value) {
    if (identical(_focusedKey, value)) return;
    _focusedKey = value;
    notifyListeners();
  }

  /// Moves focus from [previous] to [next] during a build, without notifying.
  @internal
  void replaceFocusedKey(KeyBinding previous, KeyBinding? next) {
    if (!identical(_focusedKey, previous)) return;
    _focusedKey = next;
  }

  int _dimmedPopupCount = 0;

  /// Whether an alternates popup is open that calls for dimming the keyboard.
  bool get shouldDim => _dimmedPopupCount > 0;

  /// Counts a popup that dims the keyboard.
  @internal
  void incrementDimmedPopupCount() {
    _dimmedPopupCount++;
    if (_dimmedPopupCount == 1) notifyListeners();
  }

  /// Uncounts a popup that dimmed the keyboard.
  @internal
  void decrementDimmedPopupCount() {
    if (_disposed) return;
    _dimmedPopupCount--;
    if (_dimmedPopupCount < 0) _dimmedPopupCount = 0;
    if (_dimmedPopupCount == 0) notifyListeners();
  }
}

/// The keys that are down, counted, as a read-only listenable.
///
/// It is not a `ValueNotifier` so callers cannot set the value. Each press
/// counts, so a key held twice is removed once per release.
class _PressedKeys extends ChangeNotifier
    implements ValueListenable<Set<KeyBinding>> {
  final Map<KeyBinding, int> _counts = Map<KeyBinding, int>.identity();
  Set<KeyBinding>? _value;

  @override
  Set<KeyBinding> get value => _value ??= UnmodifiableSetView(
    Set<KeyBinding>.identity()..addAll(_counts.keys),
  );

  /// Adds one press of [key].
  void press(KeyBinding key) {
    final count = _counts[key] ?? 0;
    _counts[key] = count + 1;
    if (count == 0) {
      _value = null;
      notifyListeners();
    }
  }

  /// Removes one press of [key], if there is one.
  void release(KeyBinding key) {
    final count = _counts[key];
    if (count == null) return;
    if (count > 1) {
      _counts[key] = count - 1;
      return;
    }
    _counts.remove(key);
    _value = null;
    notifyListeners();
  }

  /// Empties the set without telling listeners, for the controller's dispose.
  void clearForDispose() {
    _counts.clear();
    _value = null;
  }
}

/// One device input of a press, released exactly as it was sent.
abstract interface class _DeviceInput {
  void press(EmulatedDevices devices, EmulatedInputSource source);

  void release(EmulatedDevices devices, EmulatedInputSource source);
}

final class _KeyInput implements _DeviceInput {
  const _KeyInput(this.key);

  final PhysicalKeyboardKey key;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) =>
      source.pressKey(key);

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) =>
      source.releaseKey(key);
}

/// One character of text, typed as the host key that types it.
final class _TextInput implements _DeviceInput {
  const _TextInput(this.stroke);

  final HostKeyStroke stroke;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) {
    if (stroke.isShifted) source.pressKey(PhysicalKeyboardKey.shiftLeft);
    source.pressKey(stroke.key);
  }

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) {
    source.releaseKey(stroke.key);
    if (stroke.isShifted) source.releaseKey(PhysicalKeyboardKey.shiftLeft);
  }
}

final class _ChordInput implements _DeviceInput {
  const _ChordInput(this.keys);

  final List<PhysicalKeyboardKey> keys;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) {
    for (final key in keys) {
      source.pressKey(key);
    }
  }

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) {
    for (final key in keys.reversed) {
      source.releaseKey(key);
    }
  }
}

final class _MouseButtonInput implements _DeviceInput {
  const _MouseButtonInput(this.button);

  final MouseButton button;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) =>
      source.pressMouseButton(button);

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) =>
      source.releaseMouseButton(button);
}

final class _GamepadButtonInput implements _DeviceInput {
  const _GamepadButtonInput(this.button);

  final GamepadButton button;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) =>
      source.pressGamepadButton(button);

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) =>
      source.releaseGamepadButton(button);
}

final class _DPadInput implements _DeviceInput {
  const _DPadInput(this.direction);

  final DPadDirection direction;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) =>
      source.pressDPad(direction);

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) =>
      source.releaseDPad(direction);
}

/// The touchpad button, or the button of the touchpad on the keyboard.
///
/// With a [TouchpadSensor] in the current layout its engine decides: a left
/// mouse click, a right one in the clickpad zone, or the touchpad button for
/// multi-touch. It records exactly what it pressed, so the release is the same
/// even if the finger or the layer changed meanwhile.
final class _TouchpadClickInput implements _DeviceInput {
  _TouchpadClickInput(this._engines);

  final SensorEngineHost _engines;

  TouchpadEngine? _engine;
  MouseButton? _fallbackButton;
  bool _fallbackTouchpad = false;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) {
    final engine = _engines.touchpadEngine;
    if (engine != null && engine.pressClick()) {
      _engine = engine;
      return;
    }
    if (devices.touchpad != null) {
      source.setTouchpadButton(true);
      _fallbackTouchpad = true;
    } else {
      source.pressMouseButton(MouseButton.left);
      _fallbackButton = MouseButton.left;
    }
  }

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) {
    final engine = _engine;
    if (engine != null) {
      _engine = null;
      engine.releaseClick();
      return;
    }
    if (_fallbackTouchpad) {
      _fallbackTouchpad = false;
      source.setTouchpadButton(false);
      return;
    }
    final button = _fallbackButton;
    if (button == null) return;
    _fallbackButton = null;
    source.releaseMouseButton(button);
  }
}

/// The middle button, or the pointing stick's on-device scrolling.
///
/// With a [PointingStickSensor] that moves the mouse and scrolls with the middle
/// button on the device, its engine takes the press: it turns stick motion into
/// wheel detents and sends a middle click on release when nothing moved.
/// Otherwise the plain middle button goes to the host, which may do its own
/// on-button scrolling.
final class _PointingStickMiddleInput implements _DeviceInput {
  _PointingStickMiddleInput(this._engines);

  final SensorEngineHost _engines;

  PointingStickEngine? _engine;
  bool _isHeld = false;

  @override
  void press(EmulatedDevices devices, EmulatedInputSource source) {
    final engine = _engines.pointingStickEngine;
    if (engine != null && engine.pressMiddle()) {
      _engine = engine;
      _isHeld = true;
      return;
    }
    source.pressMouseButton(MouseButton.middle);
    _isHeld = true;
  }

  @override
  void release(EmulatedDevices devices, EmulatedInputSource source) {
    if (!_isHeld) return;
    _isHeld = false;
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      engine.releaseMiddle();
      return;
    }
    source.releaseMouseButton(MouseButton.middle);
  }
}

/// The device inputs of one press, in the order they went down.
final class _DeviceHold {
  _DeviceHold(this.inputs);

  final List<_DeviceInput> inputs;

  void press(EmulatedDevices devices, EmulatedInputSource source) {
    for (final input in inputs) {
      input.press(devices, source);
    }
  }

  void release(EmulatedDevices devices, EmulatedInputSource source) {
    for (final input in inputs.reversed) {
      input.release(devices, source);
    }
  }
}
