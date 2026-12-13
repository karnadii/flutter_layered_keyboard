import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'engines/hat_switch_composer.dart';
import 'gamepad_button.dart';
import 'host_keyboard_layout.dart';
import 'keyboard_leds.dart';
import 'mouse_button.dart';

/// Where the keyboard's device actions and sensors send their output.
///
/// A controller sends every device press, axis and touch here, and reads
/// what the output has and which host layout it types into from the
/// capability getters. The emulated devices in
/// `flutter_layered_keyboard_devices` provide one with
/// `EmulatedDevices.attach()`.
abstract interface class DeviceOutput {
  /// The layout of the host this output types into, or null when it has none.
  ///
  /// Character keys reach the output only through a layout: without one they
  /// are dropped from device output, because the right key depends on the
  /// host's layout.
  HostKeyboardLayout? get hostLayout;

  /// The LEDs the host last reported, or null when they are unknown.
  ValueListenable<KeyboardLeds?> get keyboardLeds;

  /// How many mouse buttons this output has, or 0 when it has no mouse.
  int get mouseButtonCount;

  /// Whether the mouse wheel can also tilt sideways.
  bool get hasHorizontalWheel;

  /// Whether this output has a gamepad.
  bool get hasGamepad;

  /// Whether this output has a touchpad.
  bool get hasTouchpad;

  /// The range of [axis]: its lowest and highest device values and the
  /// value it rests at, or null when this output has no such axis.
  ///
  /// A sensor maps the value it holds onto the axis through the range, so a
  /// centred stick gives the resting value and a full lean an extreme.
  ({double min, double max, double restingValue})? auxiliaryAxis(
    AuxiliaryAxis axis,
  );

  /// Presses [key].
  void pressKey(PhysicalKeyboardKey key);

  /// Releases one press of [key].
  void releaseKey(PhysicalKeyboardKey key);

  /// Presses a mouse [button].
  void pressMouseButton(MouseButton button);

  /// Releases one press of a mouse [button].
  void releaseMouseButton(MouseButton button);

  /// Moves the mouse by [dx] and [dy] counts.
  ///
  /// Y is positive down, as in HID. A zero move emits nothing.
  void moveMouse(double dx, double dy);

  /// Turns the mouse wheel by [vertical] and [horizontal] detents.
  ///
  /// The vertical amount is positive up and the horizontal one positive
  /// right, as in HID.
  void scrollMouse({double vertical = 0, double horizontal = 0});

  /// Presses a gamepad [button].
  void pressGamepadButton(GamepadButton button);

  /// Releases one press of a gamepad [button].
  void releaseGamepadButton(GamepadButton button);

  /// Sets the left stick, clamped to the unit circle.
  ///
  /// Y is positive down, as in HID.
  void setLeftStick(double x, double y);

  /// Sets the right stick, clamped to the unit circle.
  ///
  /// Y is positive down, as in HID.
  void setRightStick(double x, double y);

  /// Sets the left trigger, clamped from 0 to 1.
  void setLeftTrigger(double value);

  /// Sets the right trigger, clamped from 0 to 1.
  void setRightTrigger(double value);

  /// Sets an auxiliary axis to [value], clamped to its range.
  void setAuxiliaryAxis(AuxiliaryAxis axis, double value);

  /// Presses a D-pad cardinal, which feeds the hat switch.
  void pressDPad(DPadDirection direction);

  /// Releases one press of a D-pad cardinal.
  void releaseDPad(DPadDirection direction);

  /// Starts a touchpad contact for [pointerId].
  ///
  /// [x] and [y] are normalised from 0 to 1. [pressure] and [radius] are
  /// optional, as on a digitizer that reports them.
  void touchDown(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  });

  /// Moves the contact of [pointerId].
  ///
  /// Omitted [pressure] and [radius] keep their previous value.
  void touchMove(
    int pointerId, {
    required double x,
    required double y,
    double? pressure,
    double? radius,
  });

  /// Lifts the contact of [pointerId].
  void touchUp(int pointerId);

  /// Cancels the contact of [pointerId].
  void touchCancel(int pointerId);

  /// Presses or releases the touchpad button.
  void setTouchpadButton(bool isPressed);

  /// Releases everything this output holds.
  ///
  /// Held keys and buttons go up, axes return to their resting values and
  /// touchpad contacts lift, so nothing stays pressed on the other side.
  void releaseAll();
}
