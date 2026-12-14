import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the Ergo example.
///
/// A small split keyboard described in Dart with the typed `ErgoConfig`
/// model: `resolve` places its points in millimetres, `toLayout` lays
/// them out in units with the switches they sit on, and a `KeymapView`
/// shows the result. The host binds each point itself, here by its row
/// and column. `toYaml` writes the same config back as Ergogen YAML.
void main() => runApp(const ExampleApp());

/// The example board, written with the typed model.
///
/// `ErgoAngle` and `ErgoUnits` keep the numbers readable: an angle in
/// degrees and Ergogen's millimetre constants.
final ErgoConfig _config = ErgoConfig(
  zones: [
    ErgoZone(
      'main',
      anchor: ErgoAnchor(rotate: ErgoAngle.degrees(4)),
      columns: [
        ErgoColumn('index'),
        ErgoColumn('middle', key: const ErgoKey(stagger: ErgoUnits.cy / 3)),
      ],
      rows: const [ErgoRow('top'), ErgoRow('home'), ErgoRow('bottom')],
    ),
    ErgoZone(
      'thumb',
      anchor: const ErgoAnchor(ref: 'main_index_bottom', shift: (0, -20)),
      columns: [ErgoColumn('thumb')],
      rows: const [ErgoRow('key')],
    ),
  ],
  mirror: const ErgoMirror(ref: 'main_index_top', distance: ErgoUnits.u * 4),
);

/// The letters the example binds, by row and then column.
const _letters = {'top': 'qw', 'home': 'as', 'bottom': 'zx'};

/// The switch each character binding sits on.
const _physicalByCharacter = {
  'q': PhysicalKeyboardKey.keyQ,
  'w': PhysicalKeyboardKey.keyW,
  'a': PhysicalKeyboardKey.keyA,
  's': PhysicalKeyboardKey.keyS,
  'z': PhysicalKeyboardKey.keyZ,
  'x': PhysicalKeyboardKey.keyX,
};

/// Resolves [config] into a keymap, with how many keys it placed.
({Keymap keymap, int keyCount}) importErgogen(ErgoConfig config) {
  final result = config.resolve();
  final bindings = <String, KeyBinding>{
    for (final point in result.points.values)
      point.meta.name: _bindingFor(point),
  };
  // A mirrored half repeats its bindings, so the first point on a
  // switch keeps it.
  final physicalKeys = <String, PhysicalKeyboardKey>{};
  final taken = <PhysicalKeyboardKey>{};
  for (final point in result.points.values) {
    final physical = switch (bindings[point.meta.name]!.action) {
      CharacterAction(:final character) => _physicalByCharacter[character],
      SpaceAction() => PhysicalKeyboardKey.space,
      _ => null,
    };
    if (physical == null || !taken.add(physical)) continue;
    physicalKeys[point.meta.name] = physical;
  }
  final keymap = Keymap(
    name: 'ergo-split',
    layers: [KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings)],
    layouts: [result.toLayout(physicalKeys: physicalKeys)],
  );
  keymap.validate();
  return (keymap: keymap, keyCount: result.points.length);
}

KeyBinding _bindingFor(ErgoPoint point) {
  final letters = _letters[point.meta.row];
  if (letters == null) return const KeyBinding.space();
  final column = point.meta.column == 'index' ? 0 : 1;
  return KeyBinding.character(letters[column]);
}

/// The example app: one split board placed with the typed model.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final ({Keymap keymap, int keyCount}) _placed = importErgogen(_config);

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
      title: 'Ergo example',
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
        appBar: AppBar(title: const Text('Ergo example')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'A split board from the typed model: '
              '${_placed.keyCount} points, mirrored to the other half.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            KeymapView(
              keymap: _placed.keymap,
              theme: theme,
              sizing: const KeyboardSizing.units(),
            ),
            const SizedBox(height: 16),
            Text('toYaml():', style: textTheme.titleSmall),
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
                  _config.toYaml(),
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
