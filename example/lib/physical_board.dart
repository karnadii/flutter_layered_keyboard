import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The theme a physical board page shows.
///
/// The material preset for the app's brightness, with printed legends,
/// a keycap style and a case around the key area. KLE and Ergogen
/// imports, the tester and the editor all draw boards you would see on
/// a desk, not the phone keyboard's flat keys.
KeyboardTheme physicalBoardTheme(
  BuildContext context, {
  KeyLegendLayout legends = const KeyLegendLayout.stacked(),
  KeycapStyle keycap = const SculptedKeycap(),
}) {
  final brightness = Theme.of(context).brightness;
  final base = brightness == Brightness.dark
      ? KeyboardTheme.materialDark
      : KeyboardTheme.materialLight;
  return base.copyWith(
    legendLayout: legends,
    keycap: keycap,
    board: base.board.copyWith(
      caseTheme: KeyboardCaseTheme.physical(
        brightness: brightness,
        fit: KeyboardCaseFit.keys,
      ),
    ),
  );
}

/// Switches a page's board between flat and sculpted keycaps.
class KeycapStyleSwitch extends StatelessWidget {
  /// Creates the switch.
  const KeycapStyleSwitch({
    super.key,
    required this.isSculpted,
    required this.onChanged,
  });

  /// Whether the board shows sculpted caps.
  final bool isSculpted;

  /// Called with the chosen style.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: false,
          icon: Icon(Icons.crop_square),
          label: Text('Flat'),
        ),
        ButtonSegment(
          value: true,
          icon: Icon(Icons.keyboard),
          label: Text('Sculpted'),
        ),
      ],
      selected: {isSculpted},
      onSelectionChanged: (selection) => onChanged(selection.single),
    );
  }
}

/// A heading for a section of a showcase page.
class SectionHeading extends StatelessWidget {
  /// Creates a heading with an optional [trailing] action.
  const SectionHeading(this.title, {super.key, this.trailing});

  /// The heading's text.
  final String title;

  /// A control shown at the end of the heading's line.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          ?trailing,
        ],
      ),
    );
  }
}
