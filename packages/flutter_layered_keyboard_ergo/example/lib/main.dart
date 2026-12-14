import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:material_ui/material_ui.dart';

/// Imports an Ergogen config and shows it.
///
/// `ErgoConfig.parseYaml` reads the config's `points` section,
/// `resolve` places the points in millimetres, and `toLayout` lays
/// them out in units. Ergogen says nothing about what keys do, so the
/// host binds them: here a QWERTY split by row and column.
void main() => runApp(const ExampleApp());

/// Resolves [source] into a keymap, with how many keys it placed.
({Keymap keymap, int keyCount}) importErgogen(String source) {
  final result = ErgoConfig.parseYaml(source).resolve();
  final bindings = <String, KeyBinding>{
    for (final point in result.points.values)
      point.meta.name: _bindingFor(point),
  };
  final keymap = Keymap(
    name: 'Ergogen import',
    layers: [KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings)],
    layouts: [result.toLayout()],
  );
  keymap.validate();
  return (keymap: keymap, keyCount: result.points.length);
}

/// QWERTY letters by row, then column from the pinky inwards.
const _letters = {'top': 'qwert', 'home': 'asdfg', 'bottom': 'zxcvb'};
const _mirroredLetters = {'top': 'poiuy', 'home': ';lkjh', 'bottom': '/.,mn'};
const _matrixColumns = ['pinky', 'ring', 'middle', 'index', 'inner'];
const _thumbs = {
  'near': KeyBinding.space(),
  'home': KeyBinding.enter(role: KeyRole.action),
  'far': KeyBinding.backspace(),
};

KeyBinding _bindingFor(ErgoPoint point) {
  final meta = point.meta;
  if (meta.zone == 'thumbfan') return _thumbs[meta.column]!;
  final row = (meta.isMirrored ? _mirroredLetters : _letters)[meta.row]!;
  return KeyBinding.character(row[_matrixColumns.indexOf(meta.column)]);
}

/// The example app: one board imported from Ergogen.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final _imported = importErgogen(_ergogenSource);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Import Ergogen',
      home: Scaffold(
        appBar: AppBar(title: const Text('Import Ergogen')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Imported ${_imported.keyCount} keys from Ergogen.'),
            const SizedBox(height: 16),
            KeymapView(keymap: _imported.keymap),
          ],
        ),
      ),
    );
  }
}

/// A 36-key split: a staggered five-column matrix and a three-key
/// thumb fan, rotated and mirrored to the other half.
const String _ergogenSource = '''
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
