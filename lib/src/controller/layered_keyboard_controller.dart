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
import '../gestures/region_engines/pointing_stick_engine.dart';
import '../gestures/region_engines/region_engine_host.dart';
import '../gestures/region_engines/value_engine.dart';
import '../gestures/region_engines/touchpad_engine.dart';
import '../input/text_target.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_region.dart';
import '../models/keyboard_repeat_config.dart';
import '../models/layered_keyboard_event.dart';
import '../models/region_event.dart';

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
    _validateDeviceRegions(keymap, devices);
    _deviceSource = devices?.attach();
    devices?.keyboard.state.addListener(_onHostLedsChanged);
    _regionEngines = RegionEngineHost(this);
    if (onKeyEvent != null) {
      addKeyEventListener(onKeyEvent);
    }
  }

  /// The region engines of this controller, keyed by region id.
  ///
  /// They are created as soon as an active layer binds a region, so a region
  /// works without any device attached.
  late final RegionEngineHost _regionEngines;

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
  bool _isDeviceTapHeld = false;

  KeyboardKeymap _keymap;

  String _baseLayerName;
  final Set<String> _toggledLayers = {};
  String? _stickyLayer;
  final List<KeyBinding> _momentaryStack = [];
  final Map<KeyBinding, ModifierType> _heldModifiers = {};

  /// The open panels, bottom to top. Panels are not layers: they leave the
  /// layer stack alone.
  final List<String> _panelStack = [];

  /// The panel that redirected key events, and where it sent them.
  String? _redirectedPanelId;
  TextTarget? _redirectedTextTarget;

  bool _isShifted = false;
  bool _isShiftAutomatic = false;
  bool _isCapsLocked = false;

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

  final Map<String, double> _regionValues = {};
  final List<ValueChanged<RegionEvent>> _regionEventListeners = [];

  List<String>? _cachedActiveLayers;
  KeyboardLayer? _cachedResolvedLayer;

  void _invalidateLayerCache() {
    _cachedActiveLayers = null;
    _cachedResolvedLayer = null;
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

  /// Calls [listener] for what the regions do, such as a pinch on a touchpad.
  ///
  /// The regions act on the emulated devices with or without a listener. It is
  /// for an app that wants the exact values. Does nothing after [dispose].
  void addRegionEventListener(ValueChanged<RegionEvent> listener) {
    if (_disposed) return;
    _regionEventListeners.add(listener);
  }

  /// Stops calling [listener].
  void removeRegionEventListener(ValueChanged<RegionEvent> listener) {
    _regionEventListeners.remove(listener);
  }

  /// Reports [event] to the region event listeners.
  @internal
  void emitRegionEvent(RegionEvent event) {
    if (_disposed) return;
    for (final listener in List.of(_regionEventListeners)) {
      listener(event);
    }
  }

  /// The value of the knob or slider [regionId] from 0 to 1, or null when no
  /// active layer has one by that id.
  ///
  /// The value belongs to the id: every layer that binds the id to a
  /// `ValueRegion` shows the same one, and it is kept while another layer is
  /// shown.
  double? regionValue(String regionId) =>
      switch (currentLayer.regions[regionId]) {
        ValueRegion(:final initialValue) =>
          _regionValues[regionId] ?? initialValue,
        _ => null,
      };

  /// Moves the knob or slider [regionId] to [value], clamped from 0 to 1.
  ///
  /// It moves the region's axis, but runs no step action and reports no event,
  /// so an app can show a value that changed elsewhere. Does nothing after
  /// [dispose].
  void setRegionValue(String regionId, double value) {
    if (_disposed) return;
    if (value.isNaN) {
      throw ArgumentError.value(value, 'value', 'must be a number');
    }
    _regionValues[regionId] = value.clamp(0.0, 1.0);
    final engine = _regionEngines.engineFor(regionId);
    if (engine is ValueEngine) engine.handleValueSet();
  }

  /// The value that was set for [regionId], or null before the first change.
  @internal
  double? storedRegionValue(String regionId) => _regionValues[regionId];

  /// Keeps the [value] a finger gave [regionId].
  @internal
  void storeRegionValue(String regionId, double value) =>
      _regionValues[regionId] = value;

  /// The long-lived engines of the regions, keyed by region id.
  ///
  /// The keyboard's region widgets route their pointers here, and this
  /// controller owns their lifetime.
  @internal
  RegionEngineHost get regionEngines => _regionEngines;

  /// Releases every device output held by the keyboard, keys and regions.
  ///
  /// The keyboard calls it when the app is paused or hidden, so nothing stays
  /// down on the other side of the emulated connection.
  @internal
  void releaseAllDevices() {
    _waitingDeviceTaps.clear();
    _regionEngines.releaseAll();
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
    _regionEngines.dispose();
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
    _keyEventListeners.clear();
    _regionEventListeners.clear();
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
  /// the panel that was on top.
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

  bool _pushPanel(String panelId) {
    if (_panelStack.isNotEmpty && _panelStack.last == panelId) return false;
    _panelStack.add(panelId);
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
  }

  static bool _keepsStickyLayer(KeyboardAction action) =>
      action is ShiftAction ||
      action is CapsLockAction ||
      action is ModifierAction ||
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
      case MacroAction():
      case MacroSequenceAction():
        break;
      case ShiftAction():
        _shiftFromModifierAction = false;
        // Emulated output holds the device's Shift: Caps Lock timing and
        // double-tap belong to the host, not the on-screen key.
        if (_output == KeyboardOutput.emulatedDevices) break;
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
        effectiveAction is MacroAction ||
        effectiveAction is MacroSequenceAction;
    final keepStickyShift = _latchModifiers && preEmitShiftFromModifier;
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
      _activeModifiers.removeAll(preEmitModifiers);
    }

    // Auto-pop one-shot sticky layer after a real key action (only if the
    // listener didn't explicitly switch sticky layers during dispatch).
    if (preEmitStickyLayer != null &&
        _stickyLayer == preEmitStickyLayer &&
        !_keepsStickyLayer(effectiveAction)) {
      _stickyLayer = null;
      _invalidateLayerCache();
    }

    if (_returnToDefaultLayerOnSpace &&
        effectiveAction is SpaceAction &&
        _momentaryStack.isEmpty) {
      if (_baseLayerName != _keymap.defaultLayerName ||
          _toggledLayers.isNotEmpty ||
          _stickyLayer != null) {
        _baseLayerName = _keymap.defaultLayerName;
        _toggledLayers.clear();
        _stickyLayer = null;
        _invalidateLayerCache();
      }
    }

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
        case ModifierAction(:final type):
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
      case ModifierAction(:final type):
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
        _isCapsLocked = true;
        _isShifted = false;
        _shiftFromModifierAction = false;
        _syncShiftModifier();
        notifyListeners();
      });
    }

    _pressDevicePart(key, action);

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

    _releaseLastDeviceHold(key);

    _emitEvent(LayeredKeyboardEventType.keyUp, key);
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

  /// Whether [action] is a device action, explicit or mapped by the output.
  @internal
  bool isDeviceAction(KeyboardAction action) => _isDeviceCapable(action);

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
    if (action is HoldTapAction) {
      if (_isDeviceCapable(action.tap)) {
        tapDeviceAction(action.tap);
      } else {
        tapKey(key);
      }
      return;
    }
    if (action is MacroSequenceAction) {
      _playMacroSequence(action.actions);
      return;
    }
    pressKey(key);
    _scheduleDevice(minimumTapDuration, () => releaseKey(key));
  }

  /// Sends one tap of [action] through the devices.
  ///
  /// A chord holds all its keys for [minimumTapDuration]. A macro sequence
  /// plays one step after another.
  @internal
  void tapDeviceAction(KeyboardAction action) {
    if (_disposed) return;
    if (action is MacroSequenceAction) {
      _playMacroSequence(action.actions);
      return;
    }
    final inputs = _deviceInputsFor(action);
    if (inputs != null && inputs.isNotEmpty) {
      _tapDeviceInputs(inputs);
    } else {
      _warnIfDropped(action);
    }
  }

  /// Taps [key] once the way the output wants, for regions that tap actions.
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
    if (isDevice) tapDeviceAction(tap);
    final typesText =
        _output == KeyboardOutput.both && !_isExplicitDeviceAction(tap);
    if (!isDevice || typesText) tapKey(key);
  }

  void _pressDevicePart(KeyBinding key, KeyboardAction action) {
    // A hold-tap decides on its timer: nothing is sent on down.
    if (action is HoldTapAction) return;
    if (action is MacroSequenceAction) {
      if (_isDeviceCapable(action)) _playMacroSequence(action.actions);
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

  List<List<_DeviceInput>> _deviceMacroSteps(List<KeyboardAction> actions) {
    final steps = <List<_DeviceInput>>[];
    for (final action in actions) {
      if (action is MacroSequenceAction) {
        steps.addAll(_deviceMacroSteps(action.actions));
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

  void _runMacroStep(List<List<_DeviceInput>> steps, int index) {
    if (_disposed || index >= steps.length) return;
    final devices = _devices;
    final source = _deviceSource;
    if (devices == null || source == null) return;
    final hold = _DeviceHold(steps[index])..press(devices, source);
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
    _warnIfDropped(action);
    if (action is MacroSequenceAction) {
      // A held macro already played on its press, so a tap of the same held
      // key must not play it twice.
      if (!_pressedKeys.value.contains(key)) {
        _playMacroSequence(action.actions);
      }
      return;
    }
    final inputs = _explicitDeviceInputsFor(action);
    if (inputs != null && inputs.isNotEmpty) _tapDeviceInputs(inputs);
  }

  List<_DeviceInput>? _deviceInputsFor(KeyboardAction action) {
    final explicit = _explicitDeviceInputsFor(action);
    if (explicit != null) return explicit;
    if (_output == KeyboardOutput.textInput) return null;
    return _structuralInputsFor(action);
  }

  /// The device inputs of [action] that need this controller's regions.
  List<_DeviceInput>? _explicitDeviceInputsFor(KeyboardAction action) {
    if (action is TouchpadClickAction) {
      return [_TouchpadClickInput(_regionEngines)];
    }
    if (action is MouseButtonAction && action.button == MouseButton.middle) {
      return [_PointingStickMiddleInput(_regionEngines)];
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
            _structuralInputsFor(action) != null;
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
    final reason = switch (action) {
      CharacterAction() =>
        'characters need a text output until a layout bridge exists',
      MacroAction() => 'text macros need a text output',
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
      for (final region in layer.regions.values) {
        switch (region) {
          case DPadRegion(:final centerAction?):
            validate(centerAction);
          case WheelRegion(
            output: ActionsWheelOutput(:final increase, :final decrease),
          ):
            validate(increase);
            validate(decrease);
          case RotaryEncoderRegion(:final output, :final pressAction):
            if (output case ActionsWheelOutput(
              :final increase,
              :final decrease,
            )) {
              validate(increase);
              validate(decrease);
            }
            if (pressAction != null) validate(pressAction);
          case ValueRegion(
            output: ActionsValueOutput(:final increase, :final decrease),
          ):
            validate(increase);
            validate(decrease);
          case RadialMenuRegion(:final items):
            for (final item in items) {
              validate(item.action);
            }
          case TouchpadRegion(
            mode: MouseTouchpadMode(:final swipes, :final gestures),
          ):
            swipes.actions.forEach(validate);
            gestures.actions.forEach(validate);
          default:
            break;
        }
      }
    }
  }

  /// Validates that every region's device output has its device.
  ///
  /// Regions name devices like keys do, so a stick that moves a gamepad axis,
  /// a hat output or a trigger needs a gamepad, an auxiliary axis must be
  /// declared, and a scrolling wheel needs a mouse with the wheel it turns.
  static void _validateDeviceRegions(
    KeyboardKeymap keymap,
    EmulatedDevices? devices,
  ) {
    void requireGamepad(KeyboardRegion region) {
      if (devices?.gamepad == null) {
        throw StateError(
          '${region.runtimeType} needs a gamepad. '
          'Pass an EmulatedGamepadConfig to EmulatedDevices.',
        );
      }
    }

    void requireAxis(AuxiliaryAxis axis, KeyboardRegion region) {
      requireGamepad(region);
      if (!devices!.gamepad!.config.auxiliaryAxes.containsKey(axis)) {
        throw StateError(
          '${region.runtimeType} needs the ${axis.name} auxiliary axis. '
          'Declare it in EmulatedGamepadConfig.auxiliaryAxes.',
        );
      }
    }

    void requireMouse(KeyboardRegion region, [String what = '']) {
      if (devices?.mouse == null) {
        throw StateError(
          '${region.runtimeType}$what needs a mouse. '
          'Pass an EmulatedMouseConfig to EmulatedDevices.',
        );
      }
    }

    for (final layer in keymap.layers.values) {
      for (final region in layer.regions.values) {
        switch (region) {
          case JoystickRegion(:final output):
            switch (output) {
              case LeftStickOutput() || RightStickOutput() || HatStickOutput():
                requireGamepad(region);
              case AxesStickOutput(:final x, :final y):
                requireGamepad(region);
                if (x != null) requireAxis(x, region);
                if (y != null) requireAxis(y, region);
              case ArrowsStickOutput():
                break;
            }
          case DPadRegion(:final output):
            if (output is HatDPadOutput) requireGamepad(region);
          case TriggerRegion(:final target, :final digitalButton):
            switch (target) {
              case LeftTriggerTarget() || RightTriggerTarget():
                requireGamepad(region);
              case AxisTriggerTarget(:final axis):
                requireAxis(axis, region);
            }
            if (digitalButton != null) requireGamepad(region);
          case WheelRegion(:final axis, :final output):
            if (output is ScrollWheelOutput) {
              requireMouse(region, ' with WheelOutput.scroll');
              if (axis == Axis.horizontal &&
                  !devices!.mouse!.config.hasHorizontalWheel) {
                throw StateError(
                  '${region.runtimeType} with WheelOutput.scroll on the '
                  'horizontal axis needs a mouse with a horizontal wheel. '
                  'Pass EmulatedMouseConfig(hasHorizontalWheel: true).',
                );
              }
            }
          case RotaryEncoderRegion(:final output):
            if (output is ScrollWheelOutput) {
              requireMouse(region, ' with WheelOutput.scroll');
            }
          case ValueRegion(:final output):
            if (output case AxisValueOutput(:final axis)) {
              requireAxis(axis, region);
            }
          case TouchpadRegion(:final mode):
            switch (mode) {
              case MouseTouchpadMode() || ScrollTouchpadMode():
                requireMouse(region);
              case MultiTouchTouchpadMode():
                if (devices?.touchpad == null) {
                  throw StateError(
                    '${region.runtimeType} in multi-touch mode needs a '
                    'touchpad. Pass an EmulatedTouchpadConfig to '
                    'EmulatedDevices.',
                  );
                }
            }
          case PointingStickRegion(:final output):
            if (output is MousePointingStickOutput) requireMouse(region);
          case RadialMenuRegion() || TransparentRegion():
            break;
        }
      }
    }
  }

  /// The layers being shown. Assigning another keymap resets layers, panels,
  /// Shift, modifiers and focus.
  KeyboardKeymap get keymap => _keymap;

  set keymap(KeyboardKeymap value) {
    value.validate();
    _validateDeviceActions(value, _devices);
    _validateDeviceRegions(value, _devices);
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
    _lastShiftTapTime = null;
    _shiftLongPressFired = false;
    _shiftLongPressTimer?.cancel();
    _shiftLongPressTimer = null;
    _focusedKey = null;
    _invalidateLayerCache();
    notifyListeners();
  }

  /// The top layer, with its transparent keys (`&trans`) and regions filled
  /// in from the layers below.
  ///
  /// A transparent key falls through to the same id lower in the stack: its
  /// own [KeyBinding.id], or its slot id when it has none. A slot with no
  /// binding is left out, so it is empty space. A transparent region falls
  /// through to the same region id lower in the stack, and is left out when
  /// no lower layer binds it.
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
    final hasTransparentRegion = topLayer.regions.values.any(
      (region) => region is TransparentRegion,
    );
    if (!hasTransparentKey && !hasTransparentRegion) {
      _cachedResolvedLayer = topLayer;
      return topLayer;
    }

    final resolvedBindings = <KeyId, KeyBinding>{};
    if (hasTransparentKey && layout != null) {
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

    final resolvedRegions = <String, KeyboardRegion>{};
    for (final entry in topLayer.regions.entries) {
      if (entry.value is! TransparentRegion) {
        resolvedRegions[entry.key] = entry.value;
        continue;
      }
      final resolved = _resolveTransparentRegion(layers, entry.key);
      if (resolved != null) resolvedRegions[entry.key] = resolved;
    }

    final layer = KeyboardLayer(
      name: topLayer.name,
      layoutId: topLayer.layoutId,
      bindings: Map<KeyId, KeyBinding>.unmodifiable(resolvedBindings),
      regions: Map<String, KeyboardRegion>.unmodifiable(resolvedRegions),
    );
    _cachedResolvedLayer = layer;
    return layer;
  }

  /// The binding a transparent region of [regionId] falls through to.
  ///
  /// The highest lower layer that binds the id with something other than a
  /// transparent region wins; null when no lower layer binds it.
  KeyboardRegion? _resolveTransparentRegion(
    List<String> layers,
    String regionId,
  ) {
    for (var i = layers.length - 2; i >= 0; i--) {
      final lower = _keymap.layers[layers[i]];
      if (lower == null) continue;
      final candidate = lower.regions[regionId];
      if (candidate == null || candidate is TransparentRegion) continue;
      return candidate;
    }
    return null;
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

/// The touchpad button, or the button of the bound touchpad region.
///
/// With a [TouchpadRegion] on the current layer the region's engine decides:
/// a left mouse click in mouse mode (right in the clickpad zone), the touchpad
/// button in multi-touch mode, and the old fallback in scroll mode. It records
/// exactly what it pressed, so the release is the same even if the finger or
/// the layer changed meanwhile.
final class _TouchpadClickInput implements _DeviceInput {
  _TouchpadClickInput(this._engines);

  final RegionEngineHost _engines;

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
/// With a [PointingStickRegion] in mouse output that scrolls the middle button
/// on the device, the region's engine takes the press: it turns stick motion
/// into wheel detents and sends a middle click on release when nothing moved.
/// Otherwise the plain middle button goes to the host, which may do its own
/// on-button scrolling.
final class _PointingStickMiddleInput implements _DeviceInput {
  _PointingStickMiddleInput(this._engines);

  final RegionEngineHost _engines;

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
