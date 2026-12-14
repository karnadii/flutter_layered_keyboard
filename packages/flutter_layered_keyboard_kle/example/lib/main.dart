import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the KLE example.
///
/// The layout below is written in Dart with `Kle.key` and `Kle.props`,
/// in KLE's own property names. `KleDocument.resolve` places its keys,
/// `inferPhysicalKeys` says which switch each key is, `toLayer` binds
/// them, and `toSource` writes the same layout back as KLE JSON for
/// keyboard-layout-editor.com. A `KeymapView` shows it with the stacked
/// legend layout, which prints legends the way a keycap does.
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

  static final KlePhysicalKeyMapping _physical = _kle.inferPhysicalKeys();

  static final Keymap _keymap = Keymap(
    name: _document.metadata.name ?? 'KLE import',
    layers: [_kle.toLayer('base', layoutId: 'kle')],
    layouts: [_kle.toLayout(physicalKeys: _physical.keys)],
  )..validate();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark
        ? KeyboardTheme.materialDark
        : KeyboardTheme.materialLight;
    final theme = base.copyWith(
      legendLayout: const KeyLegendLayout.stacked(),
      keycap: const SculptedKeycap(),
      board: base.board.copyWith(
        caseTheme: KeyboardCaseTheme.physical(
          brightness: Theme.of(context).brightness,
          fit: KeyboardCaseFit.keys,
        ),
      ),
    );
    final textTheme = Theme.of(context).textTheme;
    return MaterialApp(
      title: 'KLE example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: Scaffold(
        appBar: AppBar(title: const Text('KLE example')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Wrote ${_kle.keys.length} keys in Dart and exported them '
              'as KLE source. ${_physical.keys.length} of them know which '
              'switch they are.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            KeymapView(
              keymap: _keymap,
              theme: theme,
              sizing: const KeyboardSizing.units(),
            ),
            if (_physical.unmapped.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${_physical.unmapped.length} keys have no switch: '
                '${[for (final key in _physical.unmapped) key.primaryLabel ?? key.id].join(', ')}',
                style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
              ),
            ],
            const SizedBox(height: 16),
            Text('toSource():', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Container(
              height: 200,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  _document.toSource(),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
