import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';

/// A readable line for one device event, shared by the inspector pages.
String deviceEventText(EmulatedDeviceEvent event) => switch (event) {
  EmulatedKeyEvent(:final key, :final isPressed) =>
    '${isPressed ? "down" : "up"} '
        '${emulatedKeyLabel(key)?.label ?? key.usbHidUsage.toRadixString(16)}',
  EmulatedMouseButtonEvent(:final button, :final isPressed) =>
    'mouse ${button.name} ${isPressed ? "down" : "up"}',
  EmulatedGamepadButtonEvent(:final button, :final isPressed) =>
    'pad ${button.name} ${isPressed ? "down" : "up"}',
  HatSwitchEvent(:final position) => 'hat ${position.name}',
  MouseMotionEvent(:final dx, :final dy) =>
    'move ${dx.toStringAsFixed(1)}, ${dy.toStringAsFixed(1)}',
  MouseWheelEvent(:final vertical, :final horizontal) =>
    'wheel ${vertical.toStringAsFixed(1)}, ${horizontal.toStringAsFixed(1)}',
  GamepadAxisEvent(:final axis, :final value) =>
    '${axis.name} ${value.toStringAsFixed(2)}',
  GamepadAuxiliaryAxisEvent(:final axis, :final value) =>
    '${axis.name} ${value.toStringAsFixed(2)}',
  TouchpadFrameEvent(:final contacts, :final isButtonPressed) =>
    'touchpad ${contacts.length} contact(s)'
        '${isButtonPressed ? ", click" : ""}',
};
