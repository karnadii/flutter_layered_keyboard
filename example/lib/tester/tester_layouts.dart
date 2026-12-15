import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';

/// A physical board the tester draws: its keymap, imported from a KLE
/// document, and what the import made of its keys.
class TesterLayout {
  TesterLayout._(this.name, this.keymap, this.mapping, this.keyCount);

  /// Resolves [document] and works out which switch each key is.
  factory TesterLayout.fromDocument(String name, KleDocument document) {
    final kle = document.resolve();
    final mapping = kle.inferPhysicalKeys();
    final layer = kle.toLayer('base', layoutId: 'kle');
    final keymap = Keymap(
      name: name,
      layers: [
        layer.copyWith(
          bindings: {
            for (final entry in layer.bindings.entries)
              entry.key: _stacked(entry.value),
          },
        ),
      ],
      layouts: [kle.toLayout(physicalKeys: mapping.keys)],
    );
    return TesterLayout._(name, keymap, mapping, kle.keys.length);
  }

  /// The layout's name, as in "ANSI".
  final String name;

  /// The board, bound from its legends, with its physical keys on it.
  final Keymap keymap;

  /// The physical key of each slot, and the keys the import could not
  /// place.
  final KlePhysicalKeyMapping mapping;

  /// How many keys the board has.
  final int keyCount;

  /// The slot each physical key lights, from the layout's own map.
  late final Map<PhysicalKeyboardKey, String> slotFor = {
    for (final entry in mapping.keys.entries) entry.value: entry.key,
  };

  /// The keys the import could not place on a switch.
  List<KleKey> get unmapped => mapping.unmapped;
}

/// The full-size US ANSI board, 104 keys, written in Dart with KLE's
/// row builders.
final KleDocument ansiTesterDocument = KleDocument.rows(_ansiRows);

/// The full-size ISO board, 105 keys: a stepped Enter, a short left
/// Shift with the extra key beside it, and the key left of Enter.
final KleDocument isoTesterDocument = KleDocument.rows(_isoRows);

/// The ANSI board as the tester draws it.
final ansiTesterLayout = TesterLayout.fromDocument('ANSI', ansiTesterDocument);

/// The ISO board as the tester draws it.
final isoTesterLayout = TesterLayout.fromDocument('ISO', isoTesterDocument);

/// [binding] with a two-word lock legend on two lines, as a keycap
/// prints it.
KeyBinding _stacked(KeyBinding binding) {
  final text = binding.primaryLegend?.text;
  if (text != 'Scroll Lock' && text != 'Num Lock') return binding;
  final lines = text!.replaceAll(' ', '\n');
  return binding.copyWith(label: lines, primaryLegend: KeyLegend(lines));
}

List<KleItem> _functionRow() => [
  Kle.key('Esc'),
  Kle.key('F1', x: 1),
  Kle.key('F2'),
  Kle.key('F3'),
  Kle.key('F4'),
  Kle.key('F5', x: 0.5),
  Kle.key('F6'),
  Kle.key('F7'),
  Kle.key('F8'),
  Kle.key('F9', x: 0.5),
  Kle.key('F10'),
  Kle.key('F11'),
  Kle.key('F12'),
  Kle.key('PrtSc', x: 0.25),
  Kle.key('Scroll Lock'),
  Kle.key('Pause'),
];

List<KleItem> _numberRow() => [
  Kle.key('~\n`', y: 0.5),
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
  Kle.key('Insert', x: 0.25),
  Kle.key('Home'),
  Kle.key('PgUp'),
  Kle.key('Num Lock', x: 0.25),
  Kle.key('/'),
  Kle.key('*'),
  Kle.key('-'),
];

List<KleItem> _tabRow() => [
  Kle.key('Tab', w: 1.5),
  for (final letter in const ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'])
    Kle.key(letter),
  Kle.key('{\n['),
  Kle.key('}\n]'),
  Kle.key('|\n\\', w: 1.5),
  Kle.key('Delete', x: 0.25),
  Kle.key('End'),
  Kle.key('PgDn'),
  Kle.key('7\nHome', x: 0.25),
  Kle.key('8\n↑'),
  Kle.key('9\nPgUp'),
  Kle.key('+', h: 2),
];

List<KleItem> _homeRow() => [
  Kle.key('Caps Lock', w: 1.75),
  for (final letter in const ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'])
    Kle.key(letter),
  Kle.key(':\n;'),
  Kle.key('"\n\''),
  Kle.key('Enter', w: 2.25),
  Kle.key('4\n←', x: 3.5),
  Kle.key('5'),
  Kle.key('6\n→'),
];

List<KleItem> _bottomRow() => [
  Kle.key('Shift', w: 2.25),
  for (final letter in const ['Z', 'X', 'C', 'V', 'B', 'N', 'M'])
    Kle.key(letter),
  Kle.key('<\n,'),
  Kle.key('>\n.'),
  Kle.key('?\n/'),
  Kle.key('Shift', w: 2.75),
  Kle.key('↑', x: 1.25),
  Kle.key('1\nEnd', x: 1.25),
  Kle.key('2\n↓'),
  Kle.key('3\nPgDn'),
  Kle.key('Enter', h: 2),
];

List<KleItem> _modifierRow() => [
  Kle.key('Ctrl', w: 1.25),
  Kle.key('Win', w: 1.25),
  Kle.key('Alt', w: 1.25),
  Kle.key('', w: 6.25),
  Kle.key('Alt', w: 1.25),
  Kle.key('Win', w: 1.25),
  Kle.key('Menu', w: 1.25),
  Kle.key('Ctrl', w: 1.25),
  Kle.key('←', x: 0.25),
  Kle.key('↓'),
  Kle.key('→'),
  Kle.key('0\nIns', x: 0.25, w: 2),
  Kle.key('.\nDel'),
];

final _ansiRows = <List<KleItem>>[
  _functionRow(),
  _numberRow(),
  _tabRow(),
  _homeRow(),
  _bottomRow(),
  _modifierRow(),
];

final _isoRows = <List<KleItem>>[
  _functionRow(),
  _numberRow(),
  [
    Kle.key('Tab', w: 1.5),
    for (final letter in const [
      'Q',
      'W',
      'E',
      'R',
      'T',
      'Y',
      'U',
      'I',
      'O',
      'P',
    ])
      Kle.key(letter),
    Kle.key('{\n['),
    Kle.key('}\n]'),
    Kle.key('Enter', x: 0.25, w: 1.25, h: 2, w2: 1.5, h2: 1, x2: -0.25),
    Kle.key('Delete', x: 0.25),
    Kle.key('End'),
    Kle.key('PgDn'),
    Kle.key('7\nHome', x: 0.25),
    Kle.key('8\n↑'),
    Kle.key('9\nPgUp'),
    Kle.key('+', h: 2),
  ],
  [
    Kle.key('Caps Lock', w: 1.75),
    for (final letter in const ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'])
      Kle.key(letter),
    Kle.key(':\n;'),
    Kle.key('"\n\''),
    Kle.key('~\n#'),
    Kle.key('4\n←', x: 4.75),
    Kle.key('5'),
    Kle.key('6\n→'),
  ],
  [
    Kle.key('Shift', w: 1.25),
    Kle.key('|\n\\'),
    for (final letter in const ['Z', 'X', 'C', 'V', 'B', 'N', 'M'])
      Kle.key(letter),
    Kle.key('<\n,'),
    Kle.key('>\n.'),
    Kle.key('?\n/'),
    Kle.key('Shift', w: 2.75),
    Kle.key('↑', x: 1.25),
    Kle.key('1\nEnd', x: 1.25),
    Kle.key('2\n↓'),
    Kle.key('3\nPgDn'),
    Kle.key('Enter', h: 2),
  ],
  _modifierRow(),
];
