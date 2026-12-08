import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../input/text_target.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_repeat_config.dart';
import '../models/keyboard_region_event.dart';
import '../models/layered_keyboard_event.dart';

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
  LayeredKeyboardController({
    required KeyboardKeymap keymap,
    ValueChanged<LayeredKeyboardEvent>? onKeyEvent,
    this._latchModifiers = false,
    this._returnToDefaultLayerOnSpace = false,
    this.shiftLongPressDuration = const Duration(milliseconds: 600),
    this.shiftDoubleTapTimeout = const Duration(milliseconds: 300),
    this.tappingTerm = const Duration(milliseconds: 200),
    this.repeatConfig = const KeyboardRepeatConfig(),
    DateTime Function()? clock,
  }) : _keymap = keymap,
       _baseLayerName = keymap.defaultLayerName,
       _clock = clock ?? DateTime.now {
    keymap.validate();
    if (onKeyEvent != null) {
      addKeyEventListener(onKeyEvent);
    }
  }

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

  /// Listeners fired on region interactions.
  final List<ValueChanged<KeyboardRegionEvent>> _regionEventListeners = [];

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

  /// Calls [listener] for every region event until it is removed.
  ///
  /// Region events are touches on a region of the layout, such as a trackpad's
  /// movement, taps and two-finger scrolling. They are separate from key
  /// events: a region types nothing.
  ///
  /// Does nothing after [dispose].
  void addRegionEventListener(ValueChanged<KeyboardRegionEvent> listener) {
    if (_disposed) return;
    _regionEventListeners.add(listener);
  }

  /// Stops calling [listener].
  void removeRegionEventListener(ValueChanged<KeyboardRegionEvent> listener) {
    _regionEventListeners.remove(listener);
  }

  /// Reports [event] to the region event listeners.
  ///
  /// The keyboard's region widgets call this; a host listens instead.
  @internal
  void emitRegionEvent(KeyboardRegionEvent event) {
    if (_disposed) return;
    for (final listener in List.of(_regionEventListeners)) {
      listener(event);
    }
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

  /// Whether Caps Lock is on.
  bool get isCapsLocked => _isCapsLocked;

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
    _pressedKeys
      ..clearForDispose()
      ..dispose();
    _shiftLongPressTimer?.cancel();
    _shiftLongPressTimer = null;
    _keyEventListeners.clear();
    _panelStack.clear();
    _clearPanelRedirect();
    _regionEventListeners.clear();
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
  void setShift(bool value) {
    if (_isShifted == value && !(value && _isCapsLocked)) return;
    _isShifted = value;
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
        key.resolveTapAction(isShifted: _isShifted);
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
        break;
    }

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
    switch (holdAction) {
      case LayerMomentaryAction(:final layerName):
        _pushMomentary(key, layerName);
      case ModifierAction(:final type):
        _heldModifiers[key] = type;
        final changed = _activeModifiers.add(type);
        if (type == ModifierType.shift) {
          _isShifted = true;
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
      default:
        break;
    }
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
  /// Starts a `&mo` layer and the timer that turns a held Shift into Caps Lock.
  /// A [HoldTapAction] key waits for [activateHold]. The key is added to
  /// [pressedKeys] until its release.
  void pressKey(KeyBinding key) {
    if (_disposed) return;
    _pressedKeys.press(key);
    final action = key.action;
    if (action is LayerMomentaryAction) {
      _pushMomentary(key, action.layerName);
    }

    if (action is ShiftAction) {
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

    _emitEvent(LayeredKeyboardEventType.keyUp, key);
  }

  /// Reports a long press on a [key] that has no alternates.
  void longPressKey(KeyBinding key) {
    _emitEvent(LayeredKeyboardEventType.keyLongPress, key);
  }

  /// Reports that the held [key] repeated.
  void repeatKey(KeyBinding key) {
    final resolvedAction = key.resolveTapAction(isShifted: _isShifted);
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

  /// The layers being shown. Assigning another keymap resets layers, panels,
  /// Shift, modifiers and focus.
  KeyboardKeymap get keymap => _keymap;

  set keymap(KeyboardKeymap value) {
    value.validate();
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

  /// The top layer, with its transparent keys (`&trans`) filled in from the
  /// layers below.
  ///
  /// A transparent key falls through to the same id lower in the stack: its
  /// own [KeyBinding.id], or its slot id when it has none. A slot with no
  /// binding is left out, so it is empty space.
  KeyboardLayer get currentLayer {
    final cached = _cachedResolvedLayer;
    if (cached != null) return cached;

    final layers = activeLayerNames;
    final topName = layers.last;
    final topLayer = _keymap.layerFor(topName);
    final layout = _keymap.layoutFor(topLayer.layoutId);

    final hasTransparent = topLayer.bindings.values.any(
      (k) => k.action is TransparentAction,
    );
    if (!hasTransparent || layout == null) {
      _cachedResolvedLayer = topLayer;
      return topLayer;
    }

    final resolved = <KeyId, KeyBinding>{};
    for (final slotId in layout.keyIds) {
      final binding = topLayer.bindings[slotId];
      if (binding == null) continue;
      resolved[slotId] = binding.action is TransparentAction
          ? _resolveTransparentSlot(layers, slotId, binding)
          : binding;
    }

    final layer = KeyboardLayer(
      name: topLayer.name,
      layoutId: topLayer.layoutId,
      bindings: Map<KeyId, KeyBinding>.unmodifiable(resolved),
      regions: topLayer.regions,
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
