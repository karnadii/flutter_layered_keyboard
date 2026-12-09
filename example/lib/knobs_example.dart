import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A control panel: rotary encoders, rotary and sliding potentiometers, among
/// keys and on their own.
///
/// The lamp follows the hue knob, the light fader and the size encoder through
/// sensor events. The encoder among the keys sends volume keys instead. A tap
/// mutes, and turning it while it is held down changes the track: its press is a
/// key that switches to another layer.
class KnobsExample extends StatefulWidget {
  /// Creates the knobs page.
  const KnobsExample({super.key});

  @override
  State<KnobsExample> createState() => _KnobsExampleState();
}

class _KnobsExampleState extends State<KnobsExample> {
  late final EmulatedDevices _devices = EmulatedDevices(
    gamepad: const EmulatedGamepadConfig(
      auxiliaryAxes: {AuxiliaryAxis.dial: AuxiliaryAxisConfig(isBipolar: true)},
    ),
  );

  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _keymap,
    devices: _devices,
  );

  final List<String> _keys = [];
  int _size = 12;

  @override
  void initState() {
    super.initState();
    _controller.addSensorEventListener(_onSensorEvent);
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onSensorEvent(SensorEvent event) {
    if (!mounted) return;
    setState(() {
      if (event case SensorStepEvent(sensorId: 'size', :final steps)) {
        _size = (_size + steps).clamp(4, 20);
      }
    });
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted || event is! EmulatedKeyEvent || !event.isPressed) return;
    setState(() {
      _keys.insert(0, emulatedKeyLabel(event.key)?.label ?? 'key');
      if (_keys.length > 6) _keys.removeLast();
    });
  }

  void _reset() {
    setState(() => _size = 12);
    _controller
      ..setSensorValue('hue', 0.6)
      ..setSensorValue('light', 0.6)
      ..setSensorValue('balance', 0.5);
  }

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    super.dispose();
  }

  double _value(String sensorId) => _controller.sensorValue(sensorId) ?? 0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dial =
        _devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.dial] ?? 0;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SizedBox(
                  height: 200,
                  child: Center(
                    child: _Lamp(
                      diameter: _size * 9,
                      color: HSLColor.fromAHSL(
                        1,
                        _value('hue') * 359,
                        0.85,
                        0.15 + _value('light') * 0.6,
                      ).toColor(),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _Readout('Size', '$_size', const Key('size-value')),
                    _Readout('Hue', '${(_value('hue') * 359).round()}°'),
                    _Readout(
                      'Light',
                      '${(_value('light') * 100).round()}%',
                      const Key('light-value'),
                    ),
                    _Readout('Dial axis', dial.toStringAsFixed(2)),
                    _Readout('Keys', _keys.isEmpty ? '–' : _keys.join(' ')),
                    TextButton(onPressed: _reset, child: const Text('Reset')),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Turn the small encoder for the volume and tap it to mute. '
                  'Rest a finger on it until it goes down, then turn it to '
                  'change the track.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          bodyUnits: 6,
          theme: KeyboardTheme.fromSeed(
            seedColor: colorScheme.primary,
            brightness: colorScheme.brightness,
          ),
        ),
      ],
    );
  }
}

class _Lamp extends StatelessWidget {
  const _Lamp({required this.diameter, required this.color});

  final double diameter;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: diameter,
    height: diameter,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 32),
      ],
    ),
  );
}

class _Readout extends StatelessWidget {
  const _Readout(this.label, this.value, [this.valueKey]);

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Chip(
    label: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label  '),
        Text(
          value,
          key: valueKey,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

const _keys = {
  KeyId('previous'): KeyBinding(
    action: KeyboardAction.key(ConsumerKeys.scanPrevious),
    icon: Icons.skip_previous,
    semanticLabel: 'Previous track',
  ),
  KeyId('play'): KeyBinding(
    action: KeyboardAction.key(ConsumerKeys.playPause),
    icon: Icons.play_arrow,
    semanticLabel: 'Play or pause',
  ),
  KeyId('next'): KeyBinding(
    action: KeyboardAction.key(ConsumerKeys.scanNext),
    icon: Icons.skip_next,
    semanticLabel: 'Next track',
  ),
  KeyId('volumePress'): KeyBinding(
    action: KeyboardAction.holdTap(
      tap: KeyboardAction.key(ConsumerKeys.mute),
      hold: KeyboardAction.layerMomentary('tracks'),
    ),
  ),
};

final _keymap = KeyboardKeymap(
  name: 'knobs',
  defaultLayerName: 'base',
  layouts: const {
    'knobs': KeyboardLayout(
      'knobs',
      ColumnNode([
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(RegionSlot('size'), 3),
            LayoutChild.flex(RegionSlot('hue'), 3),
            LayoutChild.flex(RegionSlot('light'), 1.5),
          ]),
          3,
        ),
        LayoutChild.flex(RegionSlot('balance'), 1.3),
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(KeySlot(KeyId('previous')), 1),
            LayoutChild.flex(KeySlot(KeyId('play')), 1),
            LayoutChild.flex(KeySlot(KeyId('next')), 1),
            LayoutChild.flex(RegionSlot('volume', isKeySized: true), 1),
          ]),
          1.3,
        ),
      ]),
    ),
  },
  layers: const {
    'base': KeyboardLayer(
      name: 'base',
      layoutId: 'knobs',
      bindings: _keys,
      sensorBindings: {
        'balance': MotionBinding.axis(AuxiliaryAxis.dial),
        'volume': StepBinding(
          increase: KeyboardAction.key(ConsumerKeys.volumeUp),
          decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
        ),
      },
    ),
    'tracks': KeyboardLayer(
      name: 'tracks',
      layoutId: 'knobs',
      bindings: _keys,
      sensorBindings: {
        'volume': StepBinding(
          increase: KeyboardAction.key(ConsumerKeys.scanNext),
          decrease: KeyboardAction.key(ConsumerKeys.scanPrevious),
        ),
      },
    ),
  },
  sensors: const {
    'size': RotaryEncoderSensor(label: 'SIZE', semanticLabel: 'Size'),
    'hue': KnobSensor(initialValue: 0.6, label: 'HUE', semanticLabel: 'Hue'),
    'light': SliderSensor(
      steps: 10,
      initialValue: 0.6,
      label: 'LIGHT',
      semanticLabel: 'Light',
    ),
    'balance': SliderSensor(
      axis: Axis.horizontal,
      initialValue: 0.5,
      originValue: 0.5,
      semanticLabel: 'Balance',
    ),
    'volume': RotaryEncoderSensor(
      pressKey: KeyId('volumePress'),
      semanticLabel: 'Volume',
    ),
  },
);
