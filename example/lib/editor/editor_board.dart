import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';

import 'editor_keycodes.dart';

/// The 75% board the editor edits, imported from KLE for its geometry.
///
/// [slotRows] are its slot ids in reading order, row by row; the
/// default keymap below is written in the same order.
class EditorBoard {
  EditorBoard._(this.layout, this.slotRows);

  factory EditorBoard._fromKle(String source) {
    final kle = KleLayout.parse(source);
    final mapping = kle.inferPhysicalKeys();
    final rows = <List<String>>[];
    var y = double.negativeInfinity;
    for (final key in kle.keys) {
      if (key.y > y + 0.5) {
        rows.add([]);
        y = key.y;
      }
      rows.last.add(key.id);
    }
    return EditorBoard._(
      kle.toLayout(id: 'board', physicalKeys: mapping.keys),
      rows,
    );
  }

  /// The board's layout, with id `board`.
  final KeyboardLayout layout;

  /// The slot ids, row by row in reading order.
  final List<List<String>> slotRows;

  /// Every slot id in reading order.
  late final List<String> slots = [for (final row in slotRows) ...row];
}

/// The editor's board: Esc and an F-row, the 65% block and a nav
/// column, as on many 75% boards.
final editorBoard = EditorBoard._fromKle(
  r'''
["Esc",{x:0.25},"F1","F2","F3","F4",{x:0.25},"F5","F6","F7","F8",{x:0.25},"F9","F10","F11","F12",{x:1.5},"Del"],
[{y:0.25},"~","1","2","3","4","5","6","7","8","9","0","-","=",{w:2},"Backspace",{x:0.25},"PgUp"],
[{w:1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","[","]",{w:1.5},"\\",{x:0.25},"PgDn"],
[{w:1.75},"Caps","A","S","D","F","G","H","J","K","L",";","'",{w:2.25},"Enter",{x:0.25},"Home"],
[{w:2.25},"Shift","Z","X","C","V","B","N","M",",",".","/",{w:1.75},"Shift",{x:0.25},"↑"],
[{w:1.25},"Ctrl",{w:1.25},"Win",{w:1.25},"Alt",{w:6.25},"",{w:1},"Alt",{w:1},"Fn",{w:1},"Ctrl",{x:0.25},"←","↓","→"]''',
);

const _base = [
  'ESC F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 F11 F12 DEL',
  'GRV 1 2 3 4 5 6 7 8 9 0 MINS EQL BSPC PGUP',
  'TAB Q W E R T Y U I O P LBRC RBRC BSLS PGDN',
  'CAPS A S D F G H J K L SCLN QUOT ENT HOME',
  'LSFT Z X C V B N M COMM DOT SLSH RSFT UP',
  'LCTL LGUI LALT SPC RALT MO(1) RCTL LEFT DOWN RGHT',
];

const _media = [
  'TRNS BRID BRIU TRNS TRNS TRNS TRNS MPRV MPLY MNXT MUTE VOLD VOLU INS',
];

/// The keymap the editor opens with: a base layer, media on the F-row
/// of layer 1 under the Fn key, and two empty layers.
EditorLayers defaultEditorLayers() => [
  _parse(_base),
  _parse(_media),
  _parse(const []),
  _parse(const []),
];

List<List<EditorKeycode>> _parse(List<String> rows) => [
  for (var r = 0; r < editorBoard.slotRows.length; r++)
    [
      for (var c = 0; c < editorBoard.slotRows[r].length; c++)
        r < rows.length
            ? keycodesById[rows[r].split(' ')[c]]!
            : transparentKeycode,
    ],
];

/// The preview keymap of [layers]: one keymap layer per editor layer,
/// named by its number, all on [editorBoard].
Keymap editorKeymap(EditorLayers layers) => Keymap(
  name: 'editor',
  defaultLayerName: '0',
  layouts: [editorBoard.layout],
  layers: [
    for (var n = 0; n < layers.length; n++)
      KeyboardLayer(
        name: '$n',
        layoutId: 'board',
        bindings: {
          for (var r = 0; r < layers[n].length; r++)
            for (var c = 0; c < layers[n][r].length; c++)
              editorBoard.slotRows[r][c]: layers[n][r][c].binding,
        },
      ),
  ],
);
