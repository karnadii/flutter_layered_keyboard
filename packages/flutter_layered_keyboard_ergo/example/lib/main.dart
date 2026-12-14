import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the Ergo example.
///
/// A small split keyboard described in Ergogen-style YAML below:
/// `ErgoConfig.parseYaml` reads it, `resolve` places its points in
/// millimetres, `toLayout` lays them out, and a `KeymapView` shows
/// the result. The host binds each point itself, here by its row.
void main() => runApp(const ExampleApp());

/// The example app: one split board placed from YAML.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final ({Keymap keymap, int count}) _placed = _place();

  /// Resolves [_ergoSource] and builds its keymap.
  static ({Keymap keymap, int count}) _place() {
    final result = ErgoConfig.parseYaml(_ergoSource).resolve();
    final bindings = <String, KeyBinding>{
      for (final point in result.points.values)
        point.meta.name: KeyBinding.character(point.meta.row[0].toUpperCase()),
    };
    final keymap = Keymap(
      name: 'ergo-split',
      layers: [
        KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings),
      ],
      layouts: [result.toLayout()],
    );
    keymap.validate();
    return (keymap: keymap, count: result.points.length);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ergo example',
      home: Scaffold(
        appBar: AppBar(title: const Text('Ergo example')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'A split board from Ergogen-style YAML: '
              '${_placed.count} points, mirrored to the other half.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            KeymapView(
              keymap: _placed.keymap,
              sizing: const KeyboardSizing.units(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two columns of three rows, mirrored to make the other half.
const String _ergoSource = '''
units:
  kx: cx
points:
  zones:
    main:
      key: {spread: kx, padding: cy}
      columns:
        index: {}
        middle: {}
      rows: {top: {}, home: {}, bottom: {}}
  mirror: {ref: main_index_top, distance: 72}
''';
