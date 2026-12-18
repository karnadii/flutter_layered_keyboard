import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

import 'device_event_text.dart';
import 'thinkpad_theme.dart';

/// Emulated keyboard, gamepad and touchpad keys with a live inspector.
///
/// Every key drives a real device model, not text: the chips show what
/// the devices hold, and the log shows what they emit. A key stays held
/// while the finger is down, even if it slides off the key, which is
/// what a real button does. The mouse buttons live on the pointing
/// stick page, in their ThinkPad strip.
class DevicesExample extends StatefulWidget {
  /// Creates the devices page.
  const DevicesExample({super.key});

  @override
  State<DevicesExample> createState() => _DevicesExampleState();
}

class _DevicesExampleState extends State<DevicesExample> {
  late final EmulatedDevices _devices = EmulatedDevices(
    gamepad: const EmulatedGamepadConfig(),
    touchpad: const EmulatedTouchpadConfig(
      widthMm: 100,
      heightMm: 65,
      isClickpad: true,
    ),
  );

  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _buildKeymap(),
    deviceOutput: _devices.attach(),
  );

  final List<EmulatedDeviceEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    setState(() {
      _events.insert(0, event);
      if (_events.length > 20) _events.removeLast();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    super.dispose();
  }

  static KeyBinding _key(PhysicalKeyboardKey key, String label) =>
      KeyBinding(action: KeyboardAction.deviceKey(key), label: label);

  static KeyBinding _button(GamepadButton button, String label) =>
      KeyBinding(action: KeyboardAction.gamepadButton(button), label: label);

  static KeyBinding _dpad(DPadDirection direction, String label) =>
      KeyBinding(action: KeyboardAction.gamepadDPad(direction), label: label);

  static Keymap _buildKeymap() {
    final rows = <List<KeyBinding>>[
      [
        _key(PhysicalKeyboardKey.keyW, 'W'),
        _key(PhysicalKeyboardKey.keyA, 'A'),
        _key(PhysicalKeyboardKey.keyS, 'S'),
        _key(PhysicalKeyboardKey.keyD, 'D'),
        const KeyBinding(
          action: KeyboardAction.deviceKeyChord([
            PhysicalKeyboardKey.controlLeft,
            PhysicalKeyboardKey.keyC,
          ]),
          label: 'Ctrl+C',
        ),
      ],
      [
        _key(PhysicalKeyboardKey.arrowUp, '↑'),
        _key(PhysicalKeyboardKey.arrowLeft, '←'),
        _key(PhysicalKeyboardKey.arrowDown, '↓'),
        _key(PhysicalKeyboardKey.arrowRight, '→'),
        const KeyBinding(
          action: KeyboardAction.touchpadClick(),
          label: 'Click',
        ),
      ],
      [
        _button(GamepadButton.south, 'A'),
        _button(GamepadButton.east, 'B'),
        _button(GamepadButton.west, 'X'),
        _button(GamepadButton.north, 'Y'),
        _button(GamepadButton.start, 'Start'),
      ],
      [
        _dpad(DPadDirection.up, '↑'),
        _dpad(DPadDirection.left, '←'),
        _dpad(DPadDirection.down, '↓'),
        _dpad(DPadDirection.right, '→'),
        const KeyBinding(
          action: KeyboardAction.deviceKey(ConsumerKeys.volumeDown),
          label: 'Vol −',
        ),
        const KeyBinding(
          action: KeyboardAction.deviceKey(ConsumerKeys.volumeUp),
          label: 'Vol +',
        ),
        const KeyBinding(
          action: KeyboardAction.deviceKey(ConsumerKeys.mute),
          label: 'Mute',
        ),
      ],
    ];
    return Keymap(
      name: 'devices',
      defaultLayerName: 'default',
      layers: [KeyboardLayer.rows('default', rows)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = thinkpadTheme(colorScheme.primary);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Devices',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        _devices.releaseAll();
                        setState(_events.clear);
                      },
                      child: const Text('Release all'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Hold a button and slide off the key: it stays held, as '
                  'a real button does, until you lift.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ListenableBuilder(
                      listenable: _devices.keyboard.state,
                      builder: (context, _) {
                        final held = _devices.keyboard.state.value.heldKeys;
                        return _StatusChip(
                          'Keyboard',
                          held.isEmpty
                              ? 'nothing held'
                              : held
                                    .map(
                                      (key) =>
                                          emulatedKeyLabel(key)?.label ??
                                          key.usbHidUsage.toRadixString(16),
                                    )
                                    .join(', '),
                          valueKey: const Key('devices-keyboard'),
                        );
                      },
                    ),
                    ListenableBuilder(
                      listenable: _devices.gamepad!.state,
                      builder: (context, _) {
                        final gamepad = _devices.gamepad!.state.value;
                        return _StatusChip(
                          'Gamepad',
                          [
                            if (gamepad.buttons.isEmpty)
                              'nothing held'
                            else
                              gamepad.buttons.map((b) => b.name).join(', '),
                            'hat ${gamepad.hat.name}',
                          ].join(' • '),
                          valueKey: const Key('devices-gamepad'),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Events', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 132,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _events.isEmpty
                      ? Text(
                          'No events yet — press a key.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        )
                      : ListView(
                          children: [
                            for (final event in _events)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 1,
                                ),
                                child: Text(
                                  deviceEventText(event),
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(controller: _controller, theme: theme),
      ],
    );
  }
}

/// One live status value, as a pill.
class _StatusChip extends StatelessWidget {
  const _StatusChip(this.label, this.value, {this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        Flexible(
          child: Text(
            value,
            key: valueKey,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
