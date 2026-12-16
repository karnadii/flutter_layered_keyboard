import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'thinkpad_theme.dart';

/// A jar of fireflies, lit by knobs and sliders.
///
/// Three knobs set the light itself — hue, saturation and brightness —
/// while sliders ride the animation's speed, glow and hue spread. The
/// big encoder adds or releases fireflies one detent at a time, and
/// tapping it scatters the swarm to new resting places.
///
/// The fireflies are analytic: each one orbits an anchor point, so a
/// trail is the same path sampled a moment earlier. Each one is a solid
/// body inside a Gaussian-blurred glow halo.
class KnobAndSliderExample extends StatefulWidget {
  /// Creates the knob and slider page.
  const KnobAndSliderExample({super.key});

  @override
  State<KnobAndSliderExample> createState() => _KnobAndSliderExampleState();
}

class _KnobAndSliderExampleState extends State<KnobAndSliderExample>
    with TickerProviderStateMixin {
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _keymap,
  );

  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<double> _time = ValueNotifier(0);
  Duration _lastElapsed = Duration.zero;

  static const _maxFireflies = 80;
  int _count = 36;
  List<_Seed> _seeds = _seedSwarm();

  /// The newest sensor events, for the log at the foot of the page.
  final List<String> _events = [];

  @override
  void initState() {
    super.initState();
    _controller.addSensorEventListener(_onSensorEvent);
    _controller.addKeyEventListener(_onKeyEvent);
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _lastElapsed;
    _lastElapsed = elapsed;
    // At speed zero the swarm hangs in the air, and the ticker rests.
    final speed = _value('speed') * 2;
    if (speed == 0) {
      _ticker.stop();
      return;
    }
    _time.value += delta.inMicroseconds / 1e6 * speed;
  }

  void _onSensorEvent(SensorEvent event) {
    if (!mounted) return;
    if (event is SensorStepEvent && event.sensorId == 'swarm') {
      setState(() {
        _count = (_count + event.steps).clamp(0, _maxFireflies);
        _log('swarm ${event.steps > 0 ? '+' : ''}${event.steps} → $_count');
      });
    } else if (event is SensorValueEvent) {
      setState(() {});
      if (!event.isChanging) {
        _log('${event.sensorId} ${(event.value * 100).round()}%');
      }
      if (event.sensorId == 'speed' &&
          !_ticker.isActive &&
          _value('speed') > 0) {
        _ticker.start();
      }
    }
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (!mounted || event.type != LayeredKeyboardEventType.keyTap) return;
    if (event.effectiveAction case NamedCustomAction(id: 'scatter')) {
      setState(() {
        _seeds = _seedSwarm();
        _log('scatter');
      });
    }
  }

  void _log(String entry) {
    _events.insert(0, entry);
    if (_events.length > 16) _events.removeLast();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _controller.dispose();
    super.dispose();
  }

  double _value(String sensorId) => _controller.sensorValue(sensorId) ?? 0;

  static List<_Seed> _seedSwarm() {
    final random = math.Random();
    double between(double min, double max) =>
        min + random.nextDouble() * (max - min);
    return [
      for (var i = 0; i < _maxFireflies; i++)
        (
          ax: between(0.08, 0.92),
          ay: between(0.1, 0.9),
          rx: between(0.02, 0.13),
          ry: between(0.02, 0.11),
          sx: between(0.25, 0.85),
          sy: between(0.3, 0.95),
          px: between(0, math.pi * 2),
          py: between(0, math.pi * 2),
          tw: between(0.7, 2.1),
          tp: between(0, math.pi * 2),
          size: between(0.7, 1.35),
          hueOffset: between(-1, 1),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = thinkpadTheme(colorScheme.primary);
    String percent(String sensorId) => '${(_value(sensorId) * 100).round()}%';

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Knob and slider',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Container(
                  height: _sceneHeight,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                    color: Color(0xFF070B16),
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          container: true,
                          label: '$_count fireflies',
                          child: AnimatedBuilder(
                            animation: _time,
                            builder: (context, _) => CustomPaint(
                              painter: _FireflyPainter(
                                seeds: _seeds,
                                count: _count,
                                time: _time.value,
                                hue: _value('hue') * 359,
                                saturation: _value('saturation'),
                                brightness: _value('brightness'),
                                glow: 0.4 + _value('glow') * 1.8,
                                spread: _value('spread') * 180,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        top: 12,
                        child: Text(
                          'fireflies · $_count',
                          key: const Key('knob-swarm-count'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w700,
                            shadows: const [
                              Shadow(color: Colors.black, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Turn the knobs to relight the swarm — hue, saturation '
                  'and brightness. The encoder adds or releases fireflies '
                  'one detent at a time; tap it to scatter them. The '
                  'sliders set speed, glow and hue spread.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatusChip(
                      'Swarm',
                      '$_count',
                      valueKey: const Key('knob-swarm'),
                    ),
                    _StatusChip('Hue', '${(_value('hue') * 359).round()}°'),
                    _StatusChip('Saturation', percent('saturation')),
                    _StatusChip('Light', percent('brightness')),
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
                          'No events yet — turn a knob.',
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
                                  event,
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
        LayeredKeyboard(
          controller: _controller,
          theme: theme,
          sizing: const KeyboardSizing.stretched(bodyUnits: 5.1),
        ),
      ],
    );
  }
}

/// The scene viewport's height.
const _sceneHeight = 230.0;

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
        Text(
          value,
          key: valueKey,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// Where one firefly rests, wanders and twinkles.
typedef _Seed = ({
  double ax,
  double ay,
  double rx,
  double ry,
  double sx,
  double sy,
  double px,
  double py,
  double tw,
  double tp,
  double size,
  double hueOffset,
});

class _FireflyPainter extends CustomPainter {
  const _FireflyPainter({
    required this.seeds,
    required this.count,
    required this.time,
    required this.hue,
    required this.saturation,
    required this.brightness,
    required this.glow,
    required this.spread,
  });

  final List<_Seed> seeds;
  final int count;
  final double time;
  final double hue;
  final double saturation;
  final double brightness;
  final double glow;
  final double spread;

  static const _night = Color(0xFF070B16);

  Offset _position(_Seed seed, double at, Size size) {
    final x = (seed.ax + seed.rx * math.sin(at * seed.sx + seed.px)).clamp(
      0.02,
      0.98,
    );
    final y = (seed.ay + seed.ry * math.cos(at * seed.sy + seed.py)).clamp(
      0.03,
      0.97,
    );
    return Offset(x * size.width, y * size.height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _night);
    if (brightness == 0 || count == 0) return;

    for (var i = 0; i < count && i < seeds.length; i++) {
      final seed = seeds[i];
      final twinkle = 0.55 + 0.45 * math.sin(time * seed.tw + seed.tp);
      final color = HSLColor.fromAHSL(
        1,
        (hue + seed.hueOffset * spread / 2 + 360) % 360,
        saturation,
        (0.15 + 0.6 * brightness * twinkle).clamp(0.05, 0.85),
      ).toColor();
      final radius = 2.4 * seed.size * glow;
      final at = _position(seed, time, size);

      // Trails first: the same path, a moment earlier and dimmer.
      for (var step = 2; step >= 1; step--) {
        final past = _position(seed, time - step * 0.09, size);
        canvas.drawCircle(
          past,
          radius * (1.6 - step * 0.4),
          Paint()
            ..color = color.withValues(alpha: 0.07 * twinkle)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 1.2),
        );
      }

      // The glow halo is a Gaussian blur around the solid body.
      canvas.drawCircle(
        at,
        radius * 2.6,
        Paint()
          ..color = color.withValues(alpha: 0.14 * twinkle)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 1.6),
      );
      canvas.drawCircle(
        at,
        radius * 1.4,
        Paint()
          ..color = color.withValues(alpha: 0.3 * twinkle)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.9),
      );
      // The body itself stays solid and sharp; only the glow blurs.
      canvas.drawCircle(
        at,
        radius * 0.85,
        Paint()..color = color.withValues(alpha: 0.75 + 0.25 * twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(_FireflyPainter oldDelegate) =>
      oldDelegate.seeds != seeds ||
      oldDelegate.count != count ||
      oldDelegate.time != time ||
      oldDelegate.hue != hue ||
      oldDelegate.saturation != saturation ||
      oldDelegate.brightness != brightness ||
      oldDelegate.glow != glow ||
      oldDelegate.spread != spread;
}

const _keys = {
  'scatter': KeyBinding(
    action: KeyboardAction.custom('scatter'),
    semanticLabel: 'Scatter fireflies',
  ),
};

final _keymap = Keymap(
  name: 'knob-and-slider',
  defaultLayerName: 'base',
  layouts: const [
    KeyboardLayout(
      'knob-and-slider',
      ColumnNode([
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(SensorSlot('hue', isKeySized: true), 1),
            LayoutChild.flex(SensorSlot('saturation', isKeySized: true), 1),
            LayoutChild.flex(SensorSlot('brightness', isKeySized: true), 1),
          ]),
          2,
        ),
        LayoutChild.flex(
          RowNode([
            // Same width as a knob above, and the same gap after it.
            LayoutChild.flex(SensorSlot('swarm', isKeySized: true), 1),
            LayoutChild.flex(
              ColumnNode([
                LayoutChild.flex(SensorSlot('speed', isKeySized: true), 1),
                LayoutChild.flex(SensorSlot('glow', isKeySized: true), 1),
              ]),
              2,
            ),
          ]),
          2,
        ),
        LayoutChild.flex(SensorSlot('spread', isKeySized: true), 1.1),
      ]),
    ),
  ],
  layers: const [
    KeyboardLayer(name: 'base', layoutId: 'knob-and-slider', bindings: _keys),
  ],
  sensors: const {
    'hue': KnobSensor(
      steps: 36,
      initialValue: 0.22,
      label: 'HUE',
      semanticLabel: 'Hue',
    ),
    'saturation': KnobSensor(
      steps: 20,
      initialValue: 0.85,
      label: 'SAT',
      semanticLabel: 'Saturation',
    ),
    'brightness': KnobSensor(
      steps: 20,
      initialValue: 0.65,
      label: 'LIGHT',
      semanticLabel: 'Brightness',
    ),
    'swarm': RotaryEncoderSensor(
      detentsPerTurn: 24,
      pressKeyId: 'scatter',
      label: 'SWARM',
      semanticLabel: 'Firefly count encoder',
    ),
    'speed': SliderSensor(
      axis: Axis.horizontal,
      steps: 40,
      initialValue: 0.5,
      label: 'SPEED',
      semanticLabel: 'Animation speed',
    ),
    'glow': SliderSensor(
      axis: Axis.horizontal,
      steps: 20,
      initialValue: 0.45,
      label: 'GLOW',
      semanticLabel: 'Glow size',
    ),
    'spread': SliderSensor(
      axis: Axis.horizontal,
      steps: 36,
      initialValue: 0.3,
      label: 'SPREAD',
      semanticLabel: 'Hue spread',
    ),
  },
);
