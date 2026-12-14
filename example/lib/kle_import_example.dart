import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

/// A small KLE layout the page starts from.
const kleDemoSource = '''
[
  {"name": "Demo", "backcolor": "#eeeeee"},
  [{"w": 1.5}, "Esc", "1", "2", "3", {"w": 2}, "Backspace"],
  [{"w": 1.5}, "Tab", "Q", "W", "E", "R",
   {"x": 0.25, "w": 1.25, "w2": 1.5, "h": 2, "h2": 1, "x2": -0.25}, "Enter"],
  [{"w": 1.75}, "Caps Lock", "A", "S", "D", "F"],
  [{"w": 2.25}, "Shift", "Z", "X", "C", {"w": 2.75}, ""]
]
''';

/// Paste KLE JSON and see it as a keyboard at true units.
///
/// The text is parsed with `KleLayout.parse` from
/// `flutter_layered_keyboard_kle`, laid out with `toLayout` and bound
/// with `toLayer`, and shown in a `KeymapView` sized with
/// `KeyboardSizing.units()`, so keys keep the proportions KLE drew
/// them at. A parse error is reported with its row and key instead of
/// breaking the page.
class KleImportExample extends StatefulWidget {
  /// Creates the KLE import page.
  const KleImportExample({super.key});

  @override
  State<KleImportExample> createState() => _KleImportExampleState();
}

class _KleImportExampleState extends State<KleImportExample> {
  final TextEditingController _source = TextEditingController(
    text: kleDemoSource,
  );
  Keymap? _keymap;
  String? _error;
  int _keyCount = 0;

  @override
  void initState() {
    super.initState();
    final result = _tryImport();
    _keymap = result.keymap;
    _keyCount = result.count;
    _error = result.error;
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  ({Keymap? keymap, int count, String? error}) _tryImport() {
    try {
      final kle = KleLayout.parse(_source.text);
      final keymap = Keymap(
        name: kle.metadata.name ?? 'KLE import',
        layers: [kle.toLayer('base', layoutId: 'kle')],
        layouts: [kle.toLayout()],
      );
      keymap.validate();
      return (keymap: keymap, count: kle.keys.length, error: null);
    } on KleFormatException catch (error) {
      return (keymap: null, count: 0, error: error.toString());
    } on ArgumentError catch (error) {
      return (keymap: null, count: 0, error: '${error.message}');
    }
  }

  void _import() {
    final result = _tryImport();
    setState(() {
      _keymap = result.keymap;
      _keyCount = result.count;
      _error = result.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final keymap = _keymap;
    // KLE draws a keycap, so the imported board prints its legends stacked:
    // the shifted form stays above the base character instead of changing
    // with Shift, and a letter prints once, in upper case.
    final theme =
        (Theme.of(context).brightness == Brightness.dark
                ? KeyboardTheme.materialDark
                : KeyboardTheme.materialLight)
            .copyWith(legendLayout: const KeyLegendLayout.stacked());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Paste KLE JSON, then import it. The stepped Enter below '
          'comes from its two rectangles.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('kle-source-field'),
          controller: _source,
          minLines: 4,
          maxLines: 9,
          decoration: const InputDecoration(
            labelText: 'KLE JSON',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton(onPressed: _import, child: const Text('Import')),
            const SizedBox(width: 12),
            if (error == null && keymap != null)
              Text('Imported $_keyCount keys'),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        if (keymap != null)
          KeymapView(
            keymap: keymap,
            theme: theme,
            sizing: const KeyboardSizing.units(),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
