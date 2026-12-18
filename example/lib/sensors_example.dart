import 'package:material_ui/material_ui.dart';

import 'knobs_example.dart';
import 'xy_pad_example.dart';

/// Which sensor page the wrapper shows.
enum _SensorMode {
  knobs('Knob and slider'),
  xyPad('XY pad');

  const _SensorMode(this.label);

  final String label;
}

/// A page of sensors: the built-in knobs, encoder and sliders over a firefly
/// swarm, and a host-made XY pad.
class SensorsExample extends StatefulWidget {
  /// Creates the sensors page.
  const SensorsExample({super.key});

  @override
  State<SensorsExample> createState() => _SensorsExampleState();
}

class _SensorsExampleState extends State<SensorsExample> {
  _SensorMode _mode = _SensorMode.knobs;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<_SensorMode>(
              showSelectedIcon: false,
              segments: [
                for (final mode in _SensorMode.values)
                  ButtonSegment(value: mode, label: Text(mode.label)),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) =>
                  setState(() => _mode = selection.single),
            ),
          ),
        ),
        Expanded(
          child: switch (_mode) {
            _SensorMode.knobs => const KnobAndSliderExample(),
            _SensorMode.xyPad => const XyPadExample(),
          },
        ),
      ],
    );
  }
}
