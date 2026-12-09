import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A ThinkPad-style pointing stick: a small stick in the middle of a
/// QWERTY-ish block, three mouse buttons, and a live device inspector.
///
/// Switch the stick between mouse and arrows output, and switch the middle
/// button between scrolling on the device and letting the host do it.
class PointingStickExample extends StatefulWidget {
  /// Creates the pointing stick page.
  const PointingStickExample({super.key});

  @override
  State<PointingStickExample> createState() => _PointingStickExampleState();
}

class _PointingStickExampleState extends State<PointingStickExample> {
  late final EmulatedDevices _devices;
  late final LayeredKeyboardController _controller;

  PointingStickOutput _output = const PointingStickOutput.mouse();
  MiddleButtonScrolling _middleButton = MiddleButtonScrolling.onDevice;
  final List<EmulatedDeviceEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
    );
    _controller = LayeredKeyboardController(
      keymap: _buildKeymap(_output),
      devices: _devices,
    );
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    setState(() {
      _events.insert(0, event);
      if (_events.length > 16) _events.removeLast();
    });
  }

  void _setOutput(PointingStickOutput output) {
    setState(() {
      _output = output;
      _controller.keymap = _buildKeymap(output);
    });
  }

  void _setMiddleButton(MiddleButtonScrolling value) {
    _middleButton = value;
    _setOutput(PointingStickOutput.mouse(middleButton: value));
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
    final isMouse = _output is MousePointingStickOutput;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pointing stick',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ListenableBuilder(
                  listenable: _devices.mouse!.state,
                  builder: (context, _) => _InspectorLine(
                    label: 'Buttons',
                    value: mouse.buttons.isEmpty
                        ? 'nothing held'
                        : mouse.buttons.map((button) => button.name).join(', '),
                  ),
                ),
                _InspectorLine(
                  label: 'Output',
                  valueKey: const Key('pointing-stick-output'),
                  value: isMouse ? 'mouse' : 'arrows',
                ),
                _InspectorLine(
                  label: 'Middle',
                  value: isMouse ? _middleButton.name : 'not used',
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'mouse', label: Text('Mouse')),
                    ButtonSegment(value: 'arrows', label: Text('Arrows')),
                  ],
                  selected: {isMouse ? 'mouse' : 'arrows'},
                  onSelectionChanged: (selection) => _setOutput(
                    selection.first == 'mouse'
                        ? PointingStickOutput.mouse(middleButton: _middleButton)
                        : const PointingStickOutput.arrows(),
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Middle button scrolls on the device'),
                  subtitle: const Text(
                    'Off leaves it to the host (libinput, TPMiddle). On delays '
                    'the click until release and rules out a middle drag.',
                  ),
                  value: _middleButton == MiddleButtonScrolling.onDevice,
                  onChanged: isMouse
                      ? (value) => _setMiddleButton(
                          value
                              ? MiddleButtonScrolling.onDevice
                              : MiddleButtonScrolling.byHost,
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  isMouse
                      ? 'Push the stick between G, H and B to move the pointer. '
                            'Hold the middle button to scroll with it.'
                      : 'Push the stick between G, H and B to send arrows.',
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

LayoutChild _key(String id, [double flex = 1]) =>
    LayoutChild.flex(KeySlot(KeyId(id)), flex);

LayoutChild _region(String id, [double flex = 1]) =>
    LayoutChild.flex(RegionSlot(id, isKeySized: true), flex);

final _layout = KeyboardLayout(
  'pointing-stick',
  ColumnNode([
    LayoutChild.flex(
      RowNode([for (final id in 'qwertyuiop'.split('')) _key(id)]),
      1,
    ),
    LayoutChild.flex(
      RowNode([
        for (final id in 'asdfg'.split('')) _key(id),
        _region('stick'),
        for (final id in 'hjkl'.split('')) _key(id),
      ]),
      1,
    ),
    LayoutChild.flex(
      RowNode([for (final id in 'zxcvbnm'.split('')) _key(id)]),
      1,
    ),
    LayoutChild.flex(RowNode([_key('space', 6)]), 1),
    LayoutChild.flex(RowNode([_key('left'), _key('middle'), _key('right')]), 1),
  ]),
);

final _bindings = <KeyId, KeyBinding>{
  for (final id in 'qwertyuiopasdfghjklzxcvbnm'.split(''))
    KeyId(id): KeyBinding(
      action: KeyboardAction.character(id),
      label: id.toUpperCase(),
    ),
  KeyId('space'): const KeyBinding(
    action: KeyboardAction.space(),
    label: 'Space',
  ),
  KeyId('left'): const KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.left),
    label: 'LMB',
  ),
  KeyId('middle'): const KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.middle),
    label: 'MMB',
  ),
  KeyId('right'): const KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.right),
    label: 'RMB',
  ),
};

KeyboardKeymap _buildKeymap(PointingStickOutput output) => KeyboardKeymap(
  name: 'pointing-stick',
  defaultLayerName: 'base',
  layouts: {'pointing-stick': _layout},
  layers: {
    'base': KeyboardLayer(
      name: 'base',
      layoutId: 'pointing-stick',
      bindings: _bindings,
      regions: {'stick': PointingStickRegion(output: output)},
    ),
  },
);
