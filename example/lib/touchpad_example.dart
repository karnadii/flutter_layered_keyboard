import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// One region slot with three layers: a full touchpad, a scroll pad and a
/// volume wheel, plus a live device inspector.
///
/// Hold Fn to hand the pad over to scrolling, or tap Vol to turn it into a
/// wheel that steps the volume. The layer readout shows what is active.
class TouchpadExample extends StatefulWidget {
  const TouchpadExample({super.key});

  @override
  State<TouchpadExample> createState() => _TouchpadExampleState();
}

class _TouchpadExampleState extends State<TouchpadExample> {
  late final EmulatedDevices _devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
  );

  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _buildKeymap(),
    devices: _devices,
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
      if (_events.length > 16) _events.removeLast();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    super.dispose();
  }

  String _eventText(EmulatedDeviceEvent event) => switch (event) {
    EmulatedMouseButtonEvent(:final button, :final isPressed) =>
      'mouse ${button.name} ${isPressed ? "down" : "up"}',
    MouseMotionEvent(:final dx, :final dy) =>
      'move ${dx.toStringAsFixed(1)}, ${dy.toStringAsFixed(1)}',
    MouseWheelEvent(:final vertical, :final horizontal) =>
      'wheel ${vertical.toStringAsFixed(2)}, ${horizontal.toStringAsFixed(2)}',
    EmulatedKeyEvent(:final key, :final isPressed) =>
      '${isPressed ? "down" : "up"} '
          '${emulatedKeyLabel(key)?.label ?? key.usbHidUsage.toRadixString(16)}',
    TouchpadFrameEvent(:final contacts, :final isButtonPressed) =>
      'touchpad ${contacts.length} contact(s)'
          '${isButtonPressed ? ", click" : ""}',
    _ => event.toString(),
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = KeyboardTheme.fromSeed(
      seedColor: colorScheme.primary,
      brightness: colorScheme.brightness,
    );
    final mouse = _devices.mouse!.state.value;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Touchpad',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _InspectorLine(
                  label: 'Mouse',
                  value: mouse.buttons.isEmpty
                      ? 'nothing held'
                      : mouse.buttons.map((button) => button.name).join(', '),
                ),
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _InspectorLine(
                    label: 'Layers',
                    valueKey: const Key('touchpad-layer'),
                    value: _controller.activeLayerNames.join(' > '),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Hold Fn to scroll with the whole pad, tap Vol to turn it '
                  'into a volume wheel. Drag a finger to move the pointer, '
                  'tap to click, use two fingers to scroll, or swipe with '
                  'three fingers.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Text('Events', style: Theme.of(context).textTheme.titleSmall),
                for (final event in _events)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: Text(
                      _eventText(event),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(controller: _controller, theme: theme, bodyUnits: 5),
      ],
    );
  }
}

class _InspectorLine extends StatelessWidget {
  const _InspectorLine({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value, key: valueKey)),
        ],
      ),
    );
  }
}

const _layout = KeyboardLayout(
  'touchpad',
  ColumnNode([
    LayoutChild.flex(RegionSlot('pad'), 4),
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(KeySlot(KeyId('left')), 1),
        LayoutChild.flex(KeySlot(KeyId('right')), 1),
        LayoutChild.flex(KeySlot(KeyId('click')), 1),
        LayoutChild.flex(KeySlot(KeyId('fn')), 1),
        LayoutChild.flex(KeySlot(KeyId('vol')), 1),
      ]),
      1,
    ),
  ]),
);

const _bindings = {
  KeyId('left'): KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.left),
    label: 'L',
  ),
  KeyId('right'): KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.right),
    label: 'R',
  ),
  KeyId('click'): KeyBinding(
    action: KeyboardAction.touchpadClick(),
    label: '⏺',
  ),
  KeyId('fn'): KeyBinding(
    action: KeyboardAction.layerMomentary('fn'),
    label: 'Fn',
  ),
  KeyId('vol'): KeyBinding(
    action: KeyboardAction.layerToggle('volume'),
    label: 'Vol',
  ),
};

KeyboardKeymap _buildKeymap() => const KeyboardKeymap(
  name: 'touchpad',
  defaultLayerName: 'base',
  layouts: {'touchpad': _layout},
  layers: {
    'base': KeyboardLayer(
      name: 'base',
      layoutId: 'touchpad',
      bindings: _bindings,
      regions: {
        'pad': TouchpadRegion(
          mode: TouchpadMode.mouse(
            tapButtons: TouchpadTapButtons.standard,
            scrolling: TouchpadScrolling(),
            swipes: SwipeShortcuts.windows,
            clickpadZone: ClickpadZone(),
          ),
        ),
      },
    ),
    'fn': KeyboardLayer(
      name: 'fn',
      layoutId: 'touchpad',
      bindings: _bindings,
      regions: {
        'pad': TouchpadRegion(
          mode: TouchpadMode.scroll(),
          layerChange: RegionLayerChange.handOver,
        ),
      },
    ),
    'volume': KeyboardLayer(
      name: 'volume',
      layoutId: 'touchpad',
      bindings: _bindings,
      regions: {
        'pad': WheelRegion(
          output: WheelOutput.actions(
            increase: KeyboardAction.key(ConsumerKeys.volumeUp),
            decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
          ),
          semanticLabel: 'Volume',
        ),
      },
    ),
  },
);
