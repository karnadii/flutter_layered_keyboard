import 'package:material_ui/material_ui.dart';

import 'hhkb_example.dart';
import 'virtual_keyboard_example.dart';

/// Which full-board page the wrapper shows.
enum _BoardMode {
  virtual('KLE / Ergogen'),
  hhkb('HHKB');

  const _BoardMode(this.label);

  final String label;
}

/// A page of full on-screen boards: the KLE and Ergogen virtual keyboards,
/// and the HHKB Studio board with its stick and mouse buttons.
class VirtualBoardsExample extends StatefulWidget {
  /// Creates the full-board page.
  const VirtualBoardsExample({super.key});

  @override
  State<VirtualBoardsExample> createState() => _VirtualBoardsExampleState();
}

class _VirtualBoardsExampleState extends State<VirtualBoardsExample> {
  _BoardMode _mode = _BoardMode.virtual;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<_BoardMode>(
              showSelectedIcon: false,
              segments: [
                for (final mode in _BoardMode.values)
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
            _BoardMode.virtual => const VirtualKeyboardExample(),
            _BoardMode.hhkb => const HhkbExample(),
          },
        ),
      ],
    );
  }
}
