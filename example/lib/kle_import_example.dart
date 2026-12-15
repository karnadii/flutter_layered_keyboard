import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

import 'import/layout_import_page.dart';

/// A KLE preset: the source the page imports, the Dart text it shows for
/// it, and the document that Dart builds.
///
/// [build] and [dart] are kept together so a test can compare the document
/// the shown code describes with the one parsed from [source].
typedef KlePreset = ({
  String name,
  String source,
  String dart,
  KleDocument Function() build,
});

/// A compact board with a stepped ISO-style Enter, in KLE's raw-data
/// form exactly as the site's "Raw data" tab gives it: no outer
/// brackets and unquoted property names.
const kleSteppedEnterSource = '''
{name:"Stepped Enter"},
[{w:1.5},"Esc","1","2","3",{w:2},"Backspace"],
[{w:1.5},"Tab","Q","W","E","R",{x:0.25,w:1.25,w2:1.5,h:2,h2:1,x2:-0.25},"Enter"],
[{w:1.75},"Caps Lock","A","S","D","F"],
[{w:2.25},"Shift","Z","X","C",{w:2.75},""]''';

/// A standard ANSI 60% board in KLE's raw-data form, with shifted
/// legends above the base ones.
const kleAnsi60Source = r'''
{name:"ANSI 60%"},
["~\n`","!\n1","@\n2","#\n3","$\n4","%\n5","^\n6","&\n7","*\n8","(\n9",")\n0","_\n-","+\n=",{w:2},"Backspace"],
[{w:1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","{\n[","}\n]",{w:1.5},"|\n\\"],
[{w:1.75},"Caps Lock","A","S","D","F","G","H","J","K","L",":\n;","\"\n'",{w:2.25},"Enter"],
[{w:2.25},"Shift","Z","X","C","V","B","N","M","<\n,",">\n.","?\n/",{w:2.75},"Shift"],
[{w:1.25},"Ctrl",{w:1.25},"Win",{w:1.25},"Alt",{w:6.25},"",{w:1.25},"Alt",{w:1.25},"Win",{w:1.25},"Menu",{w:1.25},"Ctrl"]''';

/// [kleSteppedEnterSource] as Dart, shown on the page.
const kleSteppedEnterDart = '''KleDocument.rows(
  [
    [
      Kle.key('Esc', w: 1.5),
      Kle.key('1'),
      Kle.key('2'),
      Kle.key('3'),
      Kle.key('Backspace', w: 2),
    ],
    [
      Kle.key('Tab', w: 1.5),
      Kle.key('Q'),
      Kle.key('W'),
      Kle.key('E'),
      Kle.key('R'),
      Kle.key(
        'Enter',
        x: 0.25,
        w: 1.25,
        w2: 1.5,
        h: 2,
        h2: 1,
        x2: -0.25,
      ),
    ],
    [
      Kle.key('Caps Lock', w: 1.75),
      Kle.key('A'),
      Kle.key('S'),
      Kle.key('D'),
      Kle.key('F'),
    ],
    [
      Kle.key('Shift', w: 2.25),
      Kle.key('Z'),
      Kle.key('X'),
      Kle.key('C'),
      Kle.key('', w: 2.75),
    ],
  ],
  metadata: const KleMetadata(name: 'Stepped Enter'),
);''';

/// [kleAnsi60Source] as Dart, shown on the page.
const kleAnsi60Dart = r'''KleDocument.rows(
  [
    [
      Kle.key('~\n`'),
      Kle.key('!\n1'),
      Kle.key('@\n2'),
      Kle.key('#\n3'),
      Kle.key('\$\n4'),
      Kle.key('%\n5'),
      Kle.key('^\n6'),
      Kle.key('&\n7'),
      Kle.key('*\n8'),
      Kle.key('(\n9'),
      Kle.key(')\n0'),
      Kle.key('_\n-'),
      Kle.key('+\n='),
      Kle.key('Backspace', w: 2),
    ],
    [
      Kle.key('Tab', w: 1.5),
      Kle.key('Q'),
      Kle.key('W'),
      Kle.key('E'),
      Kle.key('R'),
      Kle.key('T'),
      Kle.key('Y'),
      Kle.key('U'),
      Kle.key('I'),
      Kle.key('O'),
      Kle.key('P'),
      Kle.key('{\n['),
      Kle.key('}\n]'),
      Kle.key('|\n\\', w: 1.5),
    ],
    [
      Kle.key('Caps Lock', w: 1.75),
      Kle.key('A'),
      Kle.key('S'),
      Kle.key('D'),
      Kle.key('F'),
      Kle.key('G'),
      Kle.key('H'),
      Kle.key('J'),
      Kle.key('K'),
      Kle.key('L'),
      Kle.key(':\n;'),
      Kle.key('"\n\''),
      Kle.key('Enter', w: 2.25),
    ],
    [
      Kle.key('Shift', w: 2.25),
      Kle.key('Z'),
      Kle.key('X'),
      Kle.key('C'),
      Kle.key('V'),
      Kle.key('B'),
      Kle.key('N'),
      Kle.key('M'),
      Kle.key('<\n,'),
      Kle.key('>\n.'),
      Kle.key('?\n/'),
      Kle.key('Shift', w: 2.75),
    ],
    [
      Kle.key('Ctrl', w: 1.25),
      Kle.key('Win', w: 1.25),
      Kle.key('Alt', w: 1.25),
      Kle.key('', w: 6.25),
      Kle.key('Alt', w: 1.25),
      Kle.key('Win', w: 1.25),
      Kle.key('Menu', w: 1.25),
      Kle.key('Ctrl', w: 1.25),
    ],
  ],
  metadata: const KleMetadata(name: 'ANSI 60%'),
);''';

/// [kleSteppedEnterSource], built in Dart.
KleDocument buildKleSteppedEnter() => KleDocument.rows([
  [
    Kle.key('Esc', w: 1.5),
    Kle.key('1'),
    Kle.key('2'),
    Kle.key('3'),
    Kle.key('Backspace', w: 2),
  ],
  [
    Kle.key('Tab', w: 1.5),
    Kle.key('Q'),
    Kle.key('W'),
    Kle.key('E'),
    Kle.key('R'),
    Kle.key('Enter', x: 0.25, w: 1.25, w2: 1.5, h: 2, h2: 1, x2: -0.25),
  ],
  [
    Kle.key('Caps Lock', w: 1.75),
    Kle.key('A'),
    Kle.key('S'),
    Kle.key('D'),
    Kle.key('F'),
  ],
  [
    Kle.key('Shift', w: 2.25),
    Kle.key('Z'),
    Kle.key('X'),
    Kle.key('C'),
    Kle.key('', w: 2.75),
  ],
], metadata: const KleMetadata(name: 'Stepped Enter'));

/// [kleAnsi60Source], built in Dart.
KleDocument buildKleAnsi60() => KleDocument.rows([
  [
    Kle.key('~\n`'),
    Kle.key('!\n1'),
    Kle.key('@\n2'),
    Kle.key('#\n3'),
    Kle.key('\$\n4'),
    Kle.key('%\n5'),
    Kle.key('^\n6'),
    Kle.key('&\n7'),
    Kle.key('*\n8'),
    Kle.key('(\n9'),
    Kle.key(')\n0'),
    Kle.key('_\n-'),
    Kle.key('+\n='),
    Kle.key('Backspace', w: 2),
  ],
  [
    Kle.key('Tab', w: 1.5),
    Kle.key('Q'),
    Kle.key('W'),
    Kle.key('E'),
    Kle.key('R'),
    Kle.key('T'),
    Kle.key('Y'),
    Kle.key('U'),
    Kle.key('I'),
    Kle.key('O'),
    Kle.key('P'),
    Kle.key('{\n['),
    Kle.key('}\n]'),
    Kle.key('|\n\\', w: 1.5),
  ],
  [
    Kle.key('Caps Lock', w: 1.75),
    Kle.key('A'),
    Kle.key('S'),
    Kle.key('D'),
    Kle.key('F'),
    Kle.key('G'),
    Kle.key('H'),
    Kle.key('J'),
    Kle.key('K'),
    Kle.key('L'),
    Kle.key(':\n;'),
    Kle.key('"\n\''),
    Kle.key('Enter', w: 2.25),
  ],
  [
    Kle.key('Shift', w: 2.25),
    Kle.key('Z'),
    Kle.key('X'),
    Kle.key('C'),
    Kle.key('V'),
    Kle.key('B'),
    Kle.key('N'),
    Kle.key('M'),
    Kle.key('<\n,'),
    Kle.key('>\n.'),
    Kle.key('?\n/'),
    Kle.key('Shift', w: 2.75),
  ],
  [
    Kle.key('Ctrl', w: 1.25),
    Kle.key('Win', w: 1.25),
    Kle.key('Alt', w: 1.25),
    Kle.key('', w: 6.25),
    Kle.key('Alt', w: 1.25),
    Kle.key('Win', w: 1.25),
    Kle.key('Menu', w: 1.25),
    Kle.key('Ctrl', w: 1.25),
  ],
], metadata: const KleMetadata(name: 'ANSI 60%'));

/// The KLE presets the page offers.
final List<KlePreset> klePresets = [
  (
    name: 'Stepped Enter',
    source: kleSteppedEnterSource,
    dart: kleSteppedEnterDart,
    build: buildKleSteppedEnter,
  ),
  (
    name: 'ANSI 60%',
    source: kleAnsi60Source,
    dart: kleAnsi60Dart,
    build: buildKleAnsi60,
  ),
];

/// Imports a keyboard-layout-editor.com layout.
///
/// `KleDocument.parse` keeps the authored document, `resolve` places
/// its keys (stepped keys become polygons), `inferPhysicalKeys` says
/// which switch each key is, `toLayout` attaches that and `toLayer`
/// binds them from their legends. The document writes back as KLE
/// source, which the page shows below the board.
ImportedLayout importKle(String source) {
  final document = KleDocument.parse(source);
  final kle = document.resolve();
  final mapping = kle.inferPhysicalKeys();
  final keymap = Keymap(
    name: document.metadata.name ?? 'KLE import',
    layers: [kle.toLayer('base', layoutId: 'kle')],
    layouts: [kle.toLayout(physicalKeys: mapping.keys)],
  );
  keymap.validate();
  return (
    keymap: keymap,
    keyCount: kle.keys.length,
    warnings: [
      if (mapping.unmapped.isNotEmpty)
        '${mapping.unmapped.length} of ${kle.keys.length} keys have no '
            'physical key: ${_keyNames(mapping.unmapped)}.',
    ],
    exportedSource: document.toSource(),
    exportedSourceLabel: 'KLE source',
  );
}

/// The first few key names of [keys], for a one-line warning.
String _keyNames(List<KleKey> keys) {
  const mostShown = 8;
  final names = [for (final key in keys) key.primaryLabel ?? 'a blank key'];
  if (names.length <= mostShown) return names.join(', ');
  return '${names.take(mostShown).join(', ')} and '
      '${names.length - mostShown} more';
}

/// The "Import KLE" page.
class KleImportExample extends StatelessWidget {
  /// Creates the KLE import page.
  const KleImportExample({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutImportPage(
      formatName: 'KLE',
      description:
          'Paste a layout from keyboard-layout-editor.com — its Raw data '
          'tab, or the full JSON download — and import it. Keys keep the '
          'proportions KLE drew them at, and the page says which switch '
          'each one is; tap a key to inspect it. The built-in presets also '
          'show the same board as Dart builder code.',
      presets: [
        for (final preset in klePresets)
          (name: preset.name, source: preset.source, dart: preset.dart),
      ],
      importer: importKle,
    );
  }
}
