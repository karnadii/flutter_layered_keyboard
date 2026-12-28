import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A record of one touchpad contact, as a test sent it.
typedef FakeTouchContact = ({
  double x,
  double y,
  double? pressure,
  double? radius,
});

/// A small fake [DeviceOutput] for core tests: it records the calls the
/// controller and the sensor engines make and tracks what is held, with the
/// same edge-only-on-change behaviour as the emulated devices.
final class FakeDeviceOutput extends DeviceOutput {
  /// Creates a fake with the devices named by the flags.
  ///
  /// [mouseButtons] is how many mouse buttons it has, or 0 for no mouse.
  /// [auxiliaryAxes] declares the gamepad's auxiliary axes and their ranges.
  FakeDeviceOutput({
    this.targetLayout,
    this.mouseButtons = 0,
    this.countsPerPixel = 1,
    this.hasHorizontalWheel = false,
    this.hasGamepad = false,
    this.hasTouchpad = false,
    Map<AuxiliaryAxis, ({double min, double max, double restingValue})>
        auxiliaryAxes =
        const {},
  }) : _auxiliaryAxes = auxiliaryAxes {
    for (final entry in auxiliaryAxes.entries) {
      auxiliaryValues[entry.key] = entry.value.restingValue;
    }
  }

  /// The host layout this output types into, or null when it has none.
  @override
  final TargetKeyboardLayout? targetLayout;

  /// How many mouse buttons this output has, or 0 when it has no mouse.
  final int mouseButtons;

  /// Pointer counts per logical pixel for mouse motion.
  final double countsPerPixel;

  /// Whether its wheel can also tilt sideways.
  @override
  final bool hasHorizontalWheel;

  /// Whether it has a gamepad.
  @override
  final bool hasGamepad;

  /// Whether it has a touchpad.
  @override
  final bool hasTouchpad;

  final Map<AuxiliaryAxis, ({double min, double max, double restingValue})>
  _auxiliaryAxes;

  final ValueNotifier<KeyboardLeds?> _leds = ValueNotifier(null);

  /// Sets the host LEDs the controller reads, as a host would report them.
  void setTargetLeds(KeyboardLeds? leds) => _leds.value = leds;

  /// Releases the LED notifier.
  void dispose() => _leds.dispose();

  @override
  ValueListenable<KeyboardLeds?> get keyboardLeds => _leds;

  @override
  int get mouseButtonCount => mouseButtons;

  @override
  ({double min, double max, double restingValue})? auxiliaryAxis(
    AuxiliaryAxis axis,
  ) => _auxiliaryAxes[axis];

  final Map<PhysicalKeyboardKey, int> _keyCounts = {};
  final List<PhysicalKeyboardKey> _keyOrder = [];

  /// The keys held now, in press order.
  List<PhysicalKeyboardKey> get heldKeys => List.unmodifiable(_keyOrder);

  /// Whether [key] is held now.
  bool isKeyHeld(PhysicalKeyboardKey key) => _keyOrder.contains(key);

  /// Every key edge, oldest first.
  final List<({PhysicalKeyboardKey key, bool isPressed})> keyEvents = [];

  /// Listeners called with each key edge as it happens.
  final List<void Function(PhysicalKeyboardKey key, bool isPressed)>
  keyListeners = [];

  void _emitKeyEdge(PhysicalKeyboardKey key, bool isPressed) {
    keyEvents.add((key: key, isPressed: isPressed));
    for (final listener in List.of(keyListeners)) {
      listener(key, isPressed);
    }
  }

  final Map<MouseButton, int> _mouseCounts = {};
  final List<MouseButton> _mouseOrder = [];

  /// The mouse buttons held now, in press order.
  List<MouseButton> get heldMouseButtons => List.unmodifiable(_mouseOrder);

  /// Whether [button] is held now.
  bool isMouseButtonHeld(MouseButton button) => _mouseOrder.contains(button);

  /// Every mouse button edge, oldest first.
  final List<({MouseButton button, bool isPressed})> mouseButtonEvents = [];

  final Map<GamepadButton, int> _gamepadCounts = {};
  final List<GamepadButton> _gamepadOrder = [];

  /// The gamepad buttons held now, in press order.
  List<GamepadButton> get heldGamepadButtons =>
      List.unmodifiable(_gamepadOrder);

  /// Whether [button] is held now.
  bool isGamepadButtonHeld(GamepadButton button) =>
      _gamepadOrder.contains(button);

  /// Every gamepad button edge, oldest first.
  final List<({GamepadButton button, bool isPressed})> gamepadButtonEvents = [];

  /// The left stick value now.
  ({double x, double y}) leftStick = (x: 0, y: 0);

  /// The right stick value now.
  ({double x, double y}) rightStick = (x: 0, y: 0);

  /// The left trigger value now.
  double leftTrigger = 0;

  /// The right trigger value now.
  double rightTrigger = 0;

  /// The auxiliary axis values now, at their resting values to begin with.
  final Map<AuxiliaryAxis, double> auxiliaryValues = {};

  final Map<DPadDirection, int> _dPadCounts = {};
  final List<DPadDirection> _dPadOrder = [];

  /// The D-pad cardinals held now.
  Set<DPadDirection> get heldDPadDirections => _dPadOrder.toSet();

  /// The hat position the held cardinals compose to.
  HatSwitchPosition get hat {
    final held = heldDPadDirections;
    final horizontal =
        (held.contains(DPadDirection.right) ? 1 : 0) -
        (held.contains(DPadDirection.left) ? 1 : 0);
    final vertical =
        (held.contains(DPadDirection.down) ? 1 : 0) -
        (held.contains(DPadDirection.up) ? 1 : 0);
    return switch ((horizontal, vertical)) {
      (0, 0) => HatSwitchPosition.neutral,
      (0, -1) => HatSwitchPosition.up,
      (1, -1) => HatSwitchPosition.upRight,
      (1, 0) => HatSwitchPosition.right,
      (1, 1) => HatSwitchPosition.downRight,
      (0, 1) => HatSwitchPosition.down,
      (-1, 1) => HatSwitchPosition.downLeft,
      (-1, 0) => HatSwitchPosition.left,
      (-1, -1) => HatSwitchPosition.upLeft,
      _ => HatSwitchPosition.neutral,
    };
  }

  /// How many device edges and moves were recorded in all.
  int get eventCount =>
      keyEvents.length +
      mouseButtonEvents.length +
      gamepadButtonEvents.length +
      mouseMoves.length +
      mouseScrolls.length;

  /// Every mouse move, oldest first.
  final List<({double dx, double dy})> mouseMoves = [];

  /// The total mouse movement.
  ({double dx, double dy}) get totalMouseMotion => mouseMoves.fold((
    dx: 0.0,
    dy: 0.0,
  ), (total, move) => (dx: total.dx + move.dx, dy: total.dy + move.dy));

  /// Every wheel turn, oldest first.
  final List<({double vertical, double horizontal})> mouseScrolls = [];

  /// The touchpad contacts now, by pointer id.
  final Map<int, FakeTouchContact> touchContacts = {};

  /// Every touchpad contact frame, oldest first: a lift has
  /// `isTouching: false`, a cancel also `isConfident: false`.
  final List<
    ({
      int pointerId,
      bool isTouching,
      bool isConfident,
      double x,
      double y,
      double? pressure,
      double? radius,
    })
  >
  touchHistory = [];

  /// Whether the touchpad button is pressed now.
  bool isTouchpadButtonPressed = false;

  /// How many times [releaseAll] was called.
  int releaseAllCount = 0;

  /// Every custom device action edge, oldest first.
  final List<({CustomAction action, bool isDown})> customActionEvents = [];

  @override
  void handleCustomAction(CustomAction action, {required bool isDown}) {
    customActionEvents.add((action: action, isDown: isDown));
  }

  @override
  void pressKey(PhysicalKeyboardKey key) {
    final count = (_keyCounts[key] ?? 0) + 1;
    _keyCounts[key] = count;
    if (count == 1) {
      _keyOrder.add(key);
      _emitKeyEdge(key, true);
    }
  }

  @override
  void releaseKey(PhysicalKeyboardKey key) {
    final count = _keyCounts[key] ?? 0;
    if (count == 0) return;
    if (count == 1) {
      _keyCounts.remove(key);
      _keyOrder.remove(key);
      _emitKeyEdge(key, false);
    } else {
      _keyCounts[key] = count - 1;
    }
  }

  @override
  void pressMouseButton(MouseButton button) {
    if (button.index >= mouseButtons) {
      throw ArgumentError.value(
        button,
        'button',
        'is beyond this mouse\'s $mouseButtons buttons',
      );
    }
    final count = (_mouseCounts[button] ?? 0) + 1;
    _mouseCounts[button] = count;
    if (count == 1) {
      _mouseOrder.add(button);
      mouseButtonEvents.add((button: button, isPressed: true));
    }
  }

  @override
  void releaseMouseButton(MouseButton button) {
    final count = _mouseCounts[button] ?? 0;
    if (count == 0) return;
    if (count == 1) {
      _mouseCounts.remove(button);
      _mouseOrder.remove(button);
      mouseButtonEvents.add((button: button, isPressed: false));
    } else {
      _mouseCounts[button] = count - 1;
    }
  }

  @override
  void moveMouse(double dx, double dy) {
    final countsX = dx * countsPerPixel;
    final countsY = dy * countsPerPixel;
    if (countsX == 0 && countsY == 0) return;
    mouseMoves.add((dx: countsX, dy: countsY));
  }

  @override
  void scrollMouse({double vertical = 0, double horizontal = 0}) {
    if (horizontal != 0 && !hasHorizontalWheel) {
      throw ArgumentError.value(
        horizontal,
        'horizontal',
        'needs a mouse with a horizontal wheel',
      );
    }
    if (vertical == 0 && horizontal == 0) return;
    mouseScrolls.add((vertical: vertical, horizontal: horizontal));
  }

  @override
  void pressGamepadButton(GamepadButton button) {
    final count = (_gamepadCounts[button] ?? 0) + 1;
    _gamepadCounts[button] = count;
    if (count == 1) {
      _gamepadOrder.add(button);
      gamepadButtonEvents.add((button: button, isPressed: true));
    }
  }

  @override
  void releaseGamepadButton(GamepadButton button) {
    final count = _gamepadCounts[button] ?? 0;
    if (count == 0) return;
    if (count == 1) {
      _gamepadCounts.remove(button);
      _gamepadOrder.remove(button);
      gamepadButtonEvents.add((button: button, isPressed: false));
    } else {
      _gamepadCounts[button] = count - 1;
    }
  }

  @override
  void setLeftStick(double x, double y) => leftStick = _clampToUnitCircle(x, y);

  @override
  void setRightStick(double x, double y) =>
      rightStick = _clampToUnitCircle(x, y);

  @override
  void setLeftTrigger(double value) => leftTrigger = value.clamp(0.0, 1.0);

  @override
  void setRightTrigger(double value) => rightTrigger = value.clamp(0.0, 1.0);

  @override
  void setAuxiliaryAxis(AuxiliaryAxis axis, double value) {
    final config = _auxiliaryAxes[axis];
    if (config == null) {
      throw ArgumentError.value(
        axis,
        'axis',
        'is not configured on this gamepad',
      );
    }
    auxiliaryValues[axis] = value.clamp(config.min, config.max);
  }

  @override
  void pressDPad(DPadDirection direction) {
    final count = (_dPadCounts[direction] ?? 0) + 1;
    _dPadCounts[direction] = count;
    if (count == 1) _dPadOrder.add(direction);
  }

  @override
  void releaseDPad(DPadDirection direction) {
    final count = _dPadCounts[direction] ?? 0;
    if (count == 0) return;
    if (count == 1) {
      _dPadCounts.remove(direction);
      _dPadOrder.remove(direction);
    } else {
      _dPadCounts[direction] = count - 1;
    }
  }

  @override
  void touchDown(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    final existing = touchContacts[pointerId];
    final contact = (
      x: x.clamp(0.0, 1.0),
      y: y.clamp(0.0, 1.0),
      pressure: pressure ?? existing?.pressure,
      radius: radius ?? existing?.radius,
    );
    touchContacts[pointerId] = contact;
    touchHistory.add((
      pointerId: pointerId,
      isTouching: true,
      isConfident: true,
      x: contact.x,
      y: contact.y,
      pressure: contact.pressure,
      radius: contact.radius,
    ));
  }

  @override
  void touchMove(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) {
    final existing = touchContacts[pointerId];
    if (existing == null) return;
    final contact = (
      x: x.clamp(0.0, 1.0),
      y: y.clamp(0.0, 1.0),
      pressure: pressure ?? existing.pressure,
      radius: radius ?? existing.radius,
    );
    touchContacts[pointerId] = contact;
    touchHistory.add((
      pointerId: pointerId,
      isTouching: true,
      isConfident: true,
      x: contact.x,
      y: contact.y,
      pressure: contact.pressure,
      radius: contact.radius,
    ));
  }

  @override
  void touchUp(int pointerId) => _endTouch(pointerId, isConfident: true);

  @override
  void touchCancel(int pointerId) => _endTouch(pointerId, isConfident: false);

  void _endTouch(int pointerId, {required bool isConfident}) {
    final contact = touchContacts.remove(pointerId);
    if (contact == null) return;
    touchHistory.add((
      pointerId: pointerId,
      isTouching: false,
      isConfident: isConfident,
      x: contact.x,
      y: contact.y,
      pressure: contact.pressure,
      radius: contact.radius,
    ));
  }

  @override
  void setTouchpadButton(bool isPressed) => isTouchpadButtonPressed = isPressed;

  @override
  void releaseAll() {
    releaseAllCount++;
    for (final key in List.of(_keyOrder)) {
      _emitKeyEdge(key, false);
    }
    _keyCounts.clear();
    _keyOrder.clear();
    for (final button in List.of(_mouseOrder)) {
      mouseButtonEvents.add((button: button, isPressed: false));
    }
    _mouseCounts.clear();
    _mouseOrder.clear();
    for (final button in List.of(_gamepadOrder)) {
      gamepadButtonEvents.add((button: button, isPressed: false));
    }
    _gamepadCounts.clear();
    _gamepadOrder.clear();
    _dPadCounts.clear();
    _dPadOrder.clear();
    leftStick = (x: 0, y: 0);
    rightStick = (x: 0, y: 0);
    leftTrigger = 0;
    rightTrigger = 0;
    for (final entry in _auxiliaryAxes.entries) {
      auxiliaryValues[entry.key] = entry.value.restingValue;
    }
    for (final pointerId in touchContacts.keys.toList()..sort()) {
      _endTouch(pointerId, isConfident: true);
    }
    touchContacts.clear();
    isTouchpadButtonPressed = false;
  }

  static ({double x, double y}) _clampToUnitCircle(double x, double y) {
    final length = math.sqrt(x * x + y * y);
    if (length <= 1) return (x: x, y: y);
    return (x: x / length, y: y / length);
  }
}
