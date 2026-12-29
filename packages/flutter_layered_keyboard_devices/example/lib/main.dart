// The keyboard's device parts are marked experimental.
// ignore_for_file: experimental_member_use

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the devices example: a keyboard whose keys drive
/// [EmulatedDevices] instead of typing, with what each device holds
/// shown as text above the keys.
void main() => runApp(const ExampleApp());

/// The example app: emulated devices under a layered keyboard.
class ExampleApp extends StatefulWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  late final EmulatedDevices _devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(buttons: 5),
    gamepad: const EmulatedGamepadConfig(),
  );

  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _buildKeymap(),
    deviceOutput: _devices.attach(),
  );

  String _lastEvent = 'No events yet — press a key.';

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    setState(() => _lastEvent = _describe(event));
  }

  static String _describe(EmulatedDeviceEvent event) => switch (event) {
    EmulatedKeyEvent(:final key, :final isPressed) =>
      '${isPressed ? 'down' : 'up'} '
          '${emulatedKeyLabel(key)?.label ?? key.usbHidUsage.toRadixString(16)}',
    EmulatedMouseButtonEvent(:final button, :final isPressed) =>
      'mouse ${button.name} ${isPressed ? 'down' : 'up'}',
    EmulatedGamepadButtonEvent(:final button, :final isPressed) =>
      'gamepad ${button.name} ${isPressed ? 'down' : 'up'}',
    _ => 'device event',
  };

  static String _held<T>(List<T> held, String Function(T) name) =>
      held.isEmpty ? 'nothing' : held.map(name).join(', ');

  static KeyBinding _key(PhysicalKeyboardKey key, String label) =>
      KeyBinding(action: KeyboardAction.deviceKey(key), label: label);

  static KeyBinding _mouseKey(MouseButton button, String label) =>
      KeyBinding(action: KeyboardAction.mouseButton(button), label: label);

  static KeyBinding _padKey(GamepadButton button, String label) =>
      KeyBinding(action: KeyboardAction.gamepadButton(button), label: label);

  static Keymap _buildKeymap() => Keymap(
    name: 'devices',
    layers: [
      KeyboardLayer.rows('default', [
        [
          _key(PhysicalKeyboardKey.keyW, 'W'),
          _key(PhysicalKeyboardKey.keyA, 'A'),
          _key(PhysicalKeyboardKey.keyS, 'S'),
          _key(PhysicalKeyboardKey.keyD, 'D'),
        ],
        [
          _mouseKey(MouseButton.left, 'Left'),
          _mouseKey(MouseButton.right, 'Right'),
          _mouseKey(MouseButton.middle, 'Middle'),
        ],
        [
          _padKey(GamepadButton.south, 'Pad A'),
          _padKey(GamepadButton.east, 'Pad B'),
          _padKey(GamepadButton.west, 'Pad X'),
          _padKey(GamepadButton.north, 'Pad Y'),
        ],
      ]),
    ],
  );

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Devices example',
      home: Scaffold(
        appBar: AppBar(title: const Text('Devices example')),
        body: Column(
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([
                _devices.keyboard.state,
                _devices.mouse!.state,
                _devices.gamepad!.state,
              ]),
              builder: (context, child) => Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Keyboard held: ${_held(_devices.keyboard.state.value.heldKeys, (key) => emulatedKeyLabel(key)?.label ?? key.usbHidUsage.toRadixString(16))}',
                    ),
                    Text(
                      'Mouse held: ${_held(_devices.mouse!.state.value.buttons, (button) => button.name)}',
                    ),
                    Text(
                      'Gamepad held: ${_held(_devices.gamepad!.state.value.buttons, (button) => button.name)}',
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Last event: $_lastEvent',
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            LayeredKeyboard(controller: _controller),
          ],
        ),
      ),
    );
  }
}
