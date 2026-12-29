import 'dart:async';
import 'dart:collection' show Queue;
import 'dart:ui' show Offset, PlatformDispatcher, Rect, Size, TextDirection;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../behaviors/key_behavior.dart';
import '../composer/composer_rules.dart';
import '../composer/input_composer.dart';
import '../devices/device_output.dart';
import '../devices/engines/hat_switch_composer.dart';
import '../devices/gamepad_button.dart';
import '../devices/target_keyboard_layout.dart';
import '../devices/keyboard_leds.dart';
import '../devices/mouse_button.dart';
import '../gestures/combo_engine.dart';
import '../gestures/key_press_session.dart';
import '../gestures/sensor_engines/pointing_stick_engine.dart';
import '../gestures/sensor_engines/sensor_engine_host.dart';
import '../gestures/sensor_engines/value_engine.dart';
import '../gestures/sensor_engines/touchpad_engine.dart';
import '../input/text_target.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_language.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_sensor.dart';
import '../models/keyboard_repeat_config.dart';
import '../models/layered_keyboard_event.dart';
import '../models/sensor_binding.dart';
import '../models/sensor_event.dart';
import '../models/text_case.dart';
import '../models/touchpad_options.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/keyboard_announcement.dart';
import 'keyboard_panel_controller.dart';
import 'layered_keyboard_controller.dart';
import 'sensor_engine_context_adapter.dart';

/// The working state and key handling of one `LayeredKeyboardController`.
///
/// The controller is the host's API: layers, Shift, modifiers, listeners and
/// panels. Everything the keyboard's own widgets, gestures and sensor
/// engines need beyond that — pressing and tapping bindings, device output,
/// stored sensor values, the focused key, panel plumbing — is here, reached
/// with [KeyboardRuntime.of]. This class is not exported, so a companion
/// package cannot use it; it works through the controller's public API.
class KeyboardRuntime {
  /// Creates the runtime of a controller, which reports changes through
  /// its notify callback and panels through its panels controller.
  KeyboardRuntime(
    this._controller, {
    required KeyboardPanelController panels,
    required this._notifyListeners,
    required Keymap keymap,
    required DeviceOutput? deviceOutput,
    required KeyboardOutput? output,
    required this.minimumTapDuration,
    required this._shouldLatchModifiers,
    required this._shouldReturnToDefaultLayerOnSpace,
    required this.shiftLongPressDuration,
    required this.shiftDoubleTapTimeout,
    required this.tappingTerm,
    required this.repeatConfig,
    required this._clock,
  }) : _panels = panels,
       _keymap = keymap,
       _baseLayerName = keymap.defaultLayerName,
       _deviceOutput = deviceOutput,
       _output =
           output ??
           (deviceOutput == null
               ? KeyboardOutput.textInput
               : KeyboardOutput.emulatedDevices) {
    _comboEngine = ComboEngine(this);
    keymap.validate();
    _validateDeviceActions(keymap, deviceOutput);
    _validateDeviceSensors(keymap, deviceOutput);
    deviceOutput?.keyboardLeds.addListener(_onTargetLedsChanged);
    panels.onStackChanged = handlePanelStackChanged;
    _registry[_controller] = this;
  }

  /// Creates the sensor engines, once the controller exists.
  ///
  /// The host reads the controller's keymap as it syncs, so the controller
  /// calls this after its constructor has wired the runtime in; creating
  /// the host in the runtime's own constructor would read the controller
  /// before it has one.
  void startSensorEngines() {
    _sensorEngines = SensorEngineHost(
      _controller,
      (sensorId, sensor) => createSensorEngineContext(this, sensorId, sensor),
    );
  }

  /// The runtimes of the controllers made so far, by controller.
  static final Expando<KeyboardRuntime> _registry = Expando<KeyboardRuntime>(
    'KeyboardRuntime',
  );

  /// The runtime of [controller], made with it.
  ///
  /// Every controller made through its constructor has one.
  static KeyboardRuntime of(LayeredKeyboardController controller) {
    final runtime = _registry[controller];
    assert(
      runtime != null,
      'No KeyboardRuntime for this controller: it was not made with the '
      'LayeredKeyboardController constructor.',
    );
    return runtime!;
  }

  /// The controller this runtime works for.
  final LayeredKeyboardController _controller;

  /// The panels of the controller: the stack itself lives there.
  final KeyboardPanelController _panels;

  /// Tells the controller to notify its listeners. Call [_notify] instead.
  final void Function() _notifyListeners;

  /// How many [_notifyOnce] calls are running, and whether one of them has
  /// something to tell.
  int _notifyHolds = 0;
  bool _hasHeldNotification = false;

  /// Tells the controller's listeners that something changed, unless it is
  /// disposed or [_notifyOnce] waits to tell them.
  void _notify() {
    if (isDisposed) return;
    if (_notifyHolds > 0) {
      _hasHeldNotification = true;
      return;
    }
    _notifyListeners();
  }

  /// Runs [body] and tells the listeners once, at the end, so none of them sees
  /// a half-made change.
  void _notifyOnce(void Function() body) {
    _notifyHolds++;
    try {
      body();
    } finally {
      _notifyHolds--;
      if (_notifyHolds == 0 && _hasHeldNotification) {
        _hasHeldNotification = false;
        _notify();
      }
    }
  }

  /// Whether the controller was disposed or is being disposed.
  bool get isDisposed => _disposed || _isDisposing;

  /// Listeners fired only for activation events, after the key listeners.
  final List<ValueChanged<LayeredKeyboardEvent>> _activationListeners = [];

  /// Calls [listener] for every tap and repeat until it is removed.
  ///
  /// Does nothing after the controller is disposed.
  void addActivationListener(ValueChanged<LayeredKeyboardEvent> listener) {
    if (_disposed) return;
    _activationListeners.add(listener);
  }

  /// Stops calling [listener] for activations.
  void removeActivationListener(ValueChanged<LayeredKeyboardEvent> listener) {
    _activationListeners.remove(listener);
  }

  /// The attachment routing activations into a text target, if any.
  KeyboardTextAttachment? _textAttachment;

  /// The language the attached text target is typed in, if the host gave one.
  KeyboardLanguage? get attachedLanguage => _textAttachment?.language;

  /// Routes activation events through a composer into [target], and keeps
  /// automatic Shift in sync with it.
  ///
  /// [composer] is the pipeline to use; without one a plain [InputComposer]
  /// on this controller's clock is made for the attachment, and detaching
  /// disposes it. [capitalization] is the target field's capitalization,
  /// used for the Shift hint from the first event on, and to set Shift when
  /// the target is attached. [language]'s typing stages are appended after
  /// the composer's own stages and disposed when the attachment detaches.
  ///
  /// One attachment at a time: attaching again detaches the previous one,
  /// and disposing the controller detaches. While a panel has redirected
  /// the keys with `KeyboardPanelContext.redirectTextTo`, activations go to
  /// that panel's target instead, and Enter reports done there.
  KeyboardTextAttachment attachTarget(
    TextTarget target, {
    InputComposer? composer,
    TextCapitalization capitalization = TextCapitalization.none,
    KeyboardLanguage? language,
  }) {
    _textAttachment?.detach();
    final ownedComposer = composer == null;
    final pipeline = composer ?? InputComposer(clock: _clock);
    pipeline.replaceLanguageStages(
      language?.createInputStages() ?? const [],
      target: target,
    );
    var detached = false;
    var isTyping = false;
    StreamSubscription<TextEditingValue>? externalChanges;
    late final KeyboardTextAttachment attachment;
    void onActivation(LayeredKeyboardEvent event) {
      if (_disposed || detached) return;
      final redirect = _redirectedTextTarget;
      if (redirect != null && !identical(redirect, target)) {
        if (event.effectiveAction is EnterAction) {
          redirect.finishComposing();
          redirect.performAction(TextInputAction.done);
          return;
        }
        pipeline.applyEventToTarget(
          redirect,
          event,
          isPrivate: isPrivate,
          isStillAttached: () =>
              !detached && identical(_redirectedTextTarget, redirect),
        );
        return;
      }
      final bool? shift;
      isTyping = true;
      try {
        shift = pipeline.applyEventToTarget(
          target,
          event,
          textCapitalization: capitalization,
          isPrivate: isPrivate,
          isStillAttached: () => !detached,
        );
      } finally {
        isTyping = false;
      }
      if (shift != null) setShift(shift, isAutomatic: true);
    }

    // Follows what no key did: the app that clears the field, a moved cursor,
    // a paste that was read late, a picked suggestion. The user's own Shift
    // and Caps Lock stay.
    void followCapitalization() {
      if (_disposed ||
          detached ||
          isTyping ||
          target.isDisposed ||
          _redirectedTextTarget != null ||
          _isCapsLocked ||
          (_isShifted && !_isShiftAutomatic)) {
        return;
      }
      setShift(
        shouldCapitalizeAt(target.value, capitalization),
        isAutomatic: true,
      );
    }

    attachment = KeyboardTextAttachment(
      composer: pipeline,
      target: target,
      language: language,
      onDetach: () {
        if (detached) return;
        detached = true;
        unawaited(externalChanges?.cancel());
        removeTargetWriteListener(target, followCapitalization);
        removeActivationListener(onActivation);
        pipeline.replaceLanguageStages(const [], target: target);
        if (ownedComposer) pipeline.dispose();
        if (identical(_textAttachment, attachment)) {
          _textAttachment = null;
        }
      },
    );
    _textAttachment = attachment;
    addActivationListener(onActivation);
    if (capitalization != TextCapitalization.none) {
      if (!_isCapsLocked) {
        setShift(
          shouldCapitalizeAt(target.value, capitalization),
          isAutomatic: true,
        );
      }
      externalChanges = target.externalChanges.listen(
        (_) => followCapitalization(),
      );
      addTargetWriteListener(target, followCapitalization);
    }
    return attachment;
  }

  /// Forgets the text redirect and back handler of the panel that was on
  /// top, because the stack changed under them.
  ///
  /// The panels controller calls it after every stack change through its
  /// public methods; the keyboard's own taps clear the redirect themselves.
  void handlePanelStackChanged() => _clearRedirect();

  /// Tells the controller's listeners about a stack change that the panels
  /// controller made.
  void notifyPanelsChanged() => _notify();

  /// Clears the text target a panel redirected the keys to, if any.
  void _clearRedirect() {
    _redirectedPanelId = null;
    _redirectedTextTarget = null;
  }

  bool _pushPanel(String panelId) {
    if (!_panels.pushSilent(panelId)) return false;
    _clearRedirect();
    return true;
  }

  bool _popPanel() {
    if (!_panels.popSilent()) return false;
    _clearRedirect();
    return true;
  }

  /// The sensor engines of this controller, by sensor id.
  ///
  /// They exist for every sensor of the keymap, with or without devices.
  late final SensorEngineHost _sensorEngines;

  final DeviceOutput? _deviceOutput;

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

  /// Resolves key combos before presses start.
  late final ComboEngine _comboEngine;

  /// Resolves key combos before presses start.
  ComboEngine get comboEngine => _comboEngine;

  /// Unfinished behaviour presses, and the state they span across presses.
  final List<BehaviorPressRecord> _behaviorRecords = [];
  final Map<(String, KeyBehavior), Map<Object, Object?>> _behaviorShared = {};

  /// Timers that release scheduled device taps and macro steps.
  final List<Timer> _deviceTimers = [];
  final Queue<List<_DeviceInput>> _waitingDeviceTaps = Queue();

  /// The one-shot layer that was on when each held key went down, which a
  /// device key ends on its lift.
  final Map<KeyBinding, String> _pressStickyLayers = Map.identity();

  /// When the held device Shift went down, or null once it applied to a key.
  DateTime? _hostShiftPressTime;
  bool _isDeviceTapHeld = false;

  Keymap _keymap;

  String _baseLayerName;
  final Set<String> _toggledLayers = {};
  String? _stickyLayer;

  /// The keys that hold a layer, the most recent last, with the slot each one
  /// is held on: the same constant key can sit at both ends of a row.
  final List<({KeyBinding key, String? slotId})> _momentaryStack = [];

  /// The keys that hold a modifier, with the slot each one is held on.
  final List<({KeyBinding key, String? slotId, ModifierType type})>
  _heldModifiers = [];

  void _holdModifier(KeyBinding key, ModifierType type, String? slotId) {
    final isHeldAlready = _heldModifiers.any(
      (held) => identical(held.key, key) && held.slotId == slotId,
    );
    if (isHeldAlready) return;
    _heldModifiers.add((key: key, slotId: slotId, type: type));
  }

  bool _isModifierHeld(ModifierType type) =>
      _heldModifiers.any((held) => held.type == type);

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

  /// When the touch being handled happened, on the scale of [_clock], or null
  /// outside [runAt].
  DateTime? _touchTime;

  /// The time on [_clock] that touch time stamps count from, once known.
  DateTime? _touchOrigin;

  /// How far the time of a touch may lie from the clock before the origin is
  /// taken again: more than an app that is alive takes to get to a touch, and
  /// what a phone that slept or a clock that was set leaves behind.
  static const Duration _touchClockTolerance = Duration(seconds: 5);

  /// The time of the touch being handled, else the time on the clock.
  DateTime _now() => _touchTime ?? _clock();

  /// Runs [body] for a touch event with [timeStamp].
  ///
  /// Two quick taps can wait for the same slow frame, and then the clock says
  /// nothing about how far apart they were. Their time stamps do. Without a
  /// time stamp [body] just runs.
  void runAt(Duration? timeStamp, void Function() body) {
    if (timeStamp == null || timeStamp == Duration.zero) {
      body();
      return;
    }
    final now = _clock();
    var origin = _touchOrigin;
    if (origin == null ||
        origin.add(timeStamp).difference(now).abs() > _touchClockTolerance) {
      _touchOrigin = origin = now.subtract(timeStamp);
    }
    final outer = _touchTime;
    _touchTime = origin.add(timeStamp);
    try {
      body();
    } finally {
      _touchTime = outer;
    }
  }

  /// Records a key going down and returns how long before it the
  /// previous key went down, or null for the first press.
  Duration? markKeyPressIdle() {
    final time = _now();
    final previous = _lastKeyPressAt;
    _lastKeyPressAt = time;
    return previous == null ? null : time.difference(previous);
  }

  /// Activates the hold side of every undecided sensor hold-tap whose
  /// flavor is [HoldTapFlavor.holdPreferred], as a key press does.
  void activatePendingSensorHoldTaps() {
    _sensorEngines.activatePendingHoldTaps();
  }

  // Key behaviours.

  String _behaviorSlotKey(KeyBinding key, String? slotId) =>
      slotId ?? 'binding:${key.hashCode}';

  BehaviorPressRecord? _behaviorRecord(String slotKey, KeyBehavior behavior) {
    for (final record in _behaviorRecords) {
      if (!record.isFinished &&
          record.slotKey == slotKey &&
          record.behavior == behavior) {
        return record;
      }
    }
    return null;
  }

  /// The unfinished behaviour press of [key], if any, for its session.
  BehaviorPressRecord? behaviorRecordForBinding(KeyBinding key) {
    for (final record in _behaviorRecords) {
      if (!record.isFinished && identical(record.binding, key)) {
        return record;
      }
    }
    for (final record in _behaviorRecords) {
      if (!record.isFinished && record.binding == key) return record;
    }
    return null;
  }

  /// The alternate [key]'s behaviour previews now, if any.
  KeyAlternate? behaviorPreviewForBinding(KeyBinding key) =>
      behaviorRecordForBinding(key)?.previewAlternate;

  /// What [behavior]'s shared state holds under [key], across its keys.
  ///
  /// The key widget reads a tap-dance's count here for its hint.
  Object? behaviorSharedValue(KeyBehavior behavior, Object key) {
    for (final MapEntry(key: entryKey, value: shared)
        in _behaviorShared.entries) {
      if (entryKey.$2 == behavior) return shared[key];
    }
    return null;
  }

  void _behaviorDown(KeyBinding key, KeyBehavior behavior, {String? slotId}) {
    final slotKey = _behaviorSlotKey(key, slotId);
    var record = _behaviorRecord(slotKey, behavior);
    if (record == null) {
      final shared = _behaviorShared.putIfAbsent((
        slotKey,
        behavior,
      ), () => <Object, Object?>{});
      record = BehaviorPressRecord._(
        binding: key,
        behavior: behavior,
        slotKey: slotKey,
        shared: shared,
      )..state = behavior.createState();
      record.context = _BehaviorContext(this, record);
      _behaviorRecords.add(record);
    }
    record.binding = key;
    record.isDown = true;
    record.state.onPress(record.context);
  }

  void _behaviorUp(BehaviorPressRecord record) {
    record.isDown = false;
    record.state.onRelease(record.context);
    if (!record.isFinished && !_disposed) _notify();
  }

  /// Runs one tap of a behaviour key: its press, then its release, at once
  /// when no press is already down.
  void _behaviorTap(KeyBinding key, KeyBehavior behavior) {
    var record = behaviorRecordForBinding(key);
    record ??= _behaviorRecord(_behaviorSlotKey(key, null), behavior);
    if (record == null) {
      _behaviorDown(key, behavior);
      record = behaviorRecordForBinding(key);
      if (record == null) return;
    }
    if (record.behavior != behavior || record.isFinished) return;
    record.binding = key;
    if (!record.isDown) {
      record.isDown = true;
      record.state.onPress(record.context);
    }
    if (record.isDown && !record.isFinished) _behaviorUp(record);
  }

  /// Cancels the behaviour press of [key]: its state hears `onCancel`.
  void cancelBehaviorPress(KeyBinding key) {
    final record = behaviorRecordForBinding(key);
    if (record != null) _cancelBehaviorRecord(record);
  }

  void _cancelAllBehaviorPresses() {
    for (final record in List.of(_behaviorRecords)) {
      _cancelBehaviorRecord(record);
    }
    _behaviorShared.clear();
  }

  void _cancelBehaviorRecord(BehaviorPressRecord record) {
    if (record.isFinished) return;
    for (final timer in record.timers.values) {
      timer.cancel();
    }
    record.timers.clear();
    try {
      record.state.onCancel(record.context);
    } finally {
      _releaseBehaviorPressed(record);
      record.isFinished = true;
      record.isDown = false;
      _behaviorRecords.remove(record);
      record.shared.clear();
      _behaviorShared.remove((record.slotKey, record.behavior));
      record.previewAlternate = null;
      _resumeBehaviorDeferrals(record);
      if (!_disposed) _notify();
    }
  }

  void _finishBehaviorRecord(BehaviorPressRecord record) {
    if (record.isFinished) return;
    for (final timer in record.timers.values) {
      timer.cancel();
    }
    record.timers.clear();
    final leaked = List<KeyboardAction>.of(record.pressedActions);
    _releaseBehaviorPressed(record);
    record.isFinished = true;
    record.isDown = false;
    _behaviorRecords.remove(record);
    record.previewAlternate = null;
    assert(
      leaked.isEmpty,
      'A KeyBehavior finished with ${leaked.length} action(s) still '
      'pressed ($leaked). Release every press() before finish().',
    );
    _resumeBehaviorDeferrals(record);
    if (!_disposed) _notify();
  }

  void _releaseBehaviorPressed(BehaviorPressRecord record) {
    final pressed = List<KeyboardAction>.of(record.pressedActions);
    record.pressedActions.clear();
    for (final action in pressed.reversed) {
      releaseHold(record.binding, action);
    }
  }

  void _resumeBehaviorDeferrals(BehaviorPressRecord record) {
    final callbacks = List<void Function()>.of(record.finishCallbacks);
    record.finishCallbacks.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  /// Tells every unfinished behaviour that [other] went down, before it
  /// resolves.
  ///
  /// Returns the records that asked to defer it with
  /// `KeyBehaviorContext.deferOtherKey` and are still unfinished, and whether
  /// any record finished resolving here — its emitted actions may have
  /// changed the layers under the interrupting press. A re-press of the same
  /// behaviour key is not another key.
  ({List<BehaviorPressRecord> deferred, bool resolvedAny}) interruptBehaviors({
    required KeyBinding other,
    String? slotId,
  }) {
    final slotKey = _behaviorSlotKey(other, slotId);
    final otherBehavior = switch (other.action) {
      BehaviorAction(:final behavior) => behavior,
      _ => null,
    };
    final deferred = <BehaviorPressRecord>[];
    var resolvedAny = false;
    for (final record in List.of(_behaviorRecords)) {
      if (record.isFinished) continue;
      if (record.slotKey == slotKey && record.behavior == otherBehavior) {
        continue;
      }
      record.defersOther = false;
      record.state.onOtherKeyPress(record.context, other);
      if (record.isFinished) {
        resolvedAny = true;
      } else if (record.defersOther) {
        deferred.add(record);
      }
    }
    return (deferred: deferred, resolvedAny: resolvedAny);
  }

  void _validateBehaviorEmission(KeyboardAction action) {
    void walk(KeyboardAction candidate, bool nested) {
      switch (candidate) {
        case BehaviorAction():
          if (nested) {
            throw ArgumentError.value(
              action,
              'action',
              'A behaviour may not emit a behaviour action: behaviours '
                  'cannot nest timelines. Emit the actions the nested '
                  'behaviour would have emitted instead.',
            );
          }
        case HoldTapAction(:final tap, :final hold):
          walk(tap, true);
          walk(hold, true);
        case MacroSequenceAction(:final actions):
          for (final step in actions) {
            walk(step, true);
          }
        default:
          break;
      }
    }

    walk(action, action is BehaviorAction);
  }

  void _announceBehavior(String message) {
    final view = PlatformDispatcher.instance.implicitView;
    if (view == null) return;
    final sender = debugKeyboardAnnouncementSender;
    if (sender != null) {
      sender(view, message, TextDirection.ltr);
    } else {
      SemanticsService.sendAnnouncement(view, message, TextDirection.ltr);
    }
  }

  /// The panel that redirected key events, and where it sent them.
  String? _redirectedPanelId;
  TextTarget? _redirectedTextTarget;
  bool _isShifted = false;
  bool _isShiftAutomatic = false;
  bool _isCapsLocked = false;
  bool _isPrivateModeOn = false;
  bool _isFieldPrivate = false;

  /// Whether Shift was latched by a `ModifierAction(shift)` key. Only that kind
  /// survives a keystroke when [shouldLatchModifiers] is set.
  bool _shiftFromModifierAction = false;

  DateTime? _lastShiftTapTime;

  bool _shouldLatchModifiers;

  /// Whether modifiers stay on until their key is tapped again.
  ///
  /// By default they release after the next character, as on phones. A Shift
  /// key is always released that way; only a `ModifierAction(shift)` key
  /// latches.
  bool get shouldLatchModifiers => _shouldLatchModifiers;

  set shouldLatchModifiers(bool value) {
    if (_disposed || _shouldLatchModifiers == value) return;
    _shouldLatchModifiers = value;
    _notify();
  }

  bool _shouldReturnToDefaultLayerOnSpace;

  /// Whether Space returns to [Keymap.defaultLayerName], as phone
  /// keyboards do after a symbol.
  bool get shouldReturnToDefaultLayerOnSpace =>
      _shouldReturnToDefaultLayerOnSpace;

  set shouldReturnToDefaultLayerOnSpace(bool value) {
    if (_disposed || _shouldReturnToDefaultLayerOnSpace == value) return;
    _shouldReturnToDefaultLayerOnSpace = value;
    _notify();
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

  final KeyboardClock _clock;

  /// The time now, by the clock this controller was given.
  ///
  /// Sensor engines measure motion with it, so tests that pass a fake clock
  /// control how far a held stick moves.
  DateTime now() => _clock();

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
  void emitSensorEvent(SensorEvent event) {
    if (_disposed) return;
    _callListeners(_sensorEventListeners, event);
  }

  /// What the sensor [sensorId] does on the active layers.
  ///
  /// It is the binding of the highest active layer that has one, with the parts
  /// it leaves open filled in from the layers below; see [SensorBinding.over].
  /// Null when no active layer binds the sensor.
  SensorBinding? sensorBinding(String sensorId) =>
      layerSensorBinding(sensorId).binding;

  /// What the sensor [sensorId] does, and the layer that says so.
  LayerSensorBinding layerSensorBinding(String sensorId) =>
      _cachedSensorBindings[sensorId] ??= _resolveSensorBinding(sensorId);

  LayerSensorBinding _resolveSensorBinding(String sensorId) {
    SensorBinding? result;
    String? layerName;
    for (final name in activeLayerNames.reversed) {
      final binding = _keymap.layer(name)?.sensorBindings[sensorId];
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
  /// The highest layer that binds its `pressKeyId` wins. A transparent key
  /// falls
  /// through.
  KeyBinding? keyOfSensor(KeyboardSensor sensor) {
    final id = sensor.pressKeyId;
    return id == null ? null : keyBindingById(id);
  }

  /// The key [id] on the active layers, if any.
  ///
  /// The highest layer that binds it wins. A transparent key falls
  /// through.
  KeyBinding? keyBindingById(String id) {
    for (final name in activeLayerNames.reversed) {
      final key = _keymap.layer(name)?.bindings[id];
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
    final binding = _keymap.layer(layerName)?.sensorBindings[sensorId];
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
  double? storedSensorValue(String sensorId, SensorBinding? binding) =>
      _sensorValues[(sensorId, binding)];

  /// Keeps the [value] a finger gave [sensorId] for [binding].
  void storeSensorValue(
    String sensorId,
    SensorBinding? binding,
    double value,
  ) => _sensorValues[(sensorId, binding)] = value;

  /// The long-lived engines of the sensors, by sensor id.
  ///
  /// The keyboard's sensor widgets route their pointers here, and this
  /// controller owns their lifetime.
  SensorEngineHost get sensorEngines => _sensorEngines;

  /// Releases every device output held by the keyboard, keys and sensors.
  ///
  /// The keyboard calls it when the app is paused or hidden, so nothing stays
  /// down on the other side of the emulated connection.
  void releaseAllDevices() {
    _waitingDeviceTaps.clear();
    _sensorEngines.releaseAll();
    _deviceOutput?.releaseAll();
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
  /// 5. Layers whose [Keymap.conditionalLayers] rule is met.
  List<String> get activeLayerNames {
    final cached = _cachedActiveLayers;
    if (cached != null) return cached;

    final stack = <String>[_baseLayerName];

    for (final name in _keymap.layerNames) {
      if (_toggledLayers.contains(name) && !stack.contains(name)) {
        stack.add(name);
      }
    }

    final sticky = _stickyLayer;
    if (sticky != null &&
        _keymap.layer(sticky) != null &&
        !stack.contains(sticky)) {
      stack.add(sticky);
    }

    for (final held in _momentaryStack) {
      final layerName = _momentaryLayerNameFor(held.key);
      if (layerName != null && _keymap.layer(layerName) != null) {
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
          if (!activeSet.contains(rule.thenLayerName) &&
              _keymap.layer(rule.thenLayerName) != null &&
              rule.ifLayerNames.isNotEmpty &&
              rule.ifLayerNames.every(activeSet.contains)) {
            stack.add(rule.thenLayerName);
            activeSet.add(rule.thenLayerName);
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
    if (_disposed || _isPrivateModeOn == value) return;
    _isPrivateModeOn = value;
    _notify();
  }

  /// Whether the focused field asked for private mode.
  ///
  /// Only `LayeredKeyboardInput` sets it: when a field attaches, and cleared
  /// when none is attached. A panel reads it to know whether the user's
  /// own switch ([isPrivateModeOn]) is what is being shown.
  bool get isFieldPrivate => _isFieldPrivate;

  /// Sets whether the focused field asked for private mode. See
  /// [isFieldPrivate].
  set isFieldPrivate(bool value) {
    // The keyboard clears it after the frame that removed it, when the app
    // may have disposed the controller already.
    if (_disposed || _isFieldPrivate == value) return;
    _isFieldPrivate = value;
    _notify();
  }

  /// The device output this controller drives, or null when it has none.
  ///
  /// Keys and sensors send their device actions here.
  DeviceOutput? get deviceOutput => _deviceOutput;

  /// Where text-capable actions go.
  ///
  /// It defaults to [KeyboardOutput.textInput] without an output and to
  /// [KeyboardOutput.emulatedDevices] with one. Setting
  /// [KeyboardOutput.emulatedDevices] or [KeyboardOutput.both] without an
  /// output throws a [StateError].
  KeyboardOutput get output => _output;

  set output(KeyboardOutput value) {
    if (_disposed) return;
    if (value != KeyboardOutput.textInput && _deviceOutput == null) {
      throw StateError(
        'KeyboardOutput.${value.name} needs a DeviceOutput. '
        'Pass one to the LayeredKeyboardController constructor.',
      );
    }
    if (_output == value) return;
    _output = value;
    _notify();
  }

  /// Whether Caps Lock shows as on.
  ///
  /// With a device output and host LEDs known, this is the host's Caps Lock,
  /// which may differ from the controller's own [isCapsLocked]. Otherwise it
  /// is the local state.
  bool get isCapsLockShown {
    if (_output == KeyboardOutput.textInput) return _isCapsLocked;
    final targetLeds = _deviceOutput?.keyboardLeds.value;
    return targetLeds?.isCapsLock ?? _isCapsLocked;
  }

  KeyboardLeds? _lastTargetLeds;

  void _onTargetLedsChanged() {
    if (_disposed) return;
    final targetLeds = _deviceOutput?.keyboardLeds.value;
    if (targetLeds == _lastTargetLeds) return;
    _lastTargetLeds = targetLeds;
    if (_output == KeyboardOutput.textInput) return;
    _notify();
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
      if (!_isModifierHeld(type)) {
        _activeModifiers.remove(type);
      }
      if (type == ModifierType.shift && !_isCapsLocked) {
        _isShifted = false;
        _shiftFromModifierAction = false;
      }
      _syncShiftModifier();
      return;
    }
    final time = _now();
    final lastTap = _oneShotLastTap[type];
    final rapid = lastTap != null && time.difference(lastTap) < tappingTerm;
    final count = rapid ? (_oneShotTapCounts[type] ?? 0) + 1 : 1;
    _oneShotTapCounts[type] = count;
    _oneShotLastTap[type] = time;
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
    if (!_oneShotLatched.contains(type) && !_isModifierHeld(type)) {
      _activeModifiers.remove(type);
    }
    if (type == ModifierType.shift &&
        !_isCapsLocked &&
        !_isModifierHeld(ModifierType.shift)) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    _syncShiftModifier();
    if (!_disposed) _notify();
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
      if (!_isModifierHeld(type)) {
        _activeModifiers.remove(type);
      }
      if (type == ModifierType.shift &&
          !_isCapsLocked &&
          !_isModifierHeld(ModifierType.shift)) {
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
  bool _isDisposing = false;

  final _PressedBindings _pressedBindings = _PressedBindings();

  /// The keys that are down right now.
  ///
  /// It is read-only: the returned set cannot be changed, and only the
  /// controller adds and removes keys. Listen to it to rebuild when it
  /// changes. A key enters on its press and leaves on its release, whichever
  /// input started it: a pointer, focus activation, a semantics action or a
  /// direct [pressBinding] call. Keys are compared by identity, as the binding
  /// instance that was pressed.
  ///
  /// A key pressed twice, such as the same binding under two fingers, stays
  /// until both are released. The set is empty once the controller is
  /// disposed.
  ValueListenable<Set<KeyBinding>> get pressedBindings => _pressedBindings;

  /// The ids of the slots that look pressed.
  ///
  /// From a touch (the slot the press started on), from [pressKey] or
  /// from [showPressed]; see the controller's `pressedKeyIds`.
  ValueListenable<Set<String>> get pressedKeyIds => _pressedKeyIds;

  final ValueNotifier<Set<String>> _pressedKeyIds = ValueNotifier(
    const <String>{},
  );

  /// Ids shown pressed by [showPressed], which nothing resolves.
  final Set<String> _shownPressedIds = {};

  /// The presses code started, by slot id.
  final Map<String, KeyPressSession> _codePresses = {};

  /// The next synthetic pointer of a code press. Negative, so it can
  /// never meet a real pointer id.
  int _nextCodePointer = -1;

  /// Which slot each pressed binding started on, when the press
  /// named it, for [pressedKeyIds].
  final Map<KeyBinding, List<String>> _pressedBindingSlots = Map.identity();

  /// Recomputes [pressedKeyIds] from the shown, code and touch
  /// presses, notifying only when it changed.
  void _syncPressedKeyIds() {
    if (_disposed) return;
    final ids = <String>{..._shownPressedIds, ..._codePresses.keys};
    for (final binding in _pressedBindings.value) {
      final slots = _pressedBindingSlots[binding];
      if (slots != null) {
        ids.addAll(slots);
      } else if (_slotForBinding(binding) case final slot?) {
        ids.add(slot);
      }
    }
    final next = Set<String>.unmodifiable(ids);
    if (!setEquals(next, _pressedKeyIds.value)) {
      _pressedKeyIds.value = next;
    }
  }

  String? _slotForBinding(KeyBinding binding) {
    for (final entry in currentLayer.bindings.entries) {
      if (identical(entry.value, binding) || entry.value == binding) {
        return entry.key;
      }
    }
    return null;
  }

  /// Presses the key [keyId] of the current layer from code.
  ///
  /// The binding is resolved on the current layer now, as a touch
  /// is, and the press goes through the normal path: hold-tap,
  /// behaviours, one-shot modifiers and device output all apply,
  /// and events are sent. [releaseKey] releases with the binding
  /// pressed here, even if the layer changed in between. Pressing a
  /// key already held from code does nothing. An unknown [keyId]
  /// throws an [ArgumentError] naming the id and the current layer.
  void pressKey(String keyId) {
    if (_disposed || _codePresses.containsKey(keyId)) return;
    final binding = currentLayer.bindings[keyId];
    if (binding == null) {
      throw ArgumentError.value(
        keyId,
        'keyId',
        'No key "$keyId" on the current layer "$currentLayerName"',
      );
    }
    final session = KeyPressSession(
      pointer: _nextCodePointer--,
      binding: binding,
      controller: _controller,
      host: _CodePressHost(this),
      slotId: keyId,
    );
    _codePresses[keyId] = session;
    session.priorIdle = markKeyPressIdle();
    // A combo resolves before the press does: hold it while it may still
    // complete, and start nothing in the meantime.
    if (_comboEngine.tryBuffer(session)) {
      session.start(Offset.zero);
      _syncPressedKeyIds();
      return;
    }
    // Before the press resolves, unfinished behaviours hear of it and
    // a hold-preferred hold-tap held from code decides in its favour,
    // as another key going down does for a touch.
    final interrupt = interruptBehaviors(other: binding, slotId: keyId);
    session.markBehaviorsNotified();
    var activated = false;
    for (final held in _codePresses.values) {
      if (!identical(held, session) && held.tryActivateHoldTapOnInterrupt()) {
        activated = true;
      }
    }
    activatePendingSensorHoldTaps();
    if (interrupt.deferred.isNotEmpty) {
      session.deferForBehaviors(interrupt.deferred);
    }
    if ((activated || interrupt.resolvedAny)) {
      final resolved = currentLayer.bindings[keyId];
      if (resolved != null && !identical(resolved, session.binding)) {
        session.binding = resolved;
        session.alternates = resolved.resolveAlternates(
          isShifted: _isShifted,
          isShiftAutomatic: _isShiftAutomatic,
        );
      }
    }
    session.start(Offset.zero);
    _syncPressedKeyIds();
  }

  /// Releases the key [keyId] that code pressed, with the binding
  /// that was pressed.
  ///
  /// Without a matching [pressKey] it does nothing, and never throws
  /// for an unknown id.
  void releaseKey(String keyId) {
    if (_disposed) return;
    final session = _codePresses.remove(keyId);
    if (session == null) return;
    session.releaseFromCode();
    _syncPressedKeyIds();
  }

  /// Releases every key pressed from code, the normal way.
  void releaseAllKeys() {
    if (_codePresses.isEmpty) return;
    final sessions = _codePresses.values.toList();
    _codePresses.clear();
    for (final session in sessions) {
      session.releaseFromCode();
    }
    _syncPressedKeyIds();
  }

  /// The press of the binding of an activated combo, until it is released.
  KeyPressSession? _comboPressSession;

  /// Presses [binding] for a combo that activated.
  ///
  /// It goes through a press session like a key's, so a hold-tap, a
  /// behaviour, a macro, a layer or a device action in the combo works as
  /// it does on a key, and [releaseComboBinding] gives it exactly one
  /// release.
  void pressComboBinding(KeyBinding binding) {
    if (_disposed || _comboPressSession != null) return;
    final session = KeyPressSession(
      pointer: _nextCodePointer--,
      binding: binding,
      controller: _controller,
      host: _CodePressHost(this),
    );
    _comboPressSession = session;
    session.onRemove = (_) {
      if (identical(_comboPressSession, session)) _comboPressSession = null;
    };
    final interrupt = interruptBehaviors(other: binding, slotId: null);
    session.markBehaviorsNotified();
    if (interrupt.deferred.isNotEmpty) {
      session.deferForBehaviors(interrupt.deferred);
    }
    session.start(Offset.zero);
  }

  /// Releases the press [pressComboBinding] started, if it is held.
  void releaseComboBinding() {
    if (_disposed) return;
    final session = _comboPressSession;
    if (session == null) return;
    _comboPressSession = null;
    session.releaseFromCode();
  }

  /// Shows [keyId] pressed, or not, without pressing it.
  ///
  /// Nothing resolves, no event is sent and no action runs, in any
  /// interaction mode. An unknown id simply shows nothing.
  void showPressed(String keyId, {required bool isPressed}) {
    if (_disposed) return;
    final changed = isPressed
        ? _shownPressedIds.add(keyId)
        : _shownPressedIds.remove(keyId);
    if (changed) _syncPressedKeyIds();
  }

  /// Clears every id [showPressed] set.
  void clearShownPressed() {
    if (_disposed || _shownPressedIds.isEmpty) return;
    _shownPressedIds.clear();
    _syncPressedKeyIds();
  }

  /// Tears the runtime down, as the controller's dispose calls it.
  ///
  /// Cancels every timer, detaches the text attachment, releases the
  /// devices and disposes the sensor engines and panels. The controller
  /// itself is disposed by its caller afterwards.
  void dispose() {
    if (_disposed || _isDisposing) return;
    _isDisposing = true;
    try {
      // A held combo releases its own binding first, while its events can
      // still be heard.
      _comboEngine.dispose();
      // Keys pressed from code release the normal way first, while
      // their events can still be heard: one release per press.
      releaseAllKeys();
      _cancelAllBehaviorPresses();
    } finally {
      _disposed = true;
      _isDisposing = false;
      _textAttachment?.detach();
      _textAttachment = null;
      _sensorEngines.dispose();
      _deviceOutput?.keyboardLeds.removeListener(_onTargetLedsChanged);
      for (final timer in _deviceTimers) {
        timer.cancel();
      }
      _deviceTimers.clear();
      _waitingDeviceTaps.clear();
      _deviceHolds.clear();
      // Releases everything this controller still holds on the output, before
      // the host goes away.
      _deviceOutput?.releaseAll();
      _pressedBindings
        ..clearForDispose()
        ..dispose();
      _shownPressedIds.clear();
      _pressedBindingSlots.clear();
      _pressedKeyIds.value = const <String>{};
      _pressedKeyIds.dispose();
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
      _activationListeners.clear();
      _sensorEventListeners.clear();
      _panels.clearSilent();
      _clearRedirect();
      _virtualFocusSlotId = null;
      _virtualFocusChanges.dispose();
      _panels.dispose();
    }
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
      binding: key,
      layerName: layerName ?? currentLayerName,
      character: character,
      isShifted: isShifted ?? _isShifted,
      isCapsLocked: isCapsLocked ?? _isCapsLocked,
      modifiers: modifiers ?? activeModifiers,
      alternate: alternate,
      actionOverride: actionOverride,
      time: _now(),
    );

    _callListeners(_keyEventListeners, event);
    if (event.isActivation) _callListeners(_activationListeners, event);
  }

  /// Calls [listeners] with [event], as a [ChangeNotifier] calls its own: one
  /// that throws is reported and stops neither the others nor the key, and one
  /// that was removed meanwhile, also by [dispose], isn't called.
  void _callListeners<T>(List<ValueChanged<T>> listeners, T event) {
    for (final listener in List.of(listeners)) {
      if (!listeners.contains(listener)) continue;
      try {
        listener(event);
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'flutter_layered_keyboard',
            context: ErrorDescription('while telling a listener about $T'),
          ),
        );
      }
    }
  }

  /// What [setShift] was last asked for since a tap told its listeners, also
  /// when Shift was like that already.
  ({bool value, bool isAutomatic})? _shiftRequest;

  /// Turns Shift on or off. Turning it on turns Caps Lock off.
  ///
  /// Pass [isAutomatic] when auto-capitalization does it, so only letters
  /// change; see [isShiftAutomatic]. It never downgrades a Shift the user
  /// turned on.
  void setShift(bool value, {bool isAutomatic = false}) {
    if (_disposed) return;
    _shiftRequest = (value: value, isAutomatic: isAutomatic);
    if (_heldShift case final held? when isAutomatic && held.isApplied) {
      held.automaticShift = value;
      return;
    }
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
    _notify();
  }

  /// Turns Caps Lock on or off. Turning it on turns Shift off.
  void setCapsLock(bool value) {
    if (_disposed) return;
    if (_isCapsLocked == value) return;
    _isCapsLocked = value;
    if (value) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    _syncShiftModifier();
    _notify();
  }

  /// Switches the overlay [layerName] on or off, like a `&tog` key.
  void toggleLayer(String layerName) {
    if (_disposed) return;
    if (_keymap.layer(layerName) == null) return;
    if (_toggleLayerInternal(layerName)) {
      _invalidateLayerCache();
      _notify();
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
    if (_disposed) return;
    if (layerName != null && _keymap.layer(layerName) == null) return;
    if (_stickyLayer == layerName) return;
    _stickyLayer = layerName;
    _invalidateLayerCache();
    _notify();
  }

  /// Returns to [Keymap.defaultLayerName] with no layers on top.
  void resetLayers() {
    if (_disposed) return;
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
    _notify();
  }

  Set<String> _registeredPanelIds = const {};

  /// Records the ids of the panels the keyboard widget can show.
  ///
  /// The widget syncs this from its panels map, so gestures that open a
  /// panel by id (the spacebar's long press opening the language
  /// picker) can tell a registered panel from one that would only be
  /// popped again unshown.
  void setRegisteredPanelIds(Set<String> ids) {
    if (_registeredPanelIds.length == ids.length &&
        _registeredPanelIds.containsAll(ids)) {
      return;
    }
    _registeredPanelIds = Set.unmodifiable(ids);
  }

  /// Whether the keyboard widget has a panel registered as [panelId].
  bool hasRegisteredPanel(String panelId) =>
      _registeredPanelIds.contains(panelId);

  /// The text target the top panel redirected key events to, if any.
  ///
  /// A panel sets it with `KeyboardPanelContext.redirectTextTo`. It is null
  /// while no panel redirects, so keys edit the focused field as usual.
  TextTarget? get redirectedTextTarget => _redirectedTextTarget;

  /// Points keys at [target] for the panel [panelId], or clears it.
  ///
  /// `KeyboardPanelContext.redirectTextTo` is the public way in. It does
  /// nothing when [panelId] is not the top panel, so a disposing panel cannot
  /// take over the redirect of the panel that replaced it.
  void redirectPanelText(String panelId, TextTarget? target) {
    if (panelId != _panels.topPanelId) return;
    if (identical(_redirectedTextTarget, target) &&
        _redirectedPanelId == (target == null ? null : panelId)) {
      return;
    }
    _redirectedPanelId = target == null ? null : panelId;
    _redirectedTextTarget = target;
  }

  /// Asks the top panel's back handler, if it registered one, to take back.
  ///
  /// True means the handler took it and the panel stays open. Back route
  /// handlers call this before closing the panel.
  bool handlePanelBack() {
    final handler = _panels.backHandler;
    if (handler == null || _panels.backHandlerPanelId != _panels.topPanelId) {
      return false;
    }
    return handler();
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
  void tapBinding(
    KeyBinding key, {
    KeyAlternate? alternate,
    KeyboardAction? actionOverride,
  }) {
    if (_disposed) return;
    if (_heldShift case final held? when held.isApplied) {
      // It was held for other keys, so its lift is no tap.
      if (identical(held.key, key)) return;
    } else if (_pressedBindings.countOf(key) == 0) {
      // A tap without a press of its own, such as an arrow of a sensor.
      applyHeldShift(key);
    }
    final initialActiveLayers = activeLayerNames;
    final initialIsShifted = _isShifted;
    final initialIsCapsLocked = _isCapsLocked;
    final initialModifiers = Set<ModifierType>.from(_activeModifiers);
    final preEmitOneShots = Set<ModifierType>.from(_oneShotArmed);
    final initialPanels = List<String>.of(_panels.stack);
    final preEmitLayerName = initialActiveLayers.last;
    final preEmitStickyLayer = _stickyLayer;

    final effectiveAction =
        actionOverride ??
        alternate?.action ??
        key.resolveTapAction(
          isShifted: _isShifted,
          isShiftAutomatic: _isShiftAutomatic,
        );
    // Shift chose the key's own shifted text, which is typed as written.
    final isExplicitShifted =
        actionOverride == null &&
        alternate == null &&
        _isShifted &&
        !_isShiftAutomatic &&
        key.shiftedAction != null &&
        effectiveAction == key.shiftedAction;
    if (effectiveAction case BehaviorAction(:final behavior)) {
      _behaviorTap(key, behavior);
      return;
    }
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
        character = !isExplicitShifted && isUpperCase
            ? upperCaseSingleGrapheme(effectiveAction.character)
            : effectiveAction.character;
      case MultiTapAction(:final characters):
        // The first press decides the case and uses up a one-shot Shift, as
        // a character key does; later presses of the cycle keep it.
        if (characters.isNotEmpty) {
          final first = characters.first;
          character = isUpperCase ? upperCaseSingleGrapheme(first) : first;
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
        final time = _now();
        final lastTap = _lastShiftTapTime;
        // The tap that unlocks starts no double tap.
        _lastShiftTapTime = _isCapsLocked ? null : time;
        if (_isCapsLocked) {
          _isShifted = false;
          _isCapsLocked = false;
        } else if (lastTap != null &&
            time.difference(lastTap) < shiftDoubleTapTimeout) {
          // Whatever Shift is now: the first tap turns an automatic Shift off.
          _isCapsLocked = true;
          _isShifted = false;
        } else {
          _isShifted = !_isShifted;
          _isShiftAutomatic = false;
        }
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
            pressTime == null || _now().difference(pressTime) < tappingTerm;
        if (isTap) _armOneShotModifier(effectiveAction);
      case DelayAction():
        break;
      case LayerToAction(:final layerName):
        if (_keymap.layer(layerName) != null) {
          _baseLayerName = layerName;
          _toggledLayers.clear();
          _stickyLayer = null;
          _invalidateLayerCache();
        }
      case LayerToggleAction(:final layerName):
        if (_keymap.layer(layerName) != null) {
          _toggleLayerInternal(layerName);
          _invalidateLayerCache();
        }
      case LayerStickyAction(:final layerName):
        if (_keymap.layer(layerName) != null) {
          _stickyLayer = _stickyLayer == layerName ? null : layerName;
          _invalidateLayerCache();
        }
      case LayerMomentaryAction():
      case TransparentAction():
      case HoldTapAction():
      case BehaviorAction():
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
      case DeviceKeyAction():
      case DeviceKeyChordAction():
      case MouseButtonAction():
      case GamepadButtonAction():
      case GamepadDPadAction():
      case TouchpadClickAction():
        break;
      case UnlistedKeyboardAction():
        throw StateError('Never made.');
    }

    // The Caps Lock key reaches the host by itself.
    if (effectiveAction is! CapsLockAction) {
      _matchTargetCapsLock(wasCapsLocked: initialIsCapsLocked);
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

    final outerShiftRequest = _shiftRequest;
    _shiftRequest = null;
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
    if (_disposed) return;
    final shiftRequest = _shiftRequest;
    _shiftRequest = shiftRequest ?? outerShiftRequest;

    final isTextKey =
        effectiveAction is CharacterAction ||
        effectiveAction is MultiTapAction ||
        effectiveAction is MacroAction ||
        effectiveAction is MacroSequenceAction;
    final keepStickyShift =
        (_shouldLatchModifiers && preEmitShiftFromModifier) ||
        _oneShotLatched.contains(ModifierType.shift);
    final consumeShift =
        preEmitIsShifted &&
        !preEmitIsCapsLocked &&
        !keepStickyShift &&
        !_isModifierHeld(ModifierType.shift);

    if (isTextKey && consumeShift) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    if (!_shouldLatchModifiers &&
        effectiveAction is TabAction &&
        consumeShift) {
      _isShifted = false;
      _shiftFromModifierAction = false;
    }
    if (!_shouldLatchModifiers &&
        (isTextKey ||
            effectiveAction is SpaceAction ||
            effectiveAction is EnterAction ||
            effectiveAction is TabAction)) {
      _activeModifiers.removeAll(
        preEmitModifiers.where(
          (type) => !_oneShotLatched.contains(type) && !_isModifierHeld(type),
        ),
      );
    }
    _consumeOneShots(preEmitOneShots, effectiveAction);
    // This key spent its Shift, and a listener wants one for the next.
    if (shiftRequest != null &&
        shiftRequest.value &&
        !_isShifted &&
        !_isCapsLocked) {
      _isShifted = true;
      _isShiftAutomatic = shiftRequest.isAutomatic;
    }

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
    final havePanelsChanged = !const ListEquality<String>().equals(
      initialPanels,
      _panels.stack,
    );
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
        havePanelsChanged;
    if (havePanelsChanged) _panels.emitChange();
    if (stateChanged) _notify();
  }

  /// Goes back to the default layer when [action] is a space and
  /// [shouldReturnToDefaultLayerOnSpace] asks for it.
  void _returnToDefaultLayerAfter(KeyboardAction action) {
    if (!_shouldReturnToDefaultLayerOnSpace ||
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
  Iterable<KeyBinding> get heldMomentaryKeys =>
      _momentaryStack.map((held) => held.key);

  Timer? _shiftLongPressTimer;

  /// The Shift key held down now, or null.
  _HeldShift? _heldShift;

  /// Whether holding Shift already did something, so its lift is no tap.
  bool get isShiftHoldFinished =>
      _shiftLongPressFired || (_heldShift?.isApplied ?? false);

  /// Turns Shift on for as long as its key is held, because [other] goes down
  /// meanwhile.
  ///
  /// Returns whether Shift changed. Capitals that were locked before stay as
  /// they are.
  bool applyHeldShift(KeyBinding other) {
    final held = _heldShift;
    if (_disposed ||
        held == null ||
        held.isApplied ||
        other.action is ShiftAction) {
      return false;
    }
    held.isApplied = true;
    _shiftLongPressTimer?.cancel();
    _shiftLongPressTimer = null;
    _shiftLongPressFired = false;
    if (held.wasCapsLocked) return false;
    // The hold was long enough to lock capitals before the first letter.
    final isCapsLocked = _isCapsLocked;
    _isCapsLocked = false;
    _matchTargetCapsLock(wasCapsLocked: isCapsLocked);
    _holdModifier(held.key, ModifierType.shift, held.slotId);
    _isShifted = true;
    _isShiftAutomatic = false;
    _syncShiftModifier();
    _notify();
    return true;
  }

  /// Ends what [applyHeldShift] started, on the lift of the Shift [key].
  void _releaseHeldShift(KeyBinding key) {
    final held = _heldShift;
    if (held == null || !identical(held.key, key)) return;
    _heldShift = null;
    if (!_removeHeldModifierEntry(key, held.slotId) ||
        _isModifierHeld(ModifierType.shift)) {
      return;
    }
    // A letter still down was pressed under Shift, so Shift waits for it as a
    // tapped one does.
    final isTyping = _pressedBindings.value.any(
      (pressed) =>
          pressed.action is CharacterAction || pressed.action is MultiTapAction,
    );
    if (isTyping) return;
    _isShifted = held.automaticShift ?? false;
    _isShiftAutomatic = _isShifted;
    _shiftFromModifierAction = false;
    _syncShiftModifier();
    _notify();
  }

  void _pushMomentary(KeyBinding key, String layerName, String? slotId) {
    if (_keymap.layer(layerName) == null) return;
    final isHeldAlready = _momentaryStack.any(
      (held) => identical(held.key, key) && held.slotId == slotId,
    );
    if (isHeldAlready) return;
    _momentaryStack.add((key: key, slotId: slotId));
    _invalidateLayerCache();
    _notify();
  }

  void _popMomentary(KeyBinding key, String? slotId) {
    final index = _momentaryStack.lastIndexWhere(
      (held) => _isHeldBy(held.key, held.slotId, key, slotId),
    );
    if (index == -1) return;
    _momentaryStack.removeAt(index);
    _invalidateLayerCache();
    _notify();
  }

  /// Whether a hold of [heldKey] on [heldSlotId] ends with a release of [key]
  /// on [slotId]. A release that names no slot ends any hold of its key.
  static bool _isHeldBy(
    KeyBinding heldKey,
    String? heldSlotId,
    KeyBinding key,
    String? slotId,
  ) =>
      identical(heldKey, key) &&
      (slotId == null || heldSlotId == null || heldSlotId == slotId);

  /// Starts [holdAction], the hold part of a [HoldTapAction] key held past its
  /// tapping term.
  void activateHold(
    KeyBinding key,
    KeyboardAction holdAction, {
    String? slotId,
  }) {
    if (_disposed) return;
    if (_isDeviceCapable(holdAction)) {
      switch (holdAction) {
        case LayerMomentaryAction(:final layerName):
          _pushMomentary(key, layerName, slotId);
        case ShiftAction():
          _holdModifier(key, ModifierType.shift, slotId);
          _isShifted = true;
          _isShiftAutomatic = false;
          _isCapsLocked = false;
          _syncShiftModifier();
          _notify();
        case ModifierAction(:final type) || OneShotModifierAction(:final type):
          _holdModifier(key, type, slotId);
          final changed = _activeModifiers.add(type);
          if (type == ModifierType.shift) {
            _isShifted = true;
            _isShiftAutomatic = false;
            _isCapsLocked = false;
          }
          _syncShiftModifier();
          if (changed || type == ModifierType.shift) _notify();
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
        _pushMomentary(key, layerName, slotId);
      case ModifierAction(:final type) || OneShotModifierAction(:final type):
        _holdModifier(key, type, slotId);
        final changed = _activeModifiers.add(type);
        if (type == ModifierType.shift) {
          _isShifted = true;
          _isShiftAutomatic = false;
          _isCapsLocked = false;
        }
        _syncShiftModifier();
        if (changed || type == ModifierType.shift) _notify();
      default:
        tapBinding(key, actionOverride: holdAction);
    }
  }

  /// Ends what [activateHold] started.
  void releaseHold(
    KeyBinding key,
    KeyboardAction holdAction, {
    String? slotId,
  }) {
    if (_disposed) return;
    switch (holdAction) {
      case LayerMomentaryAction():
        _popMomentary(key, slotId);
      case OneShotModifierAction(:final type):
        if (_removeHeldModifierEntry(key, slotId) &&
            !_isModifierHeld(type) &&
            !_oneShotArmed.contains(type) &&
            !_oneShotLatched.contains(type)) {
          _activeModifiers.remove(type);
          if (type == ModifierType.shift) {
            _isShifted = false;
            _shiftFromModifierAction = false;
          }
          _syncShiftModifier();
          _notify();
        }
      case ModifierAction(:final type):
        final hadHeld = _removeHeldModifierEntry(key, slotId);
        if (hadHeld && !_isModifierHeld(type)) {
          _activeModifiers.remove(type);
          if (type == ModifierType.shift) {
            _isShifted = false;
            _shiftFromModifierAction = false;
          }
          _syncShiftModifier();
          _notify();
        }
      case ShiftAction():
        if (_removeHeldModifierEntry(key, slotId) &&
            !_isModifierHeld(ModifierType.shift)) {
          _isShifted = false;
          _shiftFromModifierAction = false;
          _syncShiftModifier();
          _notify();
        }
      default:
        break;
    }
    _releaseLastDeviceHold(key);
  }

  bool _removeHeldModifierEntry(KeyBinding key, String? slotId) {
    final index = _heldModifiers.lastIndexWhere(
      (held) => _isHeldBy(held.key, held.slotId, key, slotId),
    );
    if (index == -1) return false;
    _heldModifiers.removeAt(index);
    return true;
  }

  /// Reports that [key] went down.
  ///
  /// Starts a `&mo` layer and, unless the output is only emulated devices, the
  /// timer that turns a held
  /// Shift into Caps Lock. A [HoldTapAction] key waits for [activateHold]. The
  /// key is added to [pressedBindings] until its release.
  void pressBinding(
    KeyBinding key, {
    String? behaviorSlotId,
    bool behaviorsNotified = false,
  }) {
    if (_disposed) return;
    // A press resolves unfinished behaviours first, as a key press does in
    // the owner; the owner pre-notifies only to defer this press, and says
    // so with [behaviorsNotified] so it is not told twice.
    if (!behaviorsNotified) {
      interruptBehaviors(other: key, slotId: behaviorSlotId);
    }
    _pressedBindings.press(key);
    if (behaviorSlotId != null) {
      (_pressedBindingSlots[key] ??= []).add(behaviorSlotId);
    }
    _syncPressedKeyIds();
    final action = key.action;
    if (action is LayerMomentaryAction) {
      _pushMomentary(key, action.layerName, behaviorSlotId);
    }

    applyHeldShift(key);
    if (action is ShiftAction && _output != KeyboardOutput.emulatedDevices) {
      _heldShift ??= _HeldShift(
        key,
        slotId: behaviorSlotId,
        wasCapsLocked: _isCapsLocked,
      );
      _shiftLongPressFired = false;
      _shiftLongPressTimer?.cancel();
      _shiftLongPressTimer = Timer(shiftLongPressDuration, () {
        _shiftLongPressFired = true;
        final wasCapsLocked = _isCapsLocked;
        _isCapsLocked = true;
        _matchTargetCapsLock(wasCapsLocked: wasCapsLocked);
        _isShifted = false;
        _shiftFromModifierAction = false;
        _syncShiftModifier();
        _notify();
      });
    }

    if (action is OneShotModifierAction) {
      // Held, a one-shot modifier is a plain held modifier; the tap on
      // release decides whether it also arms for the next key.
      _holdModifier(key, action.type, behaviorSlotId);
      _oneShotPressTimes[key] = _now();
      final changed = _activeModifiers.add(action.type);
      if (action.type == ModifierType.shift) {
        _isShifted = true;
        _isShiftAutomatic = false;
        _isCapsLocked = false;
      }
      _syncShiftModifier();
      if (changed || action.type == ModifierType.shift) _notify();
    }

    _pressDevicePart(key, action);
    if (_stickyLayer case final layerName?) _pressStickyLayers[key] = layerName;
    if (action is ShiftAction && _latchesHostShift) {
      _hostShiftPressTime = _now();
    }

    _emitEvent(LayeredKeyboardEventType.keyDown, key);

    if (action case final BehaviorAction behaviorAction) {
      _behaviorDown(key, behaviorAction.behavior, slotId: behaviorSlotId);
    }
  }

  /// Reports that [key] came up, ending a held layer.
  ///
  /// Removes one press of [key] from [pressedBindings], the one that started
  /// on [slotId] when given.
  void releaseBinding(KeyBinding key, {String? slotId}) {
    if (_disposed) return;
    _pressedBindings.release(key);
    if (_pressedBindingSlots[key] case final slots?) {
      if (slotId == null || !slots.remove(slotId)) slots.removeLast();
      if (slots.isEmpty) _pressedBindingSlots.remove(key);
    }
    _syncPressedKeyIds();
    final action = key.action;
    if (action is LayerMomentaryAction ||
        (action is HoldTapAction && action.hold is LayerMomentaryAction)) {
      _popMomentary(key, slotId);
    }

    if (action is ShiftAction) {
      _shiftLongPressTimer?.cancel();
      _shiftLongPressTimer = null;
      _shiftLongPressFired = false;
      _releaseHeldShift(key);
    }

    if (action is OneShotModifierAction) {
      _oneShotPressTimes.remove(key);
      final type = action.type;
      final hadHeld = _removeHeldModifierEntry(key, slotId);
      if (hadHeld &&
          !_isModifierHeld(type) &&
          !_oneShotArmed.contains(type) &&
          !_oneShotLatched.contains(type)) {
        _activeModifiers.remove(type);
        if (type == ModifierType.shift && !_isCapsLocked) {
          _isShifted = false;
          _shiftFromModifierAction = false;
        }
        _syncShiftModifier();
        _notify();
      }
    }

    _releaseLastDeviceHold(key);
    _pressStickyLayers.remove(key);

    final behaviorRecord = behaviorRecordForBinding(key);
    if (behaviorRecord != null && behaviorRecord.isDown) {
      _behaviorUp(behaviorRecord);
    }

    _emitEvent(LayeredKeyboardEventType.keyUp, key);
  }

  /// Ends a press of the device key [key] that ran no [tapBinding], just before its
  /// [releaseBinding].
  ///
  /// Such a key acts when it goes down, so its effects on the keyboard itself
  /// are left for its lift: a tapped Shift latches and a one-shot layer ends. A
  /// cancelled press skips this.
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
          _now().difference(pressTime) < shiftLongPressDuration ||
          _pressedBindings.value.any(
            (pressed) => typesOnTarget(pressed.action),
          );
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
    _notify();
  }

  /// Whether a Shift tap latches for the next character typed on the host.
  ///
  /// It must, because a tapped Shift holds no key by the time that character
  /// goes out.
  bool get _latchesHostShift =>
      _output == KeyboardOutput.emulatedDevices &&
      _deviceOutput?.targetLayout != null;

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
  void _matchTargetCapsLock({required bool wasCapsLocked}) {
    if (_output != KeyboardOutput.both || _isCapsLocked == wasCapsLocked) {
      return;
    }
    final output = _deviceOutput;
    if (output == null || output.targetLayout == null) return;
    if (output.keyboardLeds.value?.isCapsLock == _isCapsLocked) return;
    _tapDeviceInputs(const [_KeyInput(PhysicalKeyboardKey.capsLock)]);
  }

  /// Reports a long press on a [key] that has no alternates.
  void longPressBinding(KeyBinding key) {
    _emitEvent(LayeredKeyboardEventType.keyLongPress, key);
  }

  /// Reports that the held [key] repeated.
  void repeatBinding(KeyBinding key) {
    if (_output == KeyboardOutput.emulatedDevices &&
        _isDeviceCapable(key.action)) {
      return;
    }
    final resolvedAction = key.resolveTapAction(
      isShifted: _isShifted,
      isShiftAutomatic: _isShiftAutomatic,
    );
    String? character;
    final isExplicitShifted =
        _isShifted &&
        !_isShiftAutomatic &&
        key.shiftedAction != null &&
        resolvedAction == key.shiftedAction;
    if (resolvedAction is CharacterAction) {
      character = !isExplicitShifted && isUpperCase
          ? upperCaseSingleGrapheme(resolvedAction.character)
          : resolvedAction.character;
    } else if (resolvedAction is MultiTapAction &&
        resolvedAction.characters.isNotEmpty) {
      final first = resolvedAction.characters.first;
      character = isUpperCase ? upperCaseSingleGrapheme(first) : first;
    }
    if (resolvedAction is BehaviorAction) return;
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
  bool isDeviceKey(KeyBinding key) => _isDeviceCapable(key.action);

  /// Whether [action] is one of the actions that name a device input directly,
  /// such as `KeyboardAction.deviceKey` or `KeyboardAction.mouseButton`.
  bool isExplicitDeviceAction(KeyboardAction action) =>
      _isExplicitDeviceAction(action) ||
      (action is CustomAction && action.isDeviceAction);

  /// Sends [key] as a synthetic device tap for accessibility activation.
  ///
  /// A key that is not a device key runs its normal tap instead.
  void activateDeviceKey(KeyBinding key) {
    if (_disposed) return;
    final action = key.action;
    if (action is HoldTapAction || action is MacroSequenceAction) {
      tapBindingForOutput(key);
      return;
    }
    // Text is a tap of the keys that type it, wherever the text goes.
    if (typesOnTarget(_resolvedTapAction(key))) {
      tapBinding(key);
      return;
    }
    pressBinding(key);
    if (_output == KeyboardOutput.both && !_isExplicitDeviceAction(action)) {
      tapBinding(key);
    } else {
      completeDevicePress(key);
    }
    _scheduleDevice(minimumTapDuration, () => releaseBinding(key));
  }

  KeyboardAction _resolvedTapAction(KeyBinding key) => key.resolveTapAction(
    isShifted: _isShifted,
    isShiftAutomatic: _isShiftAutomatic,
  );

  /// Sends one tap of [action] through the devices.
  ///
  /// A chord holds all its keys for [minimumTapDuration]. A macro sequence
  /// plays one step after another, and so does text, one character at a time.
  void tapDeviceAction(KeyboardAction action) =>
      _tapDeviceAction(action, includeStructural: true);

  /// Taps [key] once the way the output wants, for hold-taps and for sensors
  /// that tap actions.
  ///
  /// A device key taps the emulated devices for [minimumTapDuration]. With
  /// [KeyboardOutput.both], a device key that also types, such as an arrow,
  /// runs its text tap too. Any other key runs its normal tap.
  void tapBindingForOutput(KeyBinding key) {
    if (_disposed) return;
    final action = key.action;
    final tap = action is HoldTapAction ? action.tap : action;
    final isDevice = _isDeviceCapable(tap);
    final typesText =
        _output == KeyboardOutput.both && !_isExplicitDeviceAction(tap);
    if (!isDevice || typesText || typesOnTarget(tap)) {
      // The tap sends text and macros to the host itself, except a macro under
      // a key that is still down.
      final isSentByTap =
          typesOnTarget(tap) ||
          (tap is MacroSequenceAction && !_pressedBindings.value.contains(key));
      if (isDevice && !isSentByTap) tapDeviceAction(tap);
      tapBinding(key);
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
    final output = _deviceOutput;
    if (output == null) return;
    _hostShiftPressTime = null;
    hold.press(output);
    (_deviceHolds[key] ??= []).add(hold);
  }

  void _releaseLastDeviceHold(KeyBinding key) {
    final holds = _deviceHolds[key];
    if (holds == null || holds.isEmpty) return;
    final hold = holds.removeLast();
    final output = _deviceOutput;
    if (output != null) hold.release(output);
    if (holds.isEmpty) _deviceHolds.remove(key);
  }

  void _tapDeviceInputs(List<_DeviceInput> inputs) {
    final output = _deviceOutput;
    if (output == null) return;
    // Taps of a fast wheel or knob come in the same moment. Overlapping ones
    // would merge into a single press, so each waits for the one before.
    if (_isDeviceTapHeld) {
      _waitingDeviceTaps.add(inputs);
      return;
    }
    final hold = _DeviceHold(inputs)..press(output);
    _isDeviceTapHeld = true;
    _scheduleDevice(minimumTapDuration, () {
      hold.release(output);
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
      final text = _targetTextInputs(action);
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
    final output = _deviceOutput;
    if (output == null) return;
    final hold = _DeviceHold(step as List<_DeviceInput>)..press(output);
    _scheduleDevice(minimumTapDuration, () {
      hold.release(output);
      _runMacroStep(steps, index + 1);
    });
  }

  void _scheduleDevice(Duration delay, void Function() callback) {
    late final Timer timer;
    timer = Timer(delay, () {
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
      if (!_pressedBindings.value.contains(key)) {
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
    final text = _targetTextInputs(action);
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
  List<_DeviceInput>? _targetTextInputs(KeyboardAction action) {
    if (_output == KeyboardOutput.textInput) return null;
    final layout = _deviceOutput?.targetLayout;
    if (layout == null) return null;
    final text = switch (action) {
      CharacterAction(character: final value) => _targetCharacter(value),
      // A multi-tap key types its last character: a host cannot take a
      // shown letter back when the key is pressed again.
      MultiTapAction(:final characters) =>
        characters.isEmpty ? null : _targetCharacter(characters.last),
      // A macro types what it says, as it does in a text field.
      MacroAction(:final value) => value,
      _ => null,
    };
    if (text == null || text.isEmpty) return null;
    final inputs = <_DeviceInput>[];
    for (final character in text.characters) {
      final strokes = _targetStrokes(layout, character);
      if (strokes == null) return null;
      for (final stroke in strokes) {
        inputs.add(_TextInput(stroke));
      }
    }
    return inputs.isEmpty ? null : inputs;
  }

  /// The strokes of [character], whole or else code point by code point.
  static List<TargetKeyStroke>? _targetStrokes(
    TargetKeyboardLayout layout,
    String character,
  ) {
    final whole = layout.strokesFor(character);
    if (whole != null || character.runes.length == 1) return whole;
    final strokes = <TargetKeyStroke>[];
    for (final rune in character.runes) {
      final part = layout.strokesFor(String.fromCharCode(rune));
      if (part == null) return null;
      strokes.addAll(part);
    }
    return strokes;
  }

  /// [character] as the host types it, which is upper case while the local
  /// Shift is on.
  ///
  /// Caps Lock is the host's: with it on the host flips letters itself, and a
  /// Shift would flip them back.
  String _targetCharacter(String character) {
    if (character.length != 1 || !isUpperCase || isCapsLockShown) {
      return character;
    }
    final upper = character.toUpperCase();
    return upper.length == 1 ? upper : character;
  }

  /// Whether [action] types text on the emulated keyboard's host.
  ///
  /// That needs a host layout that can type every character of the action.
  bool typesOnTarget(KeyboardAction action) =>
      _targetTextInputs(action) != null;

  /// The device inputs of [action] that need this controller's sensors.
  List<_DeviceInput>? _explicitDeviceInputsFor(KeyboardAction action) {
    if (action is CustomAction && action.isDeviceAction) {
      // A custom device action reaches the output only when the output
      // includes devices; in text input it is an ordinary custom action.
      if (_output == KeyboardOutput.textInput) return null;
      return [_CustomActionInput(action)];
    }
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
        DeviceKeyAction(:final key) => [_KeyInput(key)],
        DeviceKeyChordAction(:final keys) when keys.isNotEmpty => [
          _ChordInput(keys),
        ],
        MouseButtonAction(:final button) => [_MouseButtonInput(button)],
        GamepadButtonAction(:final button) => [_GamepadButtonInput(button)],
        GamepadDPadAction(:final direction) => [_DPadInput(direction)],
        _ => null,
      };

  /// Ctrl and the key that has [letter] on the target's layout, or [usKey]
  /// without a layout and on one that has no such letter, such as a Russian
  /// one, whose target reads shortcuts by position.
  _DeviceInput _shortcut(String letter, PhysicalKeyboardKey usKey) {
    final strokes = _deviceOutput?.targetLayout?.strokesFor(letter);
    final stroke = strokes != null && strokes.length == 1
        ? strokes.single
        : null;
    final isPlain = stroke != null && !stroke.isShifted && !stroke.isAltGr;
    return _ChordInput([
      PhysicalKeyboardKey.controlLeft,
      isPlain ? stroke.key : usKey,
    ]);
  }

  /// The table from structural actions to device keys.
  ///
  /// The Ctrl chords assume a Windows or Linux host, where Ctrl is the
  /// shortcut modifier.
  List<_DeviceInput>? _structuralInputsFor(KeyboardAction action) {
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
      SelectAllAction() => [_shortcut('a', PhysicalKeyboardKey.keyA)],
      UndoAction() => [_shortcut('z', PhysicalKeyboardKey.keyZ)],
      RedoAction() => [_shortcut('y', PhysicalKeyboardKey.keyY)],
      CutAction() => [_shortcut('x', PhysicalKeyboardKey.keyX)],
      CopyAction() => [_shortcut('c', PhysicalKeyboardKey.keyC)],
      PasteAction() => [_shortcut('v', PhysicalKeyboardKey.keyV)],
      _ => null,
    };
  }

  bool _isDeviceCapable(KeyboardAction action) {
    if (action is CustomAction && action.isDeviceAction) {
      return _output != KeyboardOutput.textInput;
    }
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
                _targetTextInputs(action) != null);
    }
  }

  static bool _isExplicitDeviceAction(KeyboardAction action) =>
      action is DeviceKeyAction ||
      action is DeviceKeyChordAction ||
      action is MouseButtonAction ||
      action is GamepadButtonAction ||
      action is GamepadDPadAction ||
      action is TouchpadClickAction;

  void _warnIfDropped(KeyboardAction action) {
    if (_output != KeyboardOutput.emulatedDevices) return;
    final hasLayout = _deviceOutput?.targetLayout != null;
    final reason = switch (action) {
      CharacterAction(character: final value) || MacroAction(:final value) =>
        hasLayout
            ? 'the host layout cannot type "$value"'
            : 'characters need a host layout on the device output',
      MultiTapAction(:final characters) =>
        hasLayout
            ? 'the host layout cannot type '
                  '"${characters.isEmpty ? '' : characters.last}"'
            : 'characters need a host layout on the device output',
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

  /// Throws an [ArgumentError] when [key] is not a real HID usage.
  ///
  /// Rejected are page 0, Flutter's game-button page 5 and the reserved
  /// Keyboard page error codes.
  static void _validateDeviceKey(PhysicalKeyboardKey key) {
    final usage = key.usbHidUsage;
    final page = usage >> 16;
    if (page == 0x0000) {
      throw ArgumentError.value(key, 'key', 'has HID usage page 0');
    }
    if (page == 0x0005) {
      throw ArgumentError.value(
        key,
        'key',
        'is a Flutter game button, not a keyboard key',
      );
    }
    if (usage >= 0x00070000 && usage <= 0x00070003) {
      throw ArgumentError.value(
        key,
        'key',
        'is a reserved Keyboard page error code',
      );
    }
  }

  /// Validates that every binding's device actions have their device.
  static void _validateDeviceActions(Keymap keymap, DeviceOutput? output) {
    void validate(KeyboardAction action) {
      switch (action) {
        case HoldTapAction(:final tap, :final hold):
          validate(tap);
          validate(hold);
        case MacroSequenceAction(:final actions):
          actions.forEach(validate);
        case DeviceKeyAction(:final key):
          _validateDeviceKey(key);
        case DeviceKeyChordAction(:final keys):
          if (keys.isEmpty) {
            throw ArgumentError.value(
              keys,
              'KeyboardAction.deviceKeyChord',
              'needs at least one key',
            );
          }
          keys.forEach(_validateDeviceKey);
        case MouseButtonAction():
          if (output == null || output.mouseButtonCount == 0) {
            throw StateError(
              'KeyboardAction.mouseButton needs a mouse. '
              'Give the controller a DeviceOutput with one.',
            );
          }
        case GamepadButtonAction():
        case GamepadDPadAction():
          if (output == null || !output.hasGamepad) {
            throw StateError(
              '${action.runtimeType} needs a gamepad. '
              'Give the controller a DeviceOutput with one.',
            );
          }
        case TouchpadClickAction():
          if (output == null ||
              (!output.hasTouchpad && output.mouseButtonCount == 0)) {
            throw StateError(
              'KeyboardAction.touchpadClick needs a touchpad, or a mouse to '
              'click. Give the controller a DeviceOutput with one.',
            );
          }
        case MultiTapAction():
          // Text, like a character key: it needs no device of its own.
          break;
        default:
          break;
      }
    }

    for (final layer in keymap.layers) {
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
    for (final combo in keymap.combos) {
      validate(combo.binding.action);
      final shifted = combo.binding.shiftedAction;
      if (shifted != null) validate(shifted);
      for (final alternate in combo.binding.alternates) {
        validate(alternate.action);
      }
    }
  }

  /// Validates that every sensor binding has the device it drives.
  ///
  /// Bindings name devices like keys do, so one that moves a gamepad axis needs
  /// a gamepad with that axis, and one that scrolls needs a mouse with the
  /// wheel it turns.
  static void _validateDeviceSensors(Keymap keymap, DeviceOutput? output) {
    void requireDevice(bool hasDevice, String what, String device) {
      if (hasDevice) return;
      throw StateError(
        '$what needs a ${device.toLowerCase()}. '
        'Give the controller a DeviceOutput with one.',
      );
    }

    void requireAxis(AuxiliaryAxis? axis, String what) {
      if (axis == null) return;
      requireDevice(output?.hasGamepad ?? false, what, 'Gamepad');
      if (output?.auxiliaryAxis(axis) == null) {
        throw StateError(
          '$what needs the ${axis.name} auxiliary axis. '
          'Declare it on the controller\'s DeviceOutput.',
        );
      }
    }

    void validate(String what, KeyboardSensor? sensor, SensorBinding binding) {
      final hasMouse = (output?.mouseButtonCount ?? 0) > 0;
      final hasTouchpad = output?.hasTouchpad ?? false;
      switch (binding) {
        case LeftStickMotionBinding() ||
            RightStickMotionBinding() ||
            LeftTriggerMotionBinding() ||
            RightTriggerMotionBinding():
          requireDevice(output?.hasGamepad ?? false, what, 'Gamepad');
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
              !(output?.hasHorizontalWheel ?? false)) {
            throw StateError(
              '$what scrolls sideways, which needs a mouse with a horizontal '
              'wheel. Give the controller a DeviceOutput whose mouse has one.',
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
            CustomSensorBinding() ||
            NoSensorBinding():
          break;
        case UnlistedSensorBinding():
          throw StateError('Never made.');
        case UnlistedMotionBinding():
          throw StateError('Never made.');
      }
    }

    for (final layer in keymap.layers) {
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
  Keymap get keymap => _keymap;

  set keymap(Keymap value) {
    if (_disposed) return;
    value.validate();
    _validateDeviceActions(value, _deviceOutput);
    _validateDeviceSensors(value, _deviceOutput);
    _notifyOnce(() {
      // What the old keymap started ends while its layers are still there:
      // buffered combo keys are dropped as if never pressed, and a held combo
      // gets its release.
      _comboEngine.reset();
      releaseAllKeys();
      if (!_disposed) _cancelAllBehaviorPresses();
      if (!_disposed) _changeKeymap(value);
    });
  }

  void _changeKeymap(Keymap value) {
    _keymap = value;
    _baseLayerName = value.defaultLayerName;
    _toggledLayers.clear();
    _stickyLayer = null;
    _momentaryStack.clear();
    _invalidateLayerCache();
    _heldModifiers.clear();
    _heldShift = null;
    // A panel belongs to the keyboard it was opened on: another keymap may not
    // have the layers or keys it was built for, so it closes instead of
    // silently staying open.
    final havePanelsChanged = _panels.clearSilent();
    _clearRedirect();
    _isShifted = false;
    _isShiftAutomatic = false;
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
    _focusedBinding = null;
    _virtualFocusSlotId = null;
    // Listeners hear about it from here on, when all of it is new.
    _virtualFocusChanges.value = null;
    if (havePanelsChanged) _panels.emitChange();
    _notify();
  }

  /// The top layer, with its transparent keys (`&trans`) filled in from the
  /// layers below.
  ///
  /// A transparent key falls through to the same id lower in the stack: its
  /// own [KeyBinding.fallThroughId], or its slot id when it has none. A slot with no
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

    final resolvedBindings = <String, KeyBinding>{};
    if (layout != null) {
      for (final slotId in layout.keyIds) {
        final binding = topLayer.bindings[slotId];
        if (binding == null) continue;
        resolvedBindings[slotId] = binding.action is TransparentAction
            ? _resolveTransparentSlot(layers, slotId, binding)
            : binding;
      }
      for (final MapEntry(key: id, value: binding)
          in topLayer.bindings.entries) {
        if (resolvedBindings.containsKey(id)) continue;
        resolvedBindings[id] = binding.action is TransparentAction
            ? _resolveTransparentSlot(layers, id, binding)
            : binding;
      }
    } else {
      resolvedBindings.addAll(topLayer.bindings);
    }

    final layer = KeyboardLayer(
      name: topLayer.name,
      layoutId: topLayer.layoutId,
      bindings: Map<String, KeyBinding>.unmodifiable(resolvedBindings),
      sensorBindings: topLayer.sensorBindings,
      showKeyHints: topLayer.showKeyHints,
      semanticLabel: topLayer.semanticLabel,
    );
    _cachedResolvedLayer = layer;
    return layer;
  }

  KeyBinding _resolveTransparentSlot(
    List<String> layers,
    String slotId,
    KeyBinding topBinding,
  ) {
    // A key with an id is found by id, so layers may arrange their keys
    // differently.
    var id = topBinding.fallThroughId;
    for (var i = layers.length - 2; i >= 0; i--) {
      final lower = _keymap.layer(layers[i]);
      if (lower == null) continue;
      final candidate = id == null
          ? lower.bindings[slotId]
          : _keyWithId(lower, id);
      if (candidate == null) continue;
      if (candidate.action is TransparentAction) {
        // A lower layer may redirect this slot to another id.
        if (id == null && candidate.fallThroughId != null) {
          id = candidate.fallThroughId;
        }
        continue;
      }
      return candidate;
    }
    return const KeyBinding.noop();
  }

  /// The first real key of [layer] with [id], in reading order. Transparent
  /// keys are skipped, so a match never hides a real key further along the
  /// layer.
  KeyBinding? _keyWithId(KeyboardLayer layer, String id) {
    final layout = _keymap.layoutFor(layer.layoutId);
    if (layout == null) return null;
    for (final slotId in layout.keyIds) {
      final key = layer.bindings[slotId];
      if (key != null &&
          key.fallThroughId == id &&
          key.action is! TransparentAction) {
        return key;
      }
    }
    return null;
  }

  /// Makes [layerName] the base layer and clears toggled and sticky layers,
  /// like a `&to` key.
  void switchLayer(String layerName) {
    if (_disposed) return;
    if (_keymap.layer(layerName) == null) return;
    if (layerName == _baseLayerName &&
        _toggledLayers.isEmpty &&
        _stickyLayer == null) {
      return;
    }
    _baseLayerName = layerName;
    _toggledLayers.clear();
    _stickyLayer = null;
    _invalidateLayerCache();
    _notify();
  }

  KeyBinding? _focusedBinding;

  /// The key that has focus under remote or D-pad navigation.
  KeyBinding? get focusedBinding => _focusedBinding;

  set focusedBinding(KeyBinding? value) {
    if (_disposed) return;
    if (identical(_focusedBinding, value)) return;
    _focusedBinding = value;
    _notify();
  }

  /// Moves focus from [previous] to [next] during a build, without notifying.
  void replaceFocusedBinding(KeyBinding previous, KeyBinding? next) {
    if (!identical(_focusedBinding, previous)) return;
    _focusedBinding = next;
  }

  /// The slot virtual focus is on, if any.
  ///
  /// The D-pad typing of `LayeredKeyboardInput` moves it, and
  /// [focusedBinding] follows it, so the key appears focused without
  /// taking focus from the text field.
  String? _virtualFocusSlotId;

  /// The slot virtual focus is on, if any.
  ///
  /// It is null when no key is virtually focused. A keymap change clears
  /// it, because the new keymap may have no key in that slot.
  String? get virtualFocusSlotId => _virtualFocusSlotId;

  final ValueNotifier<String?> _virtualFocusChanges = ValueNotifier<String?>(
    null,
  );

  /// Fires whenever [virtualFocusSlotId] changes.
  ///
  /// The keys listen to it to repaint their focus look without a real focus
  /// change.
  ValueListenable<String?> get virtualFocusChanges => _virtualFocusChanges;

  /// Moves virtual focus to [slotId], whose key is [binding], or clears it.
  ///
  /// [focusedBinding] becomes [binding], so the controller reports the key
  /// the D-pad is on. Listeners are told only when the slot changed.
  void setVirtualFocus(String? slotId, KeyBinding? binding) {
    if (_disposed) return;
    _focusedBinding = binding;
    if (_virtualFocusSlotId == slotId) return;
    _virtualFocusSlotId = slotId;
    _virtualFocusChanges.value = slotId;
    _notify();
  }

  int _dimmedPopupCount = 0;

  /// Whether an alternates popup is open that calls for dimming the keyboard.
  bool get shouldDim => _dimmedPopupCount > 0;

  /// Counts a popup that dims the keyboard.
  void incrementDimmedPopupCount() {
    _dimmedPopupCount++;
    if (_dimmedPopupCount == 1) _notify();
  }

  /// Uncounts a popup that dimmed the keyboard.
  void decrementDimmedPopupCount() {
    if (_disposed) return;
    _dimmedPopupCount--;
    if (_dimmedPopupCount < 0) _dimmedPopupCount = 0;
    if (_dimmedPopupCount == 0) _notify();
  }
}

/// The keys that are down, counted, as a read-only listenable.
///
/// It is not a `ValueNotifier` so callers cannot set the value. Each press
/// counts, so a key held twice is removed once per release.
class _PressedBindings extends ChangeNotifier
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

  /// How many presses hold [key].
  int countOf(KeyBinding key) => _counts[key] ?? 0;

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

/// A Shift key that is held down.
class _HeldShift {
  _HeldShift(this.key, {required this.slotId, required this.wasCapsLocked});

  final KeyBinding key;
  final String? slotId;

  /// Whether capitals were locked when it went down.
  final bool wasCapsLocked;

  /// Whether another key was pressed under it.
  bool isApplied = false;

  /// What automatic Shift asked for since then, for the lift.
  bool? automaticShift;
}

/// One device input of a press, released exactly as it was sent.
abstract interface class _DeviceInput {
  void press(DeviceOutput output);

  void release(DeviceOutput output);
}

final class _KeyInput implements _DeviceInput {
  const _KeyInput(this.key);

  final PhysicalKeyboardKey key;

  @override
  void press(DeviceOutput output) => output.pressKey(key);

  @override
  void release(DeviceOutput output) => output.releaseKey(key);
}

/// One stroke of a text, typed as the host key that types it.
final class _TextInput implements _DeviceInput {
  const _TextInput(this.stroke);

  final TargetKeyStroke stroke;

  @override
  void press(DeviceOutput output) {
    if (stroke.isAltGr) output.pressKey(PhysicalKeyboardKey.altRight);
    if (stroke.isShifted) output.pressKey(PhysicalKeyboardKey.shiftLeft);
    output.pressKey(stroke.key);
  }

  @override
  void release(DeviceOutput output) {
    output.releaseKey(stroke.key);
    if (stroke.isShifted) output.releaseKey(PhysicalKeyboardKey.shiftLeft);
    if (stroke.isAltGr) output.releaseKey(PhysicalKeyboardKey.altRight);
  }
}

final class _ChordInput implements _DeviceInput {
  const _ChordInput(this.keys);

  final List<PhysicalKeyboardKey> keys;

  @override
  void press(DeviceOutput output) {
    for (final key in keys) {
      output.pressKey(key);
    }
  }

  @override
  void release(DeviceOutput output) {
    for (final key in keys.reversed) {
      output.releaseKey(key);
    }
  }
}

final class _MouseButtonInput implements _DeviceInput {
  const _MouseButtonInput(this.button);

  final MouseButton button;

  @override
  void press(DeviceOutput output) => output.pressMouseButton(button);

  @override
  void release(DeviceOutput output) => output.releaseMouseButton(button);
}

final class _GamepadButtonInput implements _DeviceInput {
  const _GamepadButtonInput(this.button);

  final GamepadButton button;

  @override
  void press(DeviceOutput output) => output.pressGamepadButton(button);

  @override
  void release(DeviceOutput output) => output.releaseGamepadButton(button);
}

final class _DPadInput implements _DeviceInput {
  const _DPadInput(this.direction);

  final DPadDirection direction;

  @override
  void press(DeviceOutput output) => output.pressDPad(direction);

  @override
  void release(DeviceOutput output) => output.releaseDPad(direction);
}

/// One press of a custom device action, released exactly as it was sent.
final class _CustomActionInput implements _DeviceInput {
  const _CustomActionInput(this.action);

  final CustomAction action;

  @override
  void press(DeviceOutput output) =>
      output.handleCustomAction(action, isDown: true);

  @override
  void release(DeviceOutput output) =>
      output.handleCustomAction(action, isDown: false);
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
  void press(DeviceOutput output) {
    final engine = _engines.touchpadEngine;
    if (engine != null && engine.pressClick()) {
      _engine = engine;
      return;
    }
    if (output.hasTouchpad) {
      output.setTouchpadButton(true);
      _fallbackTouchpad = true;
    } else {
      output.pressMouseButton(MouseButton.left);
      _fallbackButton = MouseButton.left;
    }
  }

  @override
  void release(DeviceOutput output) {
    final engine = _engine;
    if (engine != null) {
      _engine = null;
      engine.releaseClick();
      return;
    }
    if (_fallbackTouchpad) {
      _fallbackTouchpad = false;
      output.setTouchpadButton(false);
      return;
    }
    final button = _fallbackButton;
    if (button == null) return;
    _fallbackButton = null;
    output.releaseMouseButton(button);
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
  void press(DeviceOutput output) {
    final engine = _engines.pointingStickEngine;
    if (engine != null && engine.pressMiddle()) {
      _engine = engine;
      _isHeld = true;
      return;
    }
    output.pressMouseButton(MouseButton.middle);
    _isHeld = true;
  }

  @override
  void release(DeviceOutput output) {
    if (!_isHeld) return;
    _isHeld = false;
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      engine.releaseMiddle();
      return;
    }
    output.releaseMouseButton(MouseButton.middle);
  }
}

/// The device inputs of one press, in the order they went down.
final class _DeviceHold {
  _DeviceHold(this.inputs);

  final List<_DeviceInput> inputs;

  void press(DeviceOutput output) {
    for (final input in inputs) {
      input.press(output);
    }
  }

  void release(DeviceOutput output) {
    for (final input in inputs.reversed) {
      input.release(output);
    }
  }
}

/// One unfinished behaviour press, as its key session sees it.
///
/// The runtime keeps it from the press until the state finishes or the
/// press is cancelled, across the releases of a tap-dance in between.
@internal
class BehaviorPressRecord {
  BehaviorPressRecord._({
    required this.binding,
    required this.behavior,
    required this.slotKey,
    required this.shared,
  });

  /// The key whose press this is.
  KeyBinding binding;

  /// The behaviour driving the press.
  final KeyBehavior behavior;

  /// The shared-state key: the binding's slot id, or its hash without one.
  final String slotKey;

  /// The state spanning presses of this key.
  final Map<Object, Object?> shared;

  /// The per-press state.
  late KeyBehaviorState state;

  /// The context handed to [state].
  late KeyBehaviorContext context;

  /// Whether the key is physically down.
  bool isDown = false;

  /// Whether the press finished or was cancelled.
  bool isFinished = false;

  /// Whether the state asked to defer the other key at its interruption.
  bool defersOther = false;

  /// The timers armed through the context, by id.
  final Map<Object, Timer> timers = {};

  /// The actions pressed through the context and not yet released.
  final List<KeyboardAction> pressedActions = [];

  /// The alternate the context previews on the key, if any.
  KeyAlternate? previewAlternate;

  /// Tells the key session that [previewAlternate] changed.
  void Function()? onPreviewChanged;

  /// Runs when the press finishes or is cancelled.
  final List<void Function()> finishCallbacks = [];

  /// The feedback of the touch that started the press, when known.
  KeyboardFeedback? feedback;
}

/// The context of one [BehaviorPressRecord] over its runtime.
final class _BehaviorContext extends KeyBehaviorContext {
  _BehaviorContext(this._runtime, this._record);

  final KeyboardRuntime _runtime;
  final BehaviorPressRecord _record;

  bool get _usable => !_record.isFinished && !_runtime._disposed;

  @override
  void tap(KeyboardAction action) {
    if (!_usable) return;
    _runtime._validateBehaviorEmission(action);
    _runtime.tapBinding(_record.binding, actionOverride: action);
  }

  @override
  void press(KeyboardAction action) {
    if (!_usable) return;
    _runtime._validateBehaviorEmission(action);
    _record.pressedActions.add(action);
    _runtime.activateHold(_record.binding, action);
  }

  @override
  void release(KeyboardAction action) {
    if (!_usable) return;
    _record.pressedActions.remove(action);
    _runtime.releaseHold(_record.binding, action);
  }

  @override
  void startTimer(Object id, Duration duration) {
    if (!_usable) return;
    _record.timers.remove(id)?.cancel();
    late final Timer timer;
    timer = Timer(duration, () {
      _record.timers.remove(id);
      if (!_usable) return;
      _record.state.onTimer(_record.context, id);
    });
    _record.timers[id] = timer;
  }

  @override
  void cancelTimer(Object id) {
    _record.timers.remove(id)?.cancel();
  }

  @override
  KeyboardClock get clock => _runtime.now;

  @override
  String get currentLayerName => _runtime.currentLayerName;

  @override
  bool get isShifted => _runtime.isShifted;

  @override
  bool get isCapsLocked => _runtime.isCapsLocked;

  @override
  Set<ModifierType> get activeModifiers => _runtime.activeModifiers;

  @override
  bool get isPrivate => _runtime.isPrivate;

  @override
  KeyBinding get binding => _record.binding;

  @override
  Duration get tappingTerm => _runtime.tappingTerm;

  @override
  void showAlternate(KeyAlternate? alternate) {
    _record.previewAlternate = alternate;
    _record.onPreviewChanged?.call();
  }

  @override
  void feedback(KeyboardFeedbackEvent event) {
    _record.feedback?.perform(event);
  }

  @override
  void announce(String message) => _runtime._announceBehavior(message);

  @override
  void finish() => _runtime._finishBehaviorRecord(_record);

  @override
  Map<Object, Object?> get sharedState => _record.shared;

  @override
  void resetShared() => _record.shared.clear();

  @override
  void deferOtherKey() {
    _record.defersOther = true;
  }
}

/// The host of a press that code started: no widget, no popups, no
/// feedback, and no place to slide to. The press itself is a normal
/// [KeyPressSession]; only these answers differ.
class _CodePressHost implements KeyPressHost {
  _CodePressHost(this._runtime);

  final KeyboardRuntime _runtime;

  @override
  bool get isAttached => !_runtime._disposed;

  @override
  KeyboardTheme get theme => KeyboardTheme.materialLight;

  @override
  double get scaleFactor => 1.0;

  @override
  Rect? get keycapGlobalRect => null;

  @override
  Offset? keycapLocalPosition(Offset globalPosition) => null;

  @override
  ({Offset origin, Size size, double topInset}) get popupHostSpace =>
      (origin: Offset.zero, size: Size.zero, topInset: 0.0);

  @override
  bool get enableSpacebarTrackpad => false;

  @override
  bool get enableAlternateSlide => false;

  @override
  double get alternateSlideThreshold => KeyPressSession.alternateSlideThreshold;

  @override
  KeyboardFeedback get feedback => KeyboardFeedback.none;

  @override
  bool get isUpperCase => _runtime.isUpperCase;

  @override
  bool get enableFocusNavigation => false;

  @override
  AlternatePopupOrientation get alternatePopupOrientation =>
      AlternatePopupOrientation.horizontal;

  @override
  void showPressPopup({KeyAlternate? alternate}) {}

  @override
  void removePressPopup() {}

  @override
  void showAlternatePopup({
    required KeyBinding owner,
    required List<KeyAlternate> alternates,
    required int highlightedIndex,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    required bool isUpperCase,
    required bool enableFocusNavigation,
    required AlternatePopupOrientation orientation,
  }) {}

  @override
  bool hasAlternatePopup(KeyBinding owner) => false;

  @override
  void updateAlternateHighlight(KeyBinding owner, int highlightedIndex) {}

  @override
  void hideAlternatePopup(KeyBinding owner) {}

  @override
  void updateVisuals() {}
}
