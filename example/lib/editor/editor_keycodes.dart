import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// One entry of the editor's keycode palette.
///
/// The keymap editor works in its own small vocabulary, not in any
/// firmware's: each keycode has a neutral [id], what the keyboard shows
/// and does ([label], [action]), and how two firmwares spell it ([qmk],
/// [zmk]). Supporting another firmware, or reading a keymap back in, is
/// a matter of adding its spelling here and writing its exporter, as
/// [exportQmk] and [exportZmk] do.
class EditorKeycode {
  /// Creates a keycode.
  const EditorKeycode(
    this.id,
    this.label,
    this.action, {
    required this.qmk,
    required this.zmk,
    this.role,
  });

  /// The editor's own name for it, as in `A` or `MO(1)`.
  final String id;

  /// What its key shows.
  final String label;

  /// What its key does in the preview.
  final KeyboardAction action;

  /// The QMK keycode, as in `KC_A`.
  final String qmk;

  /// The ZMK binding, as in `&kp A`.
  final String zmk;

  /// How its key is drawn, or null for the action's default.
  final KeyRole? role;

  /// The binding its key gets in the preview keymap.
  KeyBinding get binding =>
      KeyBinding(action: action, label: label, role: role);
}

/// The palette's categories, in order.
enum KeycodeCategory {
  /// Letters, digits, punctuation, editing keys and modifiers.
  basic('Basic'),

  /// Media and brightness keys.
  media('Media'),

  /// Layer keys.
  layers('Layers'),

  /// Transparent and none.
  special('Special');

  const KeycodeCategory(this.label);

  /// The category's tab label.
  final String label;
}

EditorKeycode _kp(String id, String label, String zmk, {String? qmk}) =>
    EditorKeycode(
      id,
      label,
      KeyboardAction.character(label.toLowerCase()),
      qmk: qmk ?? 'KC_$id',
      zmk: '&kp $zmk',
    );

EditorKeycode _command(
  String id,
  String label,
  KeyboardAction action,
  String zmk, {
  String? qmk,
  KeyRole? role = KeyRole.action,
}) => EditorKeycode(
  id,
  label,
  action,
  qmk: qmk ?? 'KC_$id',
  zmk: '&kp $zmk',
  role: role,
);

EditorKeycode _modifier(
  String id,
  String label,
  ModifierType type,
  String zmk,
) => EditorKeycode(
  id,
  label,
  KeyboardAction.modifier(type),
  qmk: 'KC_$id',
  zmk: '&kp $zmk',
  role: KeyRole.modifier,
);

EditorKeycode _media(String id, String label, String zmk) => EditorKeycode(
  id,
  label,
  KeyboardAction.custom(id),
  qmk: 'KC_$id',
  zmk: '&kp $zmk',
  role: KeyRole.action,
);

/// The number of layers the editor edits.
const editorLayerCount = 4;

/// Every keycode in the palette, by category.
final Map<KeycodeCategory, List<EditorKeycode>> editorKeycodes = {
  KeycodeCategory.basic: [
    for (final letter in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split(''))
      _kp(letter, letter, letter),
    for (final digit in '1234567890'.split('')) _kp(digit, digit, 'N$digit'),
    _kp('GRV', '`', 'GRAVE'),
    _kp('MINS', '-', 'MINUS'),
    _kp('EQL', '=', 'EQUAL'),
    _kp('LBRC', '[', 'LBKT'),
    _kp('RBRC', ']', 'RBKT'),
    _kp('BSLS', r'\', 'BSLH'),
    _kp('SCLN', ';', 'SEMI'),
    _kp('QUOT', "'", 'SQT'),
    _kp('COMM', ',', 'COMMA'),
    _kp('DOT', '.', 'DOT'),
    _kp('SLSH', '/', 'FSLH'),
    _command('ESC', 'Esc', const KeyboardAction.custom('ESC'), 'ESC'),
    _command('TAB', 'Tab', const KeyboardAction.tab(), 'TAB'),
    _command('ENT', 'Enter', const KeyboardAction.enter(), 'ENTER'),
    _command('BSPC', 'Backspace', const KeyboardAction.backspace(), 'BSPC'),
    _command(
      'SPC',
      'Space',
      const KeyboardAction.space(),
      'SPACE',
      role: KeyRole.space,
    ),
    _command('DEL', 'Del', const KeyboardAction.custom('DEL'), 'DEL'),
    _command('INS', 'Ins', const KeyboardAction.custom('INS'), 'INS'),
    _command('HOME', 'Home', const KeyboardAction.home(), 'HOME'),
    _command('END', 'End', const KeyboardAction.end(), 'END'),
    _command('PGUP', 'PgUp', const KeyboardAction.pageUp(), 'PG_UP'),
    _command('PGDN', 'PgDn', const KeyboardAction.pageDown(), 'PG_DN'),
    _command('LEFT', '←', const KeyboardAction.arrowLeft(), 'LEFT'),
    _command('DOWN', '↓', const KeyboardAction.arrowDown(), 'DOWN'),
    _command('UP', '↑', const KeyboardAction.arrowUp(), 'UP'),
    _command('RGHT', '→', const KeyboardAction.arrowRight(), 'RIGHT'),
    _command(
      'CAPS',
      'Caps Lock',
      const KeyboardAction.capsLock(),
      'CAPS',
      role: KeyRole.modifier,
    ),
    _modifier('LSFT', 'Left Shift', ModifierType.shift, 'LSHFT'),
    _modifier('LCTL', 'Left Ctrl', ModifierType.ctrl, 'LCTRL'),
    _modifier('LALT', 'Left Alt', ModifierType.alt, 'LALT'),
    _modifier('LGUI', 'Left Win', ModifierType.meta, 'LGUI'),
    _modifier('RSFT', 'Right Shift', ModifierType.shift, 'RSHFT'),
    _modifier('RCTL', 'Right Ctrl', ModifierType.ctrl, 'RCTRL'),
    _modifier('RALT', 'Right Alt', ModifierType.alt, 'RALT'),
    _modifier('RGUI', 'Right Win', ModifierType.meta, 'RGUI'),
    for (var n = 1; n <= 12; n++)
      _command('F$n', 'F$n', KeyboardAction.custom('F$n'), 'F$n'),
  ],
  KeycodeCategory.media: [
    _media('MUTE', 'Mute', 'C_MUTE'),
    _media('VOLD', 'Vol -', 'C_VOL_DN'),
    _media('VOLU', 'Vol +', 'C_VOL_UP'),
    _media('MPRV', 'Prev', 'C_PREV'),
    _media('MPLY', 'Play', 'C_PP'),
    _media('MNXT', 'Next', 'C_NEXT'),
    _media('BRID', 'Bright -', 'C_BRI_DN'),
    _media('BRIU', 'Bright +', 'C_BRI_UP'),
  ],
  KeycodeCategory.layers: [
    for (var n = 0; n < editorLayerCount; n++) ...[
      EditorKeycode(
        'MO($n)',
        'MO($n)',
        KeyboardAction.layerMomentary('$n'),
        qmk: 'MO($n)',
        zmk: '&mo $n',
        role: KeyRole.layer,
      ),
      EditorKeycode(
        'TG($n)',
        'TG($n)',
        KeyboardAction.layerToggle('$n'),
        qmk: 'TG($n)',
        zmk: '&tog $n',
        role: KeyRole.layer,
      ),
      EditorKeycode(
        'TO($n)',
        'TO($n)',
        KeyboardAction.layerTo('$n'),
        qmk: 'TO($n)',
        zmk: '&to $n',
        role: KeyRole.layer,
      ),
      EditorKeycode(
        'OSL($n)',
        'OSL($n)',
        KeyboardAction.layerSticky('$n'),
        qmk: 'OSL($n)',
        zmk: '&sl $n',
        role: KeyRole.layer,
      ),
    ],
  ],
  KeycodeCategory.special: [transparentKeycode, noKeycode],
};

/// Falls through to the layer below.
const transparentKeycode = EditorKeycode(
  'TRNS',
  '▽',
  KeyboardAction.transparent(),
  qmk: '_______',
  zmk: '&trans',
);

/// Does nothing.
const noKeycode = EditorKeycode(
  'NO',
  '',
  KeyboardAction.noop(),
  qmk: 'XXXXXXX',
  zmk: '&none',
);

/// Every keycode by its [EditorKeycode.id].
final Map<String, EditorKeycode> keycodesById = {
  for (final codes in editorKeycodes.values)
    for (final code in codes) code.id: code,
};

/// A keymap's layers, each a list of rows of keycodes in the board's
/// reading order.
typedef EditorLayers = List<List<List<EditorKeycode>>>;

/// The keymap as QMK's `keymaps` array.
String exportQmk(EditorLayers layers) {
  final out = StringBuffer(
    'const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {\n',
  );
  for (var n = 0; n < layers.length; n++) {
    out.writeln('    [$n] = LAYOUT(');
    final rows = layers[n];
    for (var r = 0; r < rows.length; r++) {
      final codes = rows[r].map((code) => code.qmk).join(', ');
      out.writeln('        $codes${r == rows.length - 1 ? '' : ','}');
    }
    out.writeln('    ),');
  }
  out.write('};');
  return out.toString();
}

/// The keymap as a ZMK `keymap` node.
String exportZmk(EditorLayers layers) {
  final out = StringBuffer(
    '/ {\n    keymap {\n        compatible = "zmk,keymap";\n',
  );
  for (var n = 0; n < layers.length; n++) {
    out
      ..writeln('        layer_$n {')
      ..writeln('            bindings = <');
    for (final row in layers[n]) {
      out.writeln('                ${row.map((code) => code.zmk).join(' ')}');
    }
    out
      ..writeln('            >;')
      ..writeln('        };');
  }
  out.write('    };\n};');
  return out.toString();
}

/// The keymap in the editor's own format: keycode ids by layer and row.
String exportJson(EditorLayers layers) {
  final out = StringBuffer('{\n  "layers": [\n');
  for (var n = 0; n < layers.length; n++) {
    out.writeln('    [');
    final rows = layers[n];
    for (var r = 0; r < rows.length; r++) {
      final ids = rows[r].map((code) => '"${code.id}"').join(', ');
      out.writeln('      [$ids]${r == rows.length - 1 ? '' : ','}');
    }
    out.writeln('    ]${n == layers.length - 1 ? '' : ','}');
  }
  out.write('  ]\n}');
  return out.toString();
}
