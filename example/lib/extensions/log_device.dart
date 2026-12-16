import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A custom device action that toggles a beacon on the device side.
///
/// A key, a hold-tap, a macro step or a sensor tap with this action goes
/// to the device output's `handleCustomAction`, down on the press and up
/// on the release.
final class BeaconAction extends CustomAction {
  /// Creates the beacon action.
  const BeaconAction();

  @override
  String get semanticLabel => 'Beacon';

  @override
  String? get label => 'Beacon';

  @override
  bool get isDeviceAction => true;
}

/// A [DeviceOutput] that wraps another output and logs what it drives.
///
/// Gamepad input and custom device actions are recorded as lines such as
/// `gamepad south down`, `left stick 0.12, -0.34` and `beacon down`, and
/// every call is forwarded to the wrapped output. The example's gamepad
/// page wraps its emulated devices in one, so its sink log shows exactly
/// what the keyboard asked the gamepad for. Everything else — the
/// capability getters and the keyboard, mouse and touchpad methods — is
/// delegated without a line of its own.
final class LogDevice extends DeviceOutput {
  /// Creates a logging wrapper around [inner].
  ///
  /// [onLog], when given, hears each line as it is recorded, newest
  /// first in [entries].
  LogDevice(this._inner, {this._onLog});

  final DeviceOutput _inner;
  final void Function(String entry)? _onLog;
  final List<String> _entries = [];

  /// The recorded lines, newest first.
  List<String> get entries => List.unmodifiable(_entries);

  /// Forgets the recorded lines.
  void clearLog() => _entries.clear();

  void _log(String entry) {
    _entries.insert(0, entry);
    if (_entries.length > 50) _entries.removeLast();
    _onLog?.call(entry);
  }

  @override
  TargetKeyboardLayout? get targetLayout => _inner.targetLayout;

  @override
  ValueListenable<KeyboardLeds?> get keyboardLeds => _inner.keyboardLeds;

  @override
  int get mouseButtonCount => _inner.mouseButtonCount;

  @override
  bool get hasHorizontalWheel => _inner.hasHorizontalWheel;

  @override
  bool get hasGamepad => _inner.hasGamepad;

  @override
  bool get hasTouchpad => _inner.hasTouchpad;

  @override
  ({double min, double max, double restingValue})? auxiliaryAxis(
    AuxiliaryAxis axis,
  ) => _inner.auxiliaryAxis(axis);

  @override
  void pressKey(PhysicalKeyboardKey key) => _inner.pressKey(key);

  @override
  void releaseKey(PhysicalKeyboardKey key) => _inner.releaseKey(key);

  @override
  void pressMouseButton(MouseButton button) => _inner.pressMouseButton(button);

  @override
  void releaseMouseButton(MouseButton button) =>
      _inner.releaseMouseButton(button);

  @override
  void moveMouse(double dx, double dy) => _inner.moveMouse(dx, dy);

  @override
  void scrollMouse({double vertical = 0, double horizontal = 0}) =>
      _inner.scrollMouse(vertical: vertical, horizontal: horizontal);

  @override
  void pressGamepadButton(GamepadButton button) {
    _log('gamepad ${button.name} down');
    _inner.pressGamepadButton(button);
  }

  @override
  void releaseGamepadButton(GamepadButton button) {
    _log('gamepad ${button.name} up');
    _inner.releaseGamepadButton(button);
  }

  @override
  void setLeftStick(double x, double y) {
    _log('left stick ${_amount(x)}, ${_amount(y)}');
    _inner.setLeftStick(x, y);
  }

  @override
  void setRightStick(double x, double y) {
    _log('right stick ${_amount(x)}, ${_amount(y)}');
    _inner.setRightStick(x, y);
  }

  @override
  void setLeftTrigger(double value) {
    _log('left trigger ${_amount(value)}');
    _inner.setLeftTrigger(value);
  }

  @override
  void setRightTrigger(double value) {
    _log('right trigger ${_amount(value)}');
    _inner.setRightTrigger(value);
  }

  @override
  void setAuxiliaryAxis(AuxiliaryAxis axis, double value) {
    _log('aux ${axis.name} ${_amount(value)}');
    _inner.setAuxiliaryAxis(axis, value);
  }

  @override
  void pressDPad(DPadDirection direction) {
    _log('dpad ${direction.name} down');
    _inner.pressDPad(direction);
  }

  @override
  void releaseDPad(DPadDirection direction) {
    _log('dpad ${direction.name} up');
    _inner.releaseDPad(direction);
  }

  @override
  void touchDown(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) => _inner.touchDown(
    pointerId,
    x: x,
    y: y,
    pressure: pressure,
    radius: radius,
  );

  @override
  void touchMove(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  }) => _inner.touchMove(
    pointerId,
    x: x,
    y: y,
    pressure: pressure,
    radius: radius,
  );

  @override
  void touchUp(int pointerId) => _inner.touchUp(pointerId);

  @override
  void touchCancel(int pointerId) => _inner.touchCancel(pointerId);

  @override
  void setTouchpadButton(bool isPressed) => _inner.setTouchpadButton(isPressed);

  @override
  void releaseAll() => _inner.releaseAll();

  @override
  void handleCustomAction(CustomAction action, {required bool isDown}) {
    _log('${_nameOf(action)} ${isDown ? 'down' : 'up'}');
    _inner.handleCustomAction(action, isDown: isDown);
  }

  static String _nameOf(CustomAction action) => switch (action) {
    BeaconAction() => 'beacon',
    NamedCustomAction(:final id) => 'custom $id',
    _ => 'custom ${action.runtimeType}',
  };

  static String _amount(double value) => value.toStringAsFixed(2);
}
