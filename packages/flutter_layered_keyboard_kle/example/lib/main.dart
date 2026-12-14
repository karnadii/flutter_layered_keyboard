import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the KLE example.
///
/// The layout below is KLE raw data as copied from the site's raw-data
/// tab: no outer brackets, unquoted property names, and a trailing
/// comma. `KleLayout.parse` reads it, `toLayout` places its keys and
/// `toLayer` binds them, and a `KeymapView` shows the result.
void main() => runApp(const ExampleApp());

/// The example app: one imported KLE layout.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final ({Keymap keymap, int count}) _imported = _import();

  /// Parses [_kleSource] and builds its keymap.
  static ({Keymap keymap, int count}) _import() {
    final kle = KleLayout.parse(_kleSource);
    final keymap = Keymap(
      name: kle.metadata.name ?? 'KLE import',
      layers: [kle.toLayer('base', layoutId: 'kle')],
      layouts: [kle.toLayout()],
    );
    keymap.validate();
    return (keymap: keymap, count: kle.keys.length);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KLE example',
      home: Scaffold(
        appBar: AppBar(title: const Text('KLE example')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Imported ${_imported.count} keys from KLE raw data. '
              'The stepped Enter comes from its two rectangles.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            KeymapView(
              keymap: _imported.keymap,
              sizing: const KeyboardSizing.units(),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small layout in KLE's bracketless raw-data form.
const String _kleSource = '''
{name:"Demo",backcolor:"#eeeeee"},
[{w:1.5},"Esc","1","2","3",{w:2},"Backspace"],
[{w:1.5},"Tab","Q","W","E","R",{x:0.25,w:1.25,w2:1.5,h:2,h2:1,x2:-0.25},"Enter"],
[{w:1.75},"Caps Lock","A","S","D","F"],
[{w:2.25},"Shift","Z","X","C",{w:2.75},""]
''';
