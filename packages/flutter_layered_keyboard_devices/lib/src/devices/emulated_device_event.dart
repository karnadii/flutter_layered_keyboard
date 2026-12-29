// The core's device types are marked experimental, and this package follows them.
// ignore_for_file: experimental_member_use

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show
        AuxiliaryAxis,
        GamepadAxis,
        GamepadButton,
        HatSwitchPosition,
        MouseButton;

import 'emulated_touchpad.dart';

/// One thing an emulated device did.
///
/// Receive them with `EmulatedDevices.addEventListener`. Delivery is
/// synchronous and in the order the events happened.
///
/// Closed on purpose: hosts consume these events rather than emit them,
/// so a fifth device kind is modelled in its own package instead.
@immutable
sealed class EmulatedDeviceEvent {
  /// Creates an event.
  const EmulatedDeviceEvent();
}

/// A key of the emulated keyboard went down or up.
final class EmulatedKeyEvent extends EmulatedDeviceEvent {
  /// Creates a key edge for [key].
  const EmulatedKeyEvent(this.key, {required this.isPressed});

  /// The key.
  final PhysicalKeyboardKey key;

  /// True for a press, false for a release.
  final bool isPressed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedKeyEvent &&
          other.key == key &&
          other.isPressed == isPressed;

  @override
  int get hashCode => Object.hash(key, isPressed);

  @override
  String toString() =>
      'EmulatedKeyEvent(${key.usbHidUsage.toRadixString(16)}, '
      'isPressed: $isPressed)';
}

/// A button of the emulated mouse went down or up.
final class EmulatedMouseButtonEvent extends EmulatedDeviceEvent {
  /// Creates a mouse button edge for [button].
  const EmulatedMouseButtonEvent(this.button, {required this.isPressed});

  /// The button.
  final MouseButton button;

  /// True for a press, false for a release.
  final bool isPressed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedMouseButtonEvent &&
          other.button == button &&
          other.isPressed == isPressed;

  @override
  int get hashCode => Object.hash(button, isPressed);

  @override
  String toString() =>
      'EmulatedMouseButtonEvent($button, isPressed: $isPressed)';
}

/// The emulated mouse moved.
final class MouseMotionEvent extends EmulatedDeviceEvent {
  /// Creates a motion event of [dx] and [dy] counts.
  const MouseMotionEvent(this.dx, this.dy);

  /// Horizontal movement in counts, positive to the right.
  final double dx;

  /// Vertical movement in counts, positive down, as in HID.
  final double dy;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MouseMotionEvent && other.dx == dx && other.dy == dy;

  @override
  int get hashCode => Object.hash(dx, dy);

  @override
  String toString() => 'MouseMotionEvent($dx, $dy)';
}

/// The emulated mouse wheel turned.
final class MouseWheelEvent extends EmulatedDeviceEvent {
  /// Creates a wheel event of [vertical] and [horizontal] detents.
  const MouseWheelEvent(this.vertical, this.horizontal);

  /// Vertical detents, positive up, as in HID.
  final double vertical;

  /// Horizontal detents, positive right, as in HID.
  final double horizontal;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MouseWheelEvent &&
          other.vertical == vertical &&
          other.horizontal == horizontal;

  @override
  int get hashCode => Object.hash(vertical, horizontal);

  @override
  String toString() => 'MouseWheelEvent($vertical, $horizontal)';
}

/// A button of the emulated gamepad went down or up.
final class EmulatedGamepadButtonEvent extends EmulatedDeviceEvent {
  /// Creates a gamepad button edge for [button].
  const EmulatedGamepadButtonEvent(this.button, {required this.isPressed});

  /// The button.
  final GamepadButton button;

  /// True for a press, false for a release.
  final bool isPressed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmulatedGamepadButtonEvent &&
          other.button == button &&
          other.isPressed == isPressed;

  @override
  int get hashCode => Object.hash(button, isPressed);

  @override
  String toString() =>
      'EmulatedGamepadButtonEvent($button, isPressed: $isPressed)';
}

/// One of the gamepad's fixed analog axes changed.
final class GamepadAxisEvent extends EmulatedDeviceEvent {
  /// Creates an axis event with the new [value].
  const GamepadAxisEvent(this.axis, this.value);

  /// The axis.
  final GamepadAxis axis;

  /// The new value: -1 to 1 for sticks, 0 to 1 for triggers.
  final double value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GamepadAxisEvent && other.axis == axis && other.value == value;

  @override
  int get hashCode => Object.hash(axis, value);

  @override
  String toString() => 'GamepadAxisEvent($axis, $value)';
}

/// One of the gamepad's auxiliary axes changed.
final class GamepadAuxiliaryAxisEvent extends EmulatedDeviceEvent {
  /// Creates an auxiliary axis event with the new [value].
  const GamepadAuxiliaryAxisEvent(this.axis, this.value);

  /// The axis.
  final AuxiliaryAxis axis;

  /// The new value, in the axis's configured range.
  final double value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GamepadAuxiliaryAxisEvent &&
          other.axis == axis &&
          other.value == value;

  @override
  int get hashCode => Object.hash(axis, value);

  @override
  String toString() => 'GamepadAuxiliaryAxisEvent($axis, $value)';
}

/// The composed hat switch direction changed.
final class HatSwitchEvent extends EmulatedDeviceEvent {
  /// Creates a hat event with the new [position].
  const HatSwitchEvent(this.position);

  /// The new position.
  final HatSwitchPosition position;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HatSwitchEvent && other.position == position;

  @override
  int get hashCode => position.hashCode;

  @override
  String toString() => 'HatSwitchEvent($position)';
}

/// The touchpad reported a digitizer frame.
///
/// Every contact change and every button change emits one. A contact's last
/// frame has `isTouching: false`.
final class TouchpadFrameEvent extends EmulatedDeviceEvent {
  /// Creates a frame.
  const TouchpadFrameEvent({
    required this.scanTime,
    required this.contacts,
    required this.isButtonPressed,
  });

  /// The monotonic time of the frame.
  final Duration scanTime;

  /// The contacts in the frame, ordered by slot id.
  final List<TouchpadContact> contacts;

  /// Whether the touchpad button is pressed.
  final bool isButtonPressed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchpadFrameEvent &&
          other.scanTime == scanTime &&
          listEquals(other.contacts, contacts) &&
          other.isButtonPressed == isButtonPressed;

  @override
  int get hashCode =>
      Object.hash(scanTime, Object.hashAll(contacts), isButtonPressed);

  @override
  String toString() =>
      'TouchpadFrameEvent(scanTime: $scanTime, '
      'contacts: $contacts, isButtonPressed: $isButtonPressed)';
}
