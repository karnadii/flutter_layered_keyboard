import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:material_ui/material_ui.dart';

import 'import/layout_import_page.dart';

/// A 36-key split: a five-column matrix with a splayed ring column and
/// per-column stagger, a three-key thumb fan, the half rotated and
/// mirrored to the other side.
const ergoSplit36Source = '''
meta:
  engine: 4.3.0
points:
  zones:
    matrix:
      anchor:
        rotate: 5
      columns:
        pinky:
        ring:
          key.splay: -5
          key.origin: [-12, -19]
          key.stagger: 12
        middle:
          key.stagger: 5
        index:
          key.stagger: -6
        inner:
          key.stagger: -2
      rows:
        bottom:
        home:
        top:
    thumbfan:
      anchor:
        ref: matrix_inner_bottom
        shift: [-7, -19]
      columns:
        near:
        home:
          key.spread: 21.25
          key.splay: -28
          key.origin: [-11.75, -9]
        far:
          key.spread: 21.25
          key.splay: -28
          key.origin: [-9.5, -9]
      rows:
        thumb:
  rotate: -20
  mirror:
    ref: matrix_pinky_home
    distance: 223.7529778
''';

/// A small split written in Dart with the typed model: three staggered
/// columns and one thumb key, mirrored.
///
/// The page shows it as YAML, which [ErgoConfig.toYaml] writes from the
/// model, so the preset round-trips through the same parser as pasted
/// source. [ErgoAngle] and [ErgoUnits] are the model's typed angle and
/// unit constants.
final ErgoConfig ergoSmallSplitConfig = ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: ErgoAnchor(rotate: ErgoAngle.degrees(3)),
      columns: [
        ErgoColumn('ring'),
        ErgoColumn('middle', key: const ErgoKey(stagger: 5)),
        ErgoColumn('index', key: const ErgoKey(stagger: -3)),
      ],
      rows: const [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumb',
      anchor: const ErgoAnchor(ref: 'matrix_index_bottom', shift: (0, -22)),
      columns: [ErgoColumn('thumb', key: const ErgoKey(splay: -15))],
      rows: const [ErgoRow('key')],
    ),
  ],
  mirror: const ErgoMirror(
    ref: 'matrix_ring_home',
    distance: ErgoUnits.u * 7.5,
  ),
);

/// [ergoSplit36Source] as Dart, shown on the page.
const ergoSplit36Dart = '''ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: const ErgoAnchor(rotate: ErgoAngle.degrees(5)),
      columns: const [
        ErgoColumn('pinky'),
        ErgoColumn(
          'ring',
          key: ErgoKey(splay: -5, origin: (-12, -19), stagger: 12),
        ),
        ErgoColumn('middle', key: ErgoKey(stagger: 5)),
        ErgoColumn('index', key: ErgoKey(stagger: -6)),
        ErgoColumn('inner', key: ErgoKey(stagger: -2)),
      ],
      rows: const [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumbfan',
      anchor: const ErgoAnchor(
        ref: 'matrix_inner_bottom',
        shift: (-7, -19),
      ),
      columns: const [
        ErgoColumn('near'),
        ErgoColumn(
          'home',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-11.75, -9)),
        ),
        ErgoColumn(
          'far',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-9.5, -9)),
        ),
      ],
      rows: const [ErgoRow('thumb')],
    ),
  ],
  rotate: -20,
  mirror: const ErgoMirror(
    ref: 'matrix_pinky_home',
    distance: 223.7529778,
  ),
);''';

/// [ergoSmallSplitSource] as Dart, shown on the page.
const ergoSmallSplitDart = '''ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: ErgoAnchor(rotate: ErgoAngle.degrees(3)),
      columns: [
        ErgoColumn('ring'),
        ErgoColumn('middle', key: const ErgoKey(stagger: 5)),
        ErgoColumn('index', key: const ErgoKey(stagger: -3)),
      ],
      rows: const [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumb',
      anchor: const ErgoAnchor(ref: 'matrix_index_bottom', shift: (0, -22)),
      columns: [ErgoColumn('thumb', key: const ErgoKey(splay: -15))],
      rows: const [ErgoRow('key')],
    ),
  ],
  mirror: const ErgoMirror(
    ref: 'matrix_ring_home',
    distance: ErgoUnits.u * 7.5,
  ),
);''';

/// [ergoSplit36Source] as a typed config.
final ErgoConfig ergoSplit36Config = ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: const ErgoAnchor(rotate: ErgoAngle.degrees(5)),
      columns: const [
        ErgoColumn('pinky'),
        ErgoColumn(
          'ring',
          key: ErgoKey(splay: -5, origin: (-12, -19), stagger: 12),
        ),
        ErgoColumn('middle', key: ErgoKey(stagger: 5)),
        ErgoColumn('index', key: ErgoKey(stagger: -6)),
        ErgoColumn('inner', key: ErgoKey(stagger: -2)),
      ],
      rows: const [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumbfan',
      anchor: const ErgoAnchor(ref: 'matrix_inner_bottom', shift: (-7, -19)),
      columns: const [
        ErgoColumn('near'),
        ErgoColumn(
          'home',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-11.75, -9)),
        ),
        ErgoColumn(
          'far',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-9.5, -9)),
        ),
      ],
      rows: const [ErgoRow('thumb')],
    ),
  ],
  rotate: -20,
  mirror: const ErgoMirror(ref: 'matrix_pinky_home', distance: 223.7529778),
);

/// An Ergogen preset: the source the page imports, the Dart text it shows
/// for it, and the config that Dart builds.
typedef ErgoPreset = ({
  String name,
  String source,
  String dart,
  ErgoConfig Function() build,
});

/// The Ergogen presets the page offers.
final List<ErgoPreset> ergoPresets = [
  (
    name: 'Split 36',
    source: ergoSplit36Source,
    dart: ergoSplit36Dart,
    build: () => ergoSplit36Config,
  ),
  (
    name: 'Small split',
    source: ergoSmallSplitSource,
    dart: ergoSmallSplitDart,
    build: () => ergoSmallSplitConfig,
  ),
];

/// [ergoSmallSplitConfig] as Ergogen YAML.
final String ergoSmallSplitSource = ergoSmallSplitConfig.toYaml();

/// The letters a QWERTY split puts on the left half's matrix, by row
/// and then column from the pinky inwards.
const _leftLetters = {
  'top': ['Q', 'W', 'E', 'R', 'T'],
  'home': ['A', 'S', 'D', 'F', 'G'],
  'bottom': ['Z', 'X', 'C', 'V', 'B'],
};

/// The same for the right half, from its pinky inwards.
const _rightLetters = {
  'top': ['P', 'O', 'I', 'U', 'Y'],
  'home': [';', 'L', 'K', 'J', 'H'],
  'bottom': ['/', '.', ',', 'M', 'N'],
};

/// The switch each character binding sits on, for the layout's physical
/// keys.
const _physicalByCharacter = {
  'q': PhysicalKeyboardKey.keyQ,
  'w': PhysicalKeyboardKey.keyW,
  'e': PhysicalKeyboardKey.keyE,
  'r': PhysicalKeyboardKey.keyR,
  't': PhysicalKeyboardKey.keyT,
  'y': PhysicalKeyboardKey.keyY,
  'u': PhysicalKeyboardKey.keyU,
  'i': PhysicalKeyboardKey.keyI,
  'o': PhysicalKeyboardKey.keyO,
  'p': PhysicalKeyboardKey.keyP,
  'a': PhysicalKeyboardKey.keyA,
  's': PhysicalKeyboardKey.keyS,
  'd': PhysicalKeyboardKey.keyD,
  'f': PhysicalKeyboardKey.keyF,
  'g': PhysicalKeyboardKey.keyG,
  'h': PhysicalKeyboardKey.keyH,
  'j': PhysicalKeyboardKey.keyJ,
  'k': PhysicalKeyboardKey.keyK,
  'l': PhysicalKeyboardKey.keyL,
  'z': PhysicalKeyboardKey.keyZ,
  'x': PhysicalKeyboardKey.keyX,
  'c': PhysicalKeyboardKey.keyC,
  'v': PhysicalKeyboardKey.keyV,
  'b': PhysicalKeyboardKey.keyB,
  'n': PhysicalKeyboardKey.keyN,
  'm': PhysicalKeyboardKey.keyM,
  ';': PhysicalKeyboardKey.semicolon,
  '/': PhysicalKeyboardKey.slash,
  '.': PhysicalKeyboardKey.period,
  ',': PhysicalKeyboardKey.comma,
};

/// Imports an Ergogen config's `points` section.
///
/// `ErgoConfig.parseYaml` reads the YAML into the typed model,
/// `resolve` places the points in millimetres and `toLayout` lays them
/// out in units with the switches the demo's bindings sit on. Ergogen
/// says nothing about what keys do, so the host binds them: here a
/// QWERTY split by row and column, with thumbs as Space, Enter and so
/// on. The config writes back as YAML for the page's export.
ImportedLayout importErgogen(String source) {
  final config = ErgoConfig.parseYaml(source);
  final result = config.resolve();
  final columns = <String, List<String>>{};
  for (final point in result.points.values) {
    final zoneColumns = columns.putIfAbsent(point.meta.zone, () => []);
    if (!zoneColumns.contains(point.meta.column)) {
      zoneColumns.add(point.meta.column);
    }
  }
  final bindings = <String, KeyBinding>{
    for (final point in result.points.values)
      point.meta.name: _bindingFor(point, columns[point.meta.zone]!),
  };
  // A mirrored half repeats its bindings, so the first point on a
  // switch keeps it.
  final physicalKeys = <String, PhysicalKeyboardKey>{};
  final taken = <PhysicalKeyboardKey>{};
  for (final point in result.points.values) {
    final physical = _physicalKeyOf(bindings[point.meta.name]!);
    if (physical == null || !taken.add(physical)) continue;
    physicalKeys[point.meta.name] = physical;
  }
  final keymap = Keymap(
    name: 'Ergogen import',
    layers: [KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings)],
    layouts: [result.toLayout(physicalKeys: physicalKeys)],
  );
  keymap.validate();
  String? exportedSource;
  try {
    exportedSource = config.toYaml();
  } on ErgoUnsupportedException {
    exportedSource = null;
  }
  return (
    keymap: keymap,
    keyCount: result.points.length,
    warnings: [
      ...result.warnings,
      if (physicalKeys.length < result.points.length)
        '${result.points.length - physicalKeys.length} mirrored points '
            'share a switch with their source half.',
    ],
    exportedSource: exportedSource,
    exportedSourceLabel: 'Ergogen YAML',
  );
}

/// The thumb keys, near to far. Enter takes the action role so it
/// looks like the other command keys of a physical board, not the
/// accented key of a phone keyboard.
const _thumbKeys = [
  KeyBinding.space(),
  KeyBinding.enter(role: KeyRole.action),
  KeyBinding.backspace(),
];

KeyBinding _bindingFor(ErgoPoint point, List<String> zoneColumns) {
  final column = zoneColumns.indexOf(point.meta.column);
  final letters = point.meta.isMirrored ? _rightLetters : _leftLetters;
  final row = letters[point.meta.row];
  if (row != null && column < row.length) {
    return KeyBinding.character(row[column].toLowerCase());
  }
  return _thumbKeys[column % _thumbKeys.length];
}

/// The switch [binding] types on, when the demo knows one.
PhysicalKeyboardKey? _physicalKeyOf(KeyBinding binding) {
  return switch (binding.action) {
    CharacterAction(:final character) => _physicalByCharacter[character],
    SpaceAction() => PhysicalKeyboardKey.space,
    EnterAction() => PhysicalKeyboardKey.enter,
    BackspaceAction() => PhysicalKeyboardKey.backspace,
    _ => null,
  };
}

/// The "Import Ergogen" page.
class ErgoImportExample extends StatelessWidget {
  /// Creates the Ergogen import page.
  const ErgoImportExample({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutImportPage(
      formatName: 'Ergogen',
      description:
          'Paste an Ergogen config (its points section; other sections '
          'are ignored) and import it. Points are placed in millimetres '
          'and shown at true proportions; tap a key to inspect it. The '
          '"Small split" preset is written with the typed model.',
      presets: [
        for (final preset in ergoPresets)
          (name: preset.name, source: preset.source, dart: preset.dart),
      ],
      importer: importErgogen,
    );
  }
}
