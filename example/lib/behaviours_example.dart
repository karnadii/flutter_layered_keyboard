import 'package:material_ui/material_ui.dart';

import 'caps_behavior_example.dart';
import 'tap_dance_example.dart';

/// Which behaviour page the wrapper shows.
enum _BehaviourMode {
  builtIn('Built-in'),
  yourOwn('Your own');

  const _BehaviourMode(this.label);

  final String label;
}

/// A page of key behaviours: the built-in tap dance and mod-morph keys, and
/// a host-made caps behaviour.
class BehavioursExample extends StatefulWidget {
  /// Creates the behaviours page.
  const BehavioursExample({super.key});

  @override
  State<BehavioursExample> createState() => _BehavioursExampleState();
}

class _BehavioursExampleState extends State<BehavioursExample> {
  _BehaviourMode _mode = _BehaviourMode.builtIn;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<_BehaviourMode>(
              showSelectedIcon: false,
              segments: [
                for (final mode in _BehaviourMode.values)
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
            _BehaviourMode.builtIn => const TapDanceExample(),
            _BehaviourMode.yourOwn => const CapsBehaviorExample(),
          },
        ),
      ],
    );
  }
}
