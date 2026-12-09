import 'dart:math' as math;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'gamepad_layouts.dart';
import 'gamepad_readout.dart';

/// Four gamepad-style demos that drive an emulated gamepad.
///
/// Each style is a freely placed [CanvasNode] with shaped keys and touch
/// regions. The readout shows the live gamepad snapshot, buttons, both sticks,
/// triggers and hat, and the last device event.
class GamepadExample extends StatefulWidget {
  const GamepadExample({super.key});

  @override
  State<GamepadExample> createState() => _GamepadExampleState();
}

class _GamepadExampleState extends State<GamepadExample> {
  GamepadStyle _style = GamepadStyle.offsetSticks;
  final ValueNotifier<String> _lastEvent = ValueNotifier('Press a face button');
  final EmulatedDevices _devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(),
    gamepad: const EmulatedGamepadConfig(),
  );
  final Map<GamepadStyle, LayeredKeyboardController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
  }

  /// The controller of [style], made on first use and kept until disposal.
  ///
  /// Keeping one per style means a style switch never disposes a controller
  /// that the mounted keyboard still uses.
  LayeredKeyboardController _controllerFor(GamepadStyle style) =>
      _controllers.putIfAbsent(style, () {
        return LayeredKeyboardController(
          keymap: style.keymap,
          devices: _devices,
        );
      });

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    _lastEvent.value = _eventText(event);
  }

  void _selectStyle(GamepadStyle style) {
    if (style == _style) return;
    setState(() {
      _style = style;
      _lastEvent.value = 'Press a face button';
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _devices.dispose();
    _lastEvent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = _padTheme(colorScheme);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<GamepadStyle>(
              showSelectedIcon: false,
              segments: [
                for (final style in GamepadStyle.values)
                  ButtonSegment(value: style, label: Text(style.label)),
              ],
              selected: {_style},
              onSelectionChanged: (selection) => _selectStyle(selection.single),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              ValueListenableBuilder<EmulatedGamepadState>(
                valueListenable: _devices.gamepad!.state,
                builder: (context, state, _) => Column(
                  spacing: 8,
                  children: [
                    GamepadReadout(state: state),
                    Text(
                      _snapshotText(state),
                      key: const Key('gamepad-snapshot'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        // Digits of one width keep the line from jittering.
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              ValueListenableBuilder<String>(
                valueListenable: _lastEvent,
                builder: (context, value, _) => Text(
                  value,
                  key: const Key('gamepad-last-event'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final aspectRatio = _style.aspectRatio;
                final width = math.min(
                  math.min(constraints.maxWidth, 560.0),
                  constraints.maxHeight * aspectRatio,
                );
                final height = width / aspectRatio;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: LayeredKeyboard(
                        controller: _controllerFor(_style),
                        theme: theme,
                        width: width,
                        height: height,
                        shapeHitPolicy: KeyShapeHitPolicy.nearest,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// The seeded keyboard theme, adjusted from typing keys to pad buttons.
KeyboardTheme _padTheme(ColorScheme colorScheme) {
  final theme = KeyboardTheme.fromSeed(
    seedColor: colorScheme.primary,
    brightness: colorScheme.brightness,
  );
  return theme.copyWith(
    // Equal gaps both ways, or a square slot gives an oval button.
    horizontalKeySpacing: 4,
    verticalKeySpacing: 4,
    keyPadding: const EdgeInsets.all(1),
    // A thumb covers the button it presses, so the colour must be strong
    // enough to show around it. The regions keep the quieter one.
    actionKeyPressedColor: colorScheme.inversePrimary,
    region: KeyboardRegionTheme(pressedColor: theme.actionKeyPressedColor),
  );
}

/// The live gamepad state as two short lines.
String _snapshotText(EmulatedGamepadState state) {
  final buttons = state.buttons.isEmpty
      ? 'none'
      : state.buttons.map((button) => button.name).join(', ');
  return 'buttons: $buttons\n'
      'left: ${_pairText(state.leftStick)}   '
      'right: ${_pairText(state.rightStick)}\n'
      'triggers: ${state.leftTrigger.toStringAsFixed(2)} / '
      '${state.rightTrigger.toStringAsFixed(2)}   '
      'hat: ${state.hat.name}';
}

String _pairText(({double x, double y}) pair) =>
    '${pair.x.toStringAsFixed(2)}, ${pair.y.toStringAsFixed(2)}';

/// A readable line for one device event.
String _eventText(EmulatedDeviceEvent event) => switch (event) {
  EmulatedGamepadButtonEvent(:final button, :final isPressed) =>
    '${button.name} ${isPressed ? "down" : "up"}',
  GamepadAxisEvent(:final axis, :final value) =>
    '${axis.name} ${value.toStringAsFixed(2)}',
  GamepadAuxiliaryAxisEvent(:final axis, :final value) =>
    '${axis.name} ${value.toStringAsFixed(2)}',
  HatSwitchEvent(:final position) => 'hat ${position.name}',
  EmulatedKeyEvent(:final key, :final isPressed) =>
    '${isPressed ? "down" : "up"} '
        '${emulatedKeyLabel(key)?.label ?? key.usbHidUsage.toRadixString(16)}',
  EmulatedMouseButtonEvent(:final button, :final isPressed) =>
    'mouse ${button.name} ${isPressed ? "down" : "up"}',
  MouseMotionEvent(:final dx, :final dy) =>
    'move ${dx.toStringAsFixed(1)}, ${dy.toStringAsFixed(1)}',
  MouseWheelEvent(:final vertical, :final horizontal) =>
    'wheel ${vertical.toStringAsFixed(1)}, ${horizontal.toStringAsFixed(1)}',
  TouchpadFrameEvent(:final contacts, :final isButtonPressed) =>
    'touchpad ${contacts.length} contact(s)'
        '${isButtonPressed ? ", click" : ""}',
};
