import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show
        AuxiliaryAxis,
        DeviceOutput,
        DPadDirection,
        GamepadAxis,
        GamepadButton,
        TargetKeyboardLayout,
        KeyboardLeds,
        MouseButton;

import 'emulated_device_event.dart';
import 'emulated_gamepad.dart';
import 'emulated_keyboard.dart';
import 'emulated_mouse.dart';
import 'emulated_touchpad.dart';
import 'emulation_time.dart';
import 'engines/hat_switch_composer.dart';

/// A set of emulated input devices that on-screen controls drive.
///
/// Every device behaves like real hardware: it keeps a state, emits edges only
/// on real changes, and maps onto a HID report later. The devices are:
///
/// - a keyboard, always present
/// - a mouse, when [EmulatedDevices.new] gets a mouse config
/// - a gamepad, when it gets a gamepad config
/// - a touchpad, when it gets a touchpad config
///
/// Input comes from [EmulatedInputSource]s, which [attach] creates. Read the
/// device snapshots through the device getters, and listen to the edges with
/// [addEventListener].
///
/// ```dart
/// final devices = EmulatedDevices(
///   mouse: const EmulatedMouseConfig(buttons: 5),
/// );
/// final source = devices.attach();
/// devices.addEventListener(print);
/// source.pressMouseButton(MouseButton.left);
/// source.releaseMouseButton(MouseButton.left);
/// devices.dispose();
/// ```
///
/// A source that is detached releases what it holds, so a controller can
/// dispose without leaving a key pressed. [releaseAll] does the same for every
/// source at once, such as when the app is paused.
class EmulatedDevices {
  /// Creates the devices named by the configs.
  ///
  /// A null config leaves that device out; the keyboard defaults to
  /// [EmulatedKeyboardConfig]. [rumble] receives gamepad rumble commands, and
  /// [clock] and [scheduler] drive time-based behaviour such as rumble
  /// timeouts. Pass a fake clock and scheduler from
  /// `package:flutter_layered_keyboard_devices/testing.dart` as both in tests.
  EmulatedDevices({
    EmulatedKeyboardConfig keyboard = const EmulatedKeyboardConfig(),
    EmulatedMouseConfig? mouse,
    EmulatedGamepadConfig? gamepad,
    EmulatedTouchpadConfig? touchpad,
    RumbleFeedback rumble = RumbleFeedback.none,
    EmulationClock? clock,
    EmulationScheduler? scheduler,
  }) : _clock = clock ?? SystemEmulationClock(),
       _scheduler = scheduler ?? const SystemEmulationScheduler() {
    _keyboard = EmulatedKeyboard(config: keyboard);
    _mouse = mouse == null ? null : EmulatedMouse(config: mouse);
    _gamepad = gamepad == null
        ? null
        : EmulatedGamepad(
            config: gamepad,
            rumble: rumble,
            scheduler: _scheduler,
          );
    _touchpad = touchpad == null
        ? null
        : EmulatedTouchpad(config: touchpad, clock: _clock, emitFrame: _emit);
    _keyboard.state.addListener(_syncTargetLeds);
  }

  final ValueNotifier<KeyboardLeds?> _targetLeds = ValueNotifier(null);

  void _syncTargetLeds() {
    final leds = _keyboard.state.value.targetLeds;
    if (_targetLeds.value != leds) _targetLeds.value = leds;
  }

  final EmulationClock _clock;
  final EmulationScheduler _scheduler;
  late final EmulatedKeyboard _keyboard;
  late final EmulatedMouse? _mouse;
  late final EmulatedGamepad? _gamepad;
  late final EmulatedTouchpad? _touchpad;
  final List<void Function(EmulatedDeviceEvent)> _eventListeners = [];
  final Queue<EmulatedDeviceEvent> _eventQueue = Queue();
  final Set<EmulatedInputSource> _sources = {};
  final _PressRegistry<PhysicalKeyboardKey> _keyPresses = _PressRegistry();
  final _PressRegistry<MouseButton> _mousePresses = _PressRegistry();
  final _PressRegistry<GamepadButton> _gamepadPresses = _PressRegistry();
  final _PressRegistry<DPadDirection> _dPadPresses = _PressRegistry();
  final Map<_FixedAxis, EmulatedInputSource> _fixedAxisOwners = {};
  final Map<AuxiliaryAxis, EmulatedInputSource> _auxiliaryAxisOwners = {};
  final Set<EmulatedInputSource> _touchpadButtonHolders = {};
  bool _isDelivering = false;
  bool _isDisposing = false;
  bool _isDisposed = false;

  /// The scheduler that runs time-based emulation, such as rumble timeouts.
  EmulationScheduler get scheduler => _scheduler;

  /// The monotonic clock the emulation timestamps with.
  EmulationClock get clock => _clock;

  /// The keyboard. It is always present.
  EmulatedKeyboard get keyboard => _keyboard;

  /// The mouse, or null when this device set has none.
  EmulatedMouse? get mouse => _mouse;

  /// The gamepad, or null when this device set has none.
  EmulatedGamepad? get gamepad => _gamepad;

  /// The touchpad, or null when this device set has none.
  EmulatedTouchpad? get touchpad => _touchpad;

  /// Attaches a new input source.
  ///
  /// Every controller or standalone control gets its own source, so detaching
  /// one does not disturb the other. Throws a [StateError] after [dispose].
  EmulatedInputSource attach() {
    if (_isDisposed) {
      throw StateError('Cannot attach a source to disposed EmulatedDevices.');
    }
    final source = EmulatedInputSource._(this);
    _sources.add(source);
    return source;
  }

  /// Calls [listener] for every device event until it is removed.
  ///
  /// Events are delivered synchronously and in the order they happened. An
  /// event emitted from a listener is queued and delivered after the current
  /// one, so a listener can safely drive input. Does nothing after [dispose].
  void addEventListener(void Function(EmulatedDeviceEvent) listener) {
    if (_isDisposed) return;
    _eventListeners.add(listener);
  }

  /// Stops calling [listener].
  void removeEventListener(void Function(EmulatedDeviceEvent) listener) {
    _eventListeners.remove(listener);
  }

  /// Releases everything every source holds.
  ///
  /// It emits a release edge for each held key and button in press order,
  /// resets every axis to its resting value (sticks and triggers to zero, an
  /// auxiliary axis to its configured resting value), lifts every touchpad
  /// contact with a lift frame, and stops rumble. It all happens synchronously
  /// before this returns, so it is safe to call when the app is about to be
  /// suspended.
  void releaseAll() {
    if (_isDisposed) return;
    // Each snapshot is updated before its release edges go out, so a listener
    // that reads the state while handling an edge sees the released state.
    final keys = _keyPresses.releaseAll();
    _keyboard.updateHeldKeys(const []);
    for (final key in keys) {
      _emit(EmulatedKeyEvent(key, isPressed: false));
    }
    final mouseButtons = _mousePresses.releaseAll();
    _mouse?.updateButtons(const []);
    for (final button in mouseButtons) {
      _emit(EmulatedMouseButtonEvent(button, isPressed: false));
    }
    final gamepadButtons = _gamepadPresses.releaseAll();
    _gamepad?.updateButtons(const []);
    for (final button in gamepadButtons) {
      _emit(EmulatedGamepadButtonEvent(button, isPressed: false));
    }
    if (_dPadPresses.releaseAll().isNotEmpty) {
      _updateHat();
    }
    _releaseAllAxes();
    _touchpad?.liftAll();
    for (final source in _sources) {
      source._touchSlots.clear();
    }
    if (_touchpadButtonHolders.isNotEmpty) {
      _touchpadButtonHolders.clear();
      _touchpad?.setButton(false);
    }
    _gamepad?.stopRumble();
    _fixedAxisOwners.clear();
    _auxiliaryAxisOwners.clear();
  }

  /// Releases everything, detaches every source and frees the device state.
  ///
  /// After this, input from a source is ignored, [attach] throws a
  /// [StateError], and [releaseAll] does nothing. Calling it twice is safe.
  void dispose() {
    if (_isDisposed || _isDisposing) return;
    _isDisposing = true;
    try {
      releaseAll();
      for (final source in List<EmulatedInputSource>.of(_sources)) {
        source.detach();
      }
    } finally {
      _isDisposed = true;
      _isDisposing = false;
      _eventListeners.clear();
      _eventQueue.clear();
      _keyboard.state.removeListener(_syncTargetLeds);
      _targetLeds.dispose();
      _keyboard.dispose();
      _mouse?.dispose();
      _gamepad?.dispose();
      _touchpad?.dispose();
    }
  }

  void _pressKey(EmulatedInputSource source, PhysicalKeyboardKey key) {
    validateKey(key);
    if (!_keyPresses.press(key, source)) return;
    _keyboard.updateHeldKeys(_keyPresses.held);
    _emit(EmulatedKeyEvent(key, isPressed: true));
  }

  void _releaseKey(EmulatedInputSource source, PhysicalKeyboardKey key) {
    if (!_keyPresses.release(key, source)) return;
    _keyboard.updateHeldKeys(_keyPresses.held);
    _emit(EmulatedKeyEvent(key, isPressed: false));
  }

  void _pressMouseButton(EmulatedInputSource source, MouseButton button) {
    final mouse = _requireMouse();
    if (!mouse.config.supports(button)) {
      throw ArgumentError.value(
        button,
        'button',
        'is beyond this mouse\'s ${mouse.config.buttons} buttons',
      );
    }
    if (!_mousePresses.press(button, source)) return;
    mouse.updateButtons(_mousePresses.held);
    _emit(EmulatedMouseButtonEvent(button, isPressed: true));
  }

  void _releaseMouseButton(EmulatedInputSource source, MouseButton button) {
    final mouse = _requireMouse();
    if (!_mousePresses.release(button, source)) return;
    mouse.updateButtons(_mousePresses.held);
    _emit(EmulatedMouseButtonEvent(button, isPressed: false));
  }

  void _moveMouse(double dx, double dy) {
    final mouse = _requireMouse();
    final counts = mouse.config.countsPerPixel;
    final countsX = dx * counts;
    final countsY = dy * counts;
    if (!dx.isFinite ||
        !dy.isFinite ||
        !countsX.isFinite ||
        !countsY.isFinite) {
      return;
    }
    if (countsX == 0 && countsY == 0) return;
    _emit(MouseMotionEvent(countsX, countsY));
  }

  void _scrollMouse(double vertical, double horizontal) {
    final mouse = _requireMouse();
    if (horizontal != 0 && !mouse.config.hasHorizontalWheel) {
      throw ArgumentError.value(
        horizontal,
        'horizontal',
        'needs a mouse with a horizontal wheel',
      );
    }
    if (!vertical.isFinite || !horizontal.isFinite) return;
    if (vertical == 0 && horizontal == 0) return;
    _emit(MouseWheelEvent(vertical, horizontal));
  }

  void _pressGamepadButton(EmulatedInputSource source, GamepadButton button) {
    final gamepad = _requireGamepad();
    if (!_gamepadPresses.press(button, source)) return;
    gamepad.updateButtons(_gamepadPresses.held);
    _emit(EmulatedGamepadButtonEvent(button, isPressed: true));
  }

  void _releaseGamepadButton(EmulatedInputSource source, GamepadButton button) {
    final gamepad = _requireGamepad();
    if (!_gamepadPresses.release(button, source)) return;
    gamepad.updateButtons(_gamepadPresses.held);
    _emit(EmulatedGamepadButtonEvent(button, isPressed: false));
  }

  void _pressDPad(EmulatedInputSource source, DPadDirection direction) {
    _requireGamepad();
    if (!_dPadPresses.press(direction, source)) return;
    _updateHat();
  }

  void _releaseDPad(EmulatedInputSource source, DPadDirection direction) {
    _requireGamepad();
    if (!_dPadPresses.release(direction, source)) return;
    _updateHat();
  }

  void _updateHat() {
    final gamepad = _requireGamepad();
    final position = const HatSwitchComposer().compose(
      _dPadPresses.held.toSet(),
    );
    final before = gamepad.state.value.hat;
    gamepad.setHat(position);
    if (before != position) _emit(HatSwitchEvent(position));
  }

  void _setLeftStick(EmulatedInputSource source, double x, double y) {
    final gamepad = _requireGamepad();
    if (!x.isFinite || !y.isFinite) return;
    _fixedAxisOwners[_FixedAxis.leftStickX] = source;
    _fixedAxisOwners[_FixedAxis.leftStickY] = source;
    final before = gamepad.state.value.leftStick;
    gamepad.setLeftStick(x, y);
    final after = gamepad.state.value.leftStick;
    if (before.x != after.x) {
      _emit(GamepadAxisEvent(GamepadAxis.leftStickX, after.x));
    }
    if (before.y != after.y) {
      _emit(GamepadAxisEvent(GamepadAxis.leftStickY, after.y));
    }
  }

  void _setRightStick(EmulatedInputSource source, double x, double y) {
    final gamepad = _requireGamepad();
    if (!x.isFinite || !y.isFinite) return;
    _fixedAxisOwners[_FixedAxis.rightStickX] = source;
    _fixedAxisOwners[_FixedAxis.rightStickY] = source;
    final before = gamepad.state.value.rightStick;
    gamepad.setRightStick(x, y);
    final after = gamepad.state.value.rightStick;
    if (before.x != after.x) {
      _emit(GamepadAxisEvent(GamepadAxis.rightStickX, after.x));
    }
    if (before.y != after.y) {
      _emit(GamepadAxisEvent(GamepadAxis.rightStickY, after.y));
    }
  }

  void _setLeftTrigger(EmulatedInputSource source, double value) {
    final gamepad = _requireGamepad();
    if (!value.isFinite) return;
    _fixedAxisOwners[_FixedAxis.leftTrigger] = source;
    final before = gamepad.state.value.leftTrigger;
    gamepad.setLeftTrigger(value);
    final after = gamepad.state.value.leftTrigger;
    if (before != after) {
      _emit(GamepadAxisEvent(GamepadAxis.leftTrigger, after));
    }
  }

  void _setRightTrigger(EmulatedInputSource source, double value) {
    final gamepad = _requireGamepad();
    if (!value.isFinite) return;
    _fixedAxisOwners[_FixedAxis.rightTrigger] = source;
    final before = gamepad.state.value.rightTrigger;
    gamepad.setRightTrigger(value);
    final after = gamepad.state.value.rightTrigger;
    if (before != after) {
      _emit(GamepadAxisEvent(GamepadAxis.rightTrigger, after));
    }
  }

  void _setAuxiliaryAxis(
    EmulatedInputSource source,
    AuxiliaryAxis axis,
    double value,
  ) {
    final gamepad = _requireGamepad();
    if (!gamepad.config.auxiliaryAxes.containsKey(axis)) {
      throw ArgumentError.value(
        axis,
        'axis',
        'is not configured on this gamepad',
      );
    }
    if (!value.isFinite) return;
    _auxiliaryAxisOwners[axis] = source;
    final before = gamepad.state.value.auxiliaryAxes[axis];
    gamepad.setAuxiliaryAxis(axis, value);
    final after = gamepad.state.value.auxiliaryAxes[axis]!;
    if (before != after) {
      _emit(GamepadAuxiliaryAxisEvent(axis, after));
    }
  }

  void _touchDown(
    EmulatedInputSource source,
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    final touchpad = _requireTouchpad();
    if (!x.isFinite || !y.isFinite) return;
    final existing = source._touchSlots[pointerId];
    if (existing != null) {
      touchpad.moveContact(
        existing,
        x: x,
        y: y,
        pressure: pressure,
        radius: radius,
      );
      return;
    }
    final slot = touchpad.beginContact(
      x: x,
      y: y,
      pressure: pressure,
      radius: radius,
    );
    if (slot == null) return;
    source._touchSlots[pointerId] = slot;
  }

  void _touchMove(
    EmulatedInputSource source,
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    final touchpad = _requireTouchpad();
    if (!x.isFinite || !y.isFinite) return;
    final slot = source._touchSlots[pointerId];
    if (slot == null) return;
    touchpad.moveContact(slot, x: x, y: y, pressure: pressure, radius: radius);
  }

  void _touchEnd(
    EmulatedInputSource source,
    int pointerId, {
    required bool isCancelled,
  }) {
    final touchpad = _requireTouchpad();
    final slot = source._touchSlots.remove(pointerId);
    if (slot == null) return;
    touchpad.endContact(slot, isCancelled: isCancelled);
  }

  void _setTouchpadButton(EmulatedInputSource source, bool isPressed) {
    final touchpad = _requireTouchpad();
    if (isPressed) {
      _touchpadButtonHolders.add(source);
    } else {
      _touchpadButtonHolders.remove(source);
    }
    touchpad.setButton(_touchpadButtonHolders.isNotEmpty);
  }

  void _detachSource(EmulatedInputSource source) {
    _sources.remove(source);
    _releaseSource(source);
  }

  void _releaseSource(EmulatedInputSource source) {
    if (_isDisposed) return;
    final keys = _keyPresses.releaseSource(source);
    _keyboard.updateHeldKeys(_keyPresses.held);
    for (final key in keys) {
      _emit(EmulatedKeyEvent(key, isPressed: false));
    }
    final mouseButtons = _mousePresses.releaseSource(source);
    _mouse?.updateButtons(_mousePresses.held);
    for (final button in mouseButtons) {
      _emit(EmulatedMouseButtonEvent(button, isPressed: false));
    }
    final gamepadButtons = _gamepadPresses.releaseSource(source);
    _gamepad?.updateButtons(_gamepadPresses.held);
    for (final button in gamepadButtons) {
      _emit(EmulatedGamepadButtonEvent(button, isPressed: false));
    }
    if (_dPadPresses.releaseSource(source).isNotEmpty) {
      _updateHat();
    }
    _releaseAxesOf(source);
    final touchpad = _touchpad;
    if (touchpad != null) {
      final slots = source._touchSlots.values.toList()..sort();
      source._touchSlots.clear();
      for (final slot in slots) {
        touchpad.endContact(slot, isCancelled: false);
      }
      if (_touchpadButtonHolders.remove(source)) {
        touchpad.setButton(_touchpadButtonHolders.isNotEmpty);
      }
    }
  }

  void _releaseAxesOf(EmulatedInputSource source) {
    final gamepad = _gamepad;
    final ownedFixed = _fixedAxisOwners.entries
        .where((entry) => entry.value == source)
        .map((entry) => entry.key)
        .toList();
    final ownedAuxiliary = _auxiliaryAxisOwners.entries
        .where((entry) => entry.value == source)
        .map((entry) => entry.key)
        .toList();
    if (gamepad != null) {
      final before = gamepad.state.value;
      for (final axis in ownedFixed) {
        _writeFixedAxis(axis, 0);
      }
      for (final axis in ownedAuxiliary) {
        gamepad.setAuxiliaryAxis(
          axis,
          gamepad.config.auxiliaryAxes[axis]!.restingValue,
        );
      }
      final after = gamepad.state.value;
      for (final axis in ownedFixed) {
        final oldValue = _readFixedAxis(before, axis);
        final newValue = _readFixedAxis(after, axis);
        if (oldValue != newValue) {
          _emit(GamepadAxisEvent(axis.eventAxis, newValue));
        }
      }
      for (final axis in ownedAuxiliary) {
        final oldValue = before.auxiliaryAxes[axis];
        final newValue = after.auxiliaryAxes[axis];
        if (oldValue != newValue) {
          _emit(GamepadAuxiliaryAxisEvent(axis, newValue!));
        }
      }
    }
    _fixedAxisOwners.removeWhere((_, owner) => owner == source);
    _auxiliaryAxisOwners.removeWhere((_, owner) => owner == source);
  }

  void _releaseAllAxes() {
    final gamepad = _gamepad;
    if (gamepad == null) return;
    final before = gamepad.state.value;
    gamepad.setLeftStick(0, 0);
    gamepad.setRightStick(0, 0);
    gamepad.setLeftTrigger(0);
    gamepad.setRightTrigger(0);
    for (final axis in gamepad.config.auxiliaryAxes.keys) {
      gamepad.setAuxiliaryAxis(
        axis,
        gamepad.config.auxiliaryAxes[axis]!.restingValue,
      );
    }
    final after = gamepad.state.value;
    if (before.leftStick.x != after.leftStick.x) {
      _emit(GamepadAxisEvent(GamepadAxis.leftStickX, after.leftStick.x));
    }
    if (before.leftStick.y != after.leftStick.y) {
      _emit(GamepadAxisEvent(GamepadAxis.leftStickY, after.leftStick.y));
    }
    if (before.rightStick.x != after.rightStick.x) {
      _emit(GamepadAxisEvent(GamepadAxis.rightStickX, after.rightStick.x));
    }
    if (before.rightStick.y != after.rightStick.y) {
      _emit(GamepadAxisEvent(GamepadAxis.rightStickY, after.rightStick.y));
    }
    if (before.leftTrigger != after.leftTrigger) {
      _emit(GamepadAxisEvent(GamepadAxis.leftTrigger, after.leftTrigger));
    }
    if (before.rightTrigger != after.rightTrigger) {
      _emit(GamepadAxisEvent(GamepadAxis.rightTrigger, after.rightTrigger));
    }
    for (final axis in gamepad.config.auxiliaryAxes.keys) {
      final oldValue = before.auxiliaryAxes[axis];
      final newValue = after.auxiliaryAxes[axis];
      if (oldValue != newValue) {
        _emit(GamepadAuxiliaryAxisEvent(axis, newValue!));
      }
    }
  }

  double _readFixedAxis(EmulatedGamepadState state, _FixedAxis axis) {
    return switch (axis) {
      _FixedAxis.leftStickX => state.leftStick.x,
      _FixedAxis.leftStickY => state.leftStick.y,
      _FixedAxis.rightStickX => state.rightStick.x,
      _FixedAxis.rightStickY => state.rightStick.y,
      _FixedAxis.leftTrigger => state.leftTrigger,
      _FixedAxis.rightTrigger => state.rightTrigger,
    };
  }

  void _writeFixedAxis(_FixedAxis axis, double value) {
    final gamepad = _gamepad!;
    final state = gamepad.state.value;
    switch (axis) {
      case _FixedAxis.leftStickX:
        gamepad.setLeftStick(value, state.leftStick.y);
      case _FixedAxis.leftStickY:
        gamepad.setLeftStick(state.leftStick.x, value);
      case _FixedAxis.rightStickX:
        gamepad.setRightStick(value, state.rightStick.y);
      case _FixedAxis.rightStickY:
        gamepad.setRightStick(state.rightStick.x, value);
      case _FixedAxis.leftTrigger:
        gamepad.setLeftTrigger(value);
      case _FixedAxis.rightTrigger:
        gamepad.setRightTrigger(value);
    }
  }

  void _emit(EmulatedDeviceEvent event) {
    if (_isDisposed) return;
    _eventQueue.add(event);
    if (_isDelivering) return;
    _isDelivering = true;
    try {
      while (_eventQueue.isNotEmpty) {
        final next = _eventQueue.removeFirst();
        for (final listener in List<void Function(EmulatedDeviceEvent)>.of(
          _eventListeners,
        )) {
          listener(next);
        }
      }
    } finally {
      _isDelivering = false;
    }
  }

  EmulatedMouse _requireMouse() {
    final mouse = _mouse;
    if (mouse == null) {
      throw StateError(
        'This EmulatedDevices has no mouse. '
        'Pass an EmulatedMouseConfig to its constructor.',
      );
    }
    return mouse;
  }

  EmulatedGamepad _requireGamepad() {
    final gamepad = _gamepad;
    if (gamepad == null) {
      throw StateError(
        'This EmulatedDevices has no gamepad. '
        'Pass an EmulatedGamepadConfig to its constructor.',
      );
    }
    return gamepad;
  }

  EmulatedTouchpad _requireTouchpad() {
    final touchpad = _touchpad;
    if (touchpad == null) {
      throw StateError(
        'This EmulatedDevices has no touchpad. '
        'Pass an EmulatedTouchpadConfig to its constructor.',
      );
    }
    return touchpad;
  }

  /// Throws an [ArgumentError] when [key] is not a real HID usage.
  ///
  /// Rejected are page 0, Flutter's game-button page 5 and the reserved
  /// Keyboard page error codes. A keymap checks its device keys with this
  /// before any of them is pressed.
  static void validateKey(PhysicalKeyboardKey key) {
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
}

/// One attached controller or control, the way input reaches the devices.
///
/// Get one from [EmulatedDevices.attach]. A source holds its own presses and
/// axes: two sources holding the same key keep it held until both release it,
/// and the source that last moved an axis owns it. [detach] releases only what
/// this source holds, and [releaseAll] does the same without detaching, so
/// the source stays usable. A source extends [DeviceOutput], which is
/// what a controller drives.
///
/// An [EmulatedInputSource] handles the four standard HID devices and leaves
/// [DeviceOutput.handleCustomAction] as a no-op; hosts that use
/// `CustomAction(isDeviceAction: true)` can wrap or subclass [DeviceOutput] or
/// listen to the controller's events.
final class EmulatedInputSource extends DeviceOutput {
  EmulatedInputSource._(this._devices);

  final EmulatedDevices _devices;
  final Map<int, int> _touchSlots = {};
  bool _isDetached = false;

  bool get _isActive => !_isDetached && !_devices._isDisposed;

  @override
  TargetKeyboardLayout? get targetLayout =>
      _devices._keyboard.config.targetLayout;

  @override
  ValueListenable<KeyboardLeds?> get keyboardLeds => _devices._targetLeds;

  @override
  int get mouseButtonCount => _devices._mouse?.config.buttons ?? 0;

  @override
  bool get hasHorizontalWheel =>
      _devices._mouse?.config.hasHorizontalWheel ?? false;

  @override
  bool get hasGamepad => _devices._gamepad != null;

  @override
  bool get hasTouchpad => _devices._touchpad != null;

  @override
  ({double min, double max, double restingValue})? auxiliaryAxis(
    AuxiliaryAxis axis,
  ) {
    final config = _devices._gamepad?.config.auxiliaryAxes[axis];
    if (config == null) return null;
    return (
      min: config.min,
      max: config.max,
      restingValue: config.restingValue,
    );
  }

  /// Releases everything this source holds, without detaching.
  ///
  /// The source stays attached and usable, unlike after [detach].
  @override
  void releaseAll() {
    if (!_isActive) return;
    _devices._releaseSource(this);
  }

  /// Detaches from the devices, releasing this source's presses and resetting
  /// only the axes it owns.
  ///
  /// Doing it twice is safe.
  void detach() {
    if (_isDetached) return;
    _isDetached = true;
    _devices._detachSource(this);
  }

  /// Presses [key], or counts another press when it is already held.
  ///
  /// Throws an [ArgumentError] for a key that is not a real HID usage: page 0,
  /// Flutter's game-button page 5, or the reserved Keyboard page error codes.
  @override
  void pressKey(PhysicalKeyboardKey key) {
    if (!_isActive) return;
    _devices._pressKey(this, key);
  }

  /// Releases one press of [key].
  ///
  /// The key stays held while another source, or another press of this one,
  /// still holds it. Releasing a key this source does not hold does nothing.
  @override
  void releaseKey(PhysicalKeyboardKey key) {
    if (!_isActive) return;
    _devices._releaseKey(this, key);
  }

  /// Presses [button] of the mouse.
  ///
  /// Throws an [ArgumentError] when the mouse has fewer buttons.
  @override
  void pressMouseButton(MouseButton button) {
    if (!_isActive) return;
    _devices._pressMouseButton(this, button);
  }

  /// Releases one press of [button].
  @override
  void releaseMouseButton(MouseButton button) {
    if (!_isActive) return;
    _devices._releaseMouseButton(this, button);
  }

  /// Moves the mouse by [dx] and [dy] logical pixels.
  ///
  /// Multiplies by [EmulatedMouseConfig.countsPerPixel] to emit counts on
  /// [MouseMotionEvent]. Y is positive down, as in HID. A zero or non-finite
  /// move emits nothing.
  @override
  void moveMouse(double dx, double dy) {
    if (!_isActive) return;
    _devices._moveMouse(dx, dy);
  }

  /// Turns the mouse wheel by [vertical] and [horizontal] detents.
  ///
  /// The vertical amount is positive up and the horizontal one positive right,
  /// as in HID. A non-zero horizontal amount throws an [ArgumentError] when
  /// the mouse has no horizontal wheel.
  @override
  void scrollMouse({double vertical = 0, double horizontal = 0}) {
    if (!_isActive) return;
    _devices._scrollMouse(vertical, horizontal);
  }

  /// Presses [button] of the gamepad.
  @override
  void pressGamepadButton(GamepadButton button) {
    if (!_isActive) return;
    _devices._pressGamepadButton(this, button);
  }

  /// Releases one press of [button].
  @override
  void releaseGamepadButton(GamepadButton button) {
    if (!_isActive) return;
    _devices._releaseGamepadButton(this, button);
  }

  /// Sets the left stick, clamped to the unit circle.
  ///
  /// Y is positive down, as in HID. This source owns both axes afterwards.
  @override
  void setLeftStick(double x, double y) {
    if (!_isActive) return;
    _devices._setLeftStick(this, x, y);
  }

  /// Sets the right stick, clamped to the unit circle.
  ///
  /// Y is positive down, as in HID. This source owns both axes afterwards.
  @override
  void setRightStick(double x, double y) {
    if (!_isActive) return;
    _devices._setRightStick(this, x, y);
  }

  /// Sets the left trigger, clamped from 0 to 1.
  @override
  void setLeftTrigger(double value) {
    if (!_isActive) return;
    _devices._setLeftTrigger(this, value);
  }

  /// Sets the right trigger, clamped from 0 to 1.
  @override
  void setRightTrigger(double value) {
    if (!_isActive) return;
    _devices._setRightTrigger(this, value);
  }

  /// Sets an auxiliary axis, clamped to its configured range.
  ///
  /// Throws an [ArgumentError] when the gamepad does not configure [axis].
  @override
  void setAuxiliaryAxis(AuxiliaryAxis axis, double value) {
    if (!_isActive) return;
    _devices._setAuxiliaryAxis(this, axis, value);
  }

  /// Presses a D-pad cardinal, which feeds the hat switch.
  @override
  void pressDPad(DPadDirection direction) {
    if (!_isActive) return;
    _devices._pressDPad(this, direction);
  }

  /// Releases one press of a D-pad cardinal.
  @override
  void releaseDPad(DPadDirection direction) {
    if (!_isActive) return;
    _devices._releaseDPad(this, direction);
  }

  /// Starts a touchpad contact for [pointerId].
  ///
  /// [x] and [y] are normalised from 0 to 1 and clamped. A contact beyond the
  /// touchpad's maximum is ignored. Calling it again for a pointer that is
  /// already down moves it.
  @override
  void touchDown(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    if (!_isActive) return;
    _devices._touchDown(
      this,
      pointerId,
      x: x,
      y: y,
      pressure: pressure,
      radius: radius,
    );
  }

  /// Moves the contact of [pointerId].
  ///
  /// Omitted [pressure] and [radius] keep their previous value. An unknown
  /// pointer does nothing.
  @override
  void touchMove(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    if (!_isActive) return;
    _devices._touchMove(
      this,
      pointerId,
      x: x,
      y: y,
      pressure: pressure,
      radius: radius,
    );
  }

  /// Lifts the contact of [pointerId] with a lift frame.
  @override
  void touchUp(int pointerId) {
    if (!_isActive) return;
    _devices._touchEnd(this, pointerId, isCancelled: false);
  }

  /// Cancels the contact of [pointerId] with a frame that is not confident.
  @override
  void touchCancel(int pointerId) {
    if (!_isActive) return;
    _devices._touchEnd(this, pointerId, isCancelled: true);
  }

  /// Presses or releases the touchpad button for this source.
  ///
  /// The button stays pressed while any source holds it, and [detach]
  /// releases this source's hold.
  @override
  void setTouchpadButton(bool isPressed) {
    if (!_isActive) return;
    _devices._setTouchpadButton(this, isPressed);
  }
}

/// The six fixed gamepad axes, for ownership bookkeeping.
enum _FixedAxis {
  leftStickX(GamepadAxis.leftStickX),
  leftStickY(GamepadAxis.leftStickY),
  rightStickX(GamepadAxis.rightStickX),
  rightStickY(GamepadAxis.rightStickY),
  leftTrigger(GamepadAxis.leftTrigger),
  rightTrigger(GamepadAxis.rightTrigger);

  const _FixedAxis(this.eventAxis);

  final GamepadAxis eventAxis;
}

/// Reference-counted presses of values, per source, in first-press order.
class _PressRegistry<T extends Object> {
  final Map<T, Map<EmulatedInputSource, int>> _counts = {};
  final List<T> _order = [];

  List<T> get held => List<T>.unmodifiable(_order);

  /// Counts a press and returns whether the value became held.
  bool press(T value, EmulatedInputSource source) {
    final perSource = _counts.putIfAbsent(value, () => {});
    final count = perSource[source] ?? 0;
    perSource[source] = count + 1;
    if (count > 0) return false;
    if (perSource.length > 1) return false;
    _order.add(value);
    return true;
  }

  /// Drops a press and returns whether the value became released.
  bool release(T value, EmulatedInputSource source) {
    final perSource = _counts[value];
    if (perSource == null) return false;
    final count = perSource[source];
    if (count == null) return false;
    if (count > 1) {
      perSource[source] = count - 1;
      return false;
    }
    perSource.remove(source);
    if (perSource.isNotEmpty) return false;
    _counts.remove(value);
    _order.remove(value);
    return true;
  }

  /// Drops every press of [source], in press order, and returns the values
  /// that became released.
  List<T> releaseSource(EmulatedInputSource source) {
    final released = <T>[];
    for (final value in List<T>.of(_order)) {
      final perSource = _counts[value]!;
      if (!perSource.containsKey(source)) continue;
      perSource.remove(source);
      if (perSource.isNotEmpty) continue;
      _counts.remove(value);
      _order.remove(value);
      released.add(value);
    }
    return released;
  }

  /// Drops every press and returns the held values in press order.
  List<T> releaseAll() {
    final released = List<T>.of(_order);
    _counts.clear();
    _order.clear();
    return released;
  }
}
