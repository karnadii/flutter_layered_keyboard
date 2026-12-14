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

/// A small split: three columns of three rows and one thumb key,
/// mirrored.
const ergoSmallSplitSource = '''
points:
  zones:
    matrix:
      columns:
        ring:
        middle:
          key.stagger: 5
        index:
          key.stagger: -3
      rows:
        bottom:
        home:
        top:
    thumb:
      anchor:
        ref: matrix_index_bottom
        shift: [0, -22]
      columns:
        thumb:
          key.splay: -15
      rows:
        key:
  mirror:
    ref: matrix_ring_home
    distance: 150
''';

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

/// Imports an Ergogen config's `points` section.
///
/// `ErgoConfig.parseYaml` reads the YAML, `resolve` places the points in
/// millimetres and `toLayout` lays them out in units. Ergogen says
/// nothing about what keys do, so the host binds them: here a QWERTY
/// split by row and column, with thumbs as Space, Enter and so on.
ImportedLayout importErgogen(String source) {
  final result = ErgoConfig.parseYaml(source).resolve();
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
  final keymap = Keymap(
    name: 'Ergogen import',
    layers: [KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings)],
    layouts: [result.toLayout()],
  );
  keymap.validate();
  return (
    keymap: keymap,
    keyCount: result.points.length,
    warnings: result.warnings,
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

/// The "Import Ergogen" page.
class ErgoImportExample extends StatelessWidget {
  /// Creates the Ergogen import page.
  const ErgoImportExample({super.key});

  @override
  Widget build(BuildContext context) {
    return const LayoutImportPage(
      formatName: 'Ergogen',
      description:
          'Paste an Ergogen config (its points section; other sections '
          'are ignored) and import it. Points are placed in millimetres '
          'and shown at true proportions; tap a key to inspect it.',
      presets: [
        (name: 'Split 36', source: ergoSplit36Source),
        (name: 'Small split', source: ergoSmallSplitSource),
      ],
      importer: importErgogen,
    );
  }
}
