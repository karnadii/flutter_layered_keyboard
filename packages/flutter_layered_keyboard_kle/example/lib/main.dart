import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

/// Imports a keyboard-layout-editor.com layout and shows it.
///
/// The source below is KLE raw data as the site's "Raw data" tab gives
/// it: no outer brackets and unquoted property names. `KleLayout.parse`
/// reads it, `toLayout` places its keys (the stepped Enter becomes a
/// polygon) and `toLayer` binds them from their legends.
void main() => runApp(const ExampleApp());

/// Parses [source] into a keymap, with how many keys it placed.
({Keymap keymap, int keyCount}) importKle(String source) {
  final kle = KleLayout.parse(source);
  final keymap = Keymap(
    name: kle.metadata.name ?? 'KLE import',
    layers: [kle.toLayer('base', layoutId: 'kle')],
    layouts: [kle.toLayout()],
  );
  keymap.validate();
  return (keymap: keymap, keyCount: kle.keys.length);
}

/// The example app: one imported KLE layout.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final _imported = importKle(_kleSource);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Import KLE',
      home: Scaffold(
        appBar: AppBar(title: const Text('Import KLE')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Imported ${_imported.keyCount} keys from KLE raw data.'),
            const SizedBox(height: 16),
            KeymapView(keymap: _imported.keymap),
          ],
        ),
      ),
    );
  }
}

/// A compact board with a stepped Enter, in KLE's raw-data form.
const String _kleSource = '''
{name:"Stepped Enter"},
[{w:1.5},"Esc","1","2","3",{w:2},"Backspace"],
[{w:1.5},"Tab","Q","W","E","R",{x:0.25,w:1.25,w2:1.5,h:2,h2:1,x2:-0.25},"Enter"],
[{w:1.75},"Caps Lock","A","S","D","F"],
[{w:2.25},"Shift","Z","X","C",{w:2.75},""]''';
