import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A ThinkPad-style pointing stick: a small stick in the middle of a
/// QWERTY-ish block, three mouse buttons, and a live device inspector.
///
/// The stick moves the pointer or types arrows, and does the other one while
/// Fn is held. Its middle button scrolls on the device or leaves that to the
/// host.
class PointingStickExample extends StatefulWidget {
  /// Creates the pointing stick page.
  const PointingStickExample({super.key});

  @override
  State<PointingStickExample> createState() => _PointingStickExampleState();
}

class _PointingStickExampleState extends State<PointingStickExample> {
  late final EmulatedDevices _devices;
  late final LayeredKeyboardController _controller;

  bool _isMouse = true;
  MiddleButtonScrolling _middleButton = MiddleButtonScrolling.onDevice;
  final List<EmulatedDeviceEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
    );
    _controller = LayeredKeyboardController(
      keymap: _buildKeymap(isMouse: _isMouse, middleButton: _middleButton),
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

  void _configure({bool? isMouse, MiddleButtonScrolling? middleButton}) {
    setState(() {
      _isMouse = isMouse ?? _isMouse;
      _middleButton = middleButton ?? _middleButton;
    });
    _controller.keymap = _buildKeymap(
      isMouse: _isMouse,
      middleButton: _middleButton,
    );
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
      '${emulatedKeyLabel(key)?.label ?? "key"} ${isPressed ? "down" : "up"}',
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
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _InspectorLine(
                    label: 'Output',
                    valueKey: const Key('pointing-stick-output'),
                    value: switch (_controller.sensorBinding('stick')) {
                      DirectionBinding() => 'arrows',
                      _ => 'mouse',
                    },
                  ),
                ),
                _InspectorLine(label: 'Middle', value: _middleButton.name),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'mouse', label: Text('Mouse')),
                    ButtonSegment(value: 'arrows', label: Text('Arrows')),
                  ],
                  selected: {_isMouse ? 'mouse' : 'arrows'},
                  onSelectionChanged: (selection) =>
                      _configure(isMouse: selection.single == 'mouse'),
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
                  onChanged: (value) => _configure(
                    middleButton: value
                        ? MiddleButtonScrolling.onDevice
                        : MiddleButtonScrolling.byHost,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isMouse
                      ? 'Push the stick between G, H and B to move the '
                            'pointer, and hold Fn to type arrows with it. '
                            'Hold the middle button to scroll.'
                      : 'Push the stick between G, H and B to type arrows, '
                            'and hold Fn to move the pointer with it.',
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
    LayoutChild.flex(RowNode([_key('fn', 1.5), _key('space', 6)]), 1),
    LayoutChild.flex(RowNode([_key('left'), _key('middle'), _key('right')]), 1),
  ]),
);

final _bindings = <KeyId, KeyBinding>{
  for (final id in 'qwertyuiopasdfghjklzxcvbnm'.split(''))
    KeyId(id): KeyBinding(
      action: KeyboardAction.character(id),
      label: id.toUpperCase(),
    ),
  KeyId('fn'): const KeyBinding(
    action: KeyboardAction.layerMomentary('fn'),
    label: 'Fn',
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

KeyboardKeymap _buildKeymap({
  required bool isMouse,
  required MiddleButtonScrolling middleButton,
}) {
  const mouse = MotionBinding.mouse();
  const arrows = DirectionBinding.arrows();
  return KeyboardKeymap(
    name: 'pointing-stick',
    defaultLayerName: 'base',
    layouts: {'pointing-stick': _layout},
    sensors: {'stick': PointingStickSensor(middleButton: middleButton)},
    layers: {
      'base': KeyboardLayer(
        name: 'base',
        layoutId: 'pointing-stick',
        bindings: _bindings,
        sensorBindings: {'stick': isMouse ? mouse : arrows},
      ),
      'fn': KeyboardLayer(
        name: 'fn',
        layoutId: 'pointing-stick',
        bindings: _bindings,
        sensorBindings: {'stick': isMouse ? arrows : mouse},
      ),
    },
  );
}
