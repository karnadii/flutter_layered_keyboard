import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the KLE example.
///
/// The layout below is written in Dart with `Kle.key` and `Kle.props`,
/// in KLE's own property names. `KleDocument.resolve` places its keys,
/// `toLayer` binds them, and `toSource` writes the same layout back as
/// KLE JSON for keyboard-layout-editor.com. A `KeymapView` shows it with
/// the stacked legend layout, which prints legends the way a keycap does.
void main() => runApp(const ExampleApp());

/// The example app: one KLE layout written in Dart.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final KleDocument _document = KleDocument.rows(
    [
      [
        Kle.key('Esc'),
        Kle.key(
          null,
          x: 1,
          legends: {
            KeyLegendPosition.topLeft: '!',
            KeyLegendPosition.bottomLeft: '1',
          },
        ),
        Kle.key('2\n@'),
        Kle.key('Backspace', w: 2, id: 'backspace'),
      ],
      [
        Kle.key('Tab', w: 1.5),
        Kle.key('Q'),
        Kle.key('W'),
        Kle.key('E'),
        Kle.key('R'),
        Kle.key('Enter', w: 1.5, h: 2, w2: 1.25, x2: 0.25, h2: 1),
      ],
      [
        Kle.props(a: 7),
        Kle.key('Shift', w: 2.25),
        Kle.key('Z'),
        Kle.key('X'),
        Kle.key('C'),
      ],
    ],
    metadata: const KleMetadata(
      name: 'Demo',
      author: 'flutter_layered_keyboard',
    ),
  );

  static final KleLayout _kle = _document.resolve();

  static final Keymap _keymap = Keymap(
    name: _document.metadata.name ?? 'KLE import',
    layers: [_kle.toLayer('base', layoutId: 'kle')],
    layouts: [_kle.toLayout()],
  )..validate();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final theme =
        (brightness == Brightness.dark
                ? KeyboardTheme.materialDark
                : KeyboardTheme.materialLight)
            .copyWith(legendLayout: const KeyLegendLayout.stacked());
    return MaterialApp(
      title: 'KLE example',
      home: Scaffold(
        appBar: AppBar(title: const Text('KLE example')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Wrote ${_kle.keys.length} keys in Dart and exported them '
              'as KLE source.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            KeymapView(
              keymap: _keymap,
              theme: theme,
              sizing: const KeyboardSizing.units(),
            ),
            const SizedBox(height: 16),
            Text('toSource():', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SelectableText(
              _document.toSource(),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
