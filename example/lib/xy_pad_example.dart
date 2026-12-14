import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'extensions/xy_pad.dart';

/// A page with a host-made XY pad sensor.
///
/// On the base layer the pad reports its x as sensor value events; with
/// the FN key's arrows layer on, dragging it sends arrow keys instead.
class XyPadExample extends StatefulWidget {
  /// Creates the XY pad page.
  const XyPadExample({super.key});

  @override
  State<XyPadExample> createState() => _XyPadExampleState();
}

class _XyPadExampleState extends State<XyPadExample> {
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: xyPadKeymap,
    onKeyEvent: _onKeyEvent,
  );

  /// The newest sensor events, for the log at the foot of the page.
  final List<String> _events = [];
  Offset _position = const Offset(0.5, 0.5);
  String _lastKey = 'none yet';

  @override
  void initState() {
    super.initState();
    _controller.addSensorEventListener(_onSensorEvent);
  }

  void _onSensorEvent(SensorEvent event) {
    if (!mounted) return;
    if (event case CustomSensorEvent(
      id: xyEventId,
      data: final XyPadPoint point,
    )) {
      setState(() {
        _position = point.position;
        _log(
          'xy ${_percent(_position.dx)}, ${_percent(_position.dy)}'
          '${point.isChanging ? '…' : ' done'}',
        );
      });
    }
  }

  static String _percent(double value) => '${(value * 100).round()}%';

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (!mounted || event.type != LayeredKeyboardEventType.keyTap) return;
    setState(() {
      _lastKey = '${event.effectiveAction.runtimeType}';
      _log('key $_lastKey');
    });
  }

  void _log(String entry) {
    _events.insert(0, entry);
    if (_events.length > 14) _events.removeLast();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = xyPadTheme(
      Theme.of(context).brightness == Brightness.dark
          ? KeyboardTheme.materialDark
          : KeyboardTheme.materialLight,
    );
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'XY pad (your own sensor)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Drag on the pad: on the base layer it reports its point. '
                  'Tap FN for the arrows layer, then drags send arrow keys.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Readout(
                      label: 'X',
                      value: _percent(_position.dx),
                      valueKey: const Key('xy-x'),
                    ),
                    _Readout(
                      label: 'Y',
                      value: _percent(_position.dy),
                      valueKey: const Key('xy-y'),
                    ),
                    _Readout(
                      label: 'Last key',
                      value: _lastKey,
                      valueKey: const Key('xy-last-key'),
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
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _events.isEmpty
                      ? Text(
                          'No events yet — drag on the pad.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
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
          sizing: const KeyboardSizing.stretched(bodyUnits: 2),
          behavior: const KeyboardBehavior(enableFocusNavigation: true),
        ),
      ],
    );
  }
}

/// One live readout, as a pill.
class _Readout extends StatelessWidget {
  const _Readout({
    required this.label,
    required this.value,
    required this.valueKey,
  });

  final String label;
  final String value;
  final Key valueKey;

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
