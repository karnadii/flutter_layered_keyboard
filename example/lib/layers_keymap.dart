import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Layer names for [LayersKeymap].
abstract final class LayersLayerIds {
  /// The letter rows. Always on, at the bottom of the stack.
  static const String letters = 'letters';

  /// Digits, symbols and bracket pairs. Toggled by the `123` key.
  static const String numbers = 'numbers';

  /// Cursor keys and editing commands. Toggled by the `NAV` key.
  static const String navigate = 'navigate';

  /// Code keywords and snippets. A conditional layer: it appears on
  /// its own while [numbers] and [navigate] are both on.
  static const String code = 'code';
}

/// The keymap of the Layers example page, designed to be read.
///
/// The bottom row never moves: `123` toggles Numbers, `NAV` toggles
/// Navigate, and the space, `.` and Enter keys stay put on every
/// layer — transparent where a layer has nothing of its own there,
/// so the key below shows through. Each layer also keeps the letter
/// rows' positions, so an arrow key sits where its letter was:
/// the Navigate arrows stand on H J K L.
class LayersKeymap {
  const LayersKeymap._();

  /// The layer-switching keys, in the same place on every layer.
  static const KeyBinding _numbersToggle = KeyBinding(
    action: KeyboardAction.layerToggle(LayersLayerIds.numbers),
    label: '123',
    role: KeyRole.layer,
    semanticLabel: 'Numbers layer',
  );

  static const KeyBinding _navigateToggle = KeyBinding(
    action: KeyboardAction.layerToggle(LayersLayerIds.navigate),
    label: 'NAV',
    role: KeyRole.layer,
    semanticLabel: 'Navigate layer',
  );

  static const KeyBinding _backToLetters = KeyBinding(
    action: KeyboardAction.layerTo(LayersLayerIds.letters),
    label: 'ABC',
    role: KeyRole.layer,
    semanticLabel: 'Back to letters',
  );

  /// The bottom row of a layer that only switches layers: the two
  /// toggles, then space, `.` and Enter falling through from below.
  static List<RowItem> _toggleRow() => [
    const RowSpan(_numbersToggle, 1.5),
    const RowSpan(_navigateToggle, 1.5),
    const RowSpan(KeyBinding.transparent(), 4),
    const RowSpan(KeyBinding.transparent(), 1),
    const RowSpan(KeyBinding.transparent(), 2),
  ];

  static KeyBinding _char(String value, {String? shifted}) => KeyBinding(
    action: KeyboardAction.character(value),
    label: value,
    shiftedLabel: shifted,
    shiftedAction: shifted == null ? null : KeyboardAction.character(shifted),
    hintLabel: shifted,
  );

  static KeyBinding _letter(String value, String digit) => KeyBinding(
    action: KeyboardAction.character(value),
    label: value,
    hintLabel: digit,
    alternates: [
      KeyAlternate(action: KeyboardAction.character(digit), label: digit),
    ],
  );

  static KeyBinding _pair(String open, String close, String semantic) =>
      KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.character(open),
          KeyboardAction.character(close),
          KeyboardAction.arrowLeft(),
        ]),
        label: '$open$close',
        semanticLabel: semantic,
      );

  static KeyBinding _macro(String text, String label, {bool space = true}) =>
      KeyBinding(
        action: KeyboardAction.macro(space ? '$text ' : text),
        label: label,
        semanticLabel: text,
      );

  static KeyBinding _word(String word) => _macro(word, word);

  static KeyBinding _command(
    KeyboardAction action, {
    String label = '',
    required String semanticLabel,
  }) => KeyBinding(action: action, label: label, semanticLabel: semanticLabel);

  /// The Layers example keymap.
  static final KeyboardKeymap keymap = KeyboardKeymap(
    name: 'Layers example',
    defaultLayerName: LayersLayerIds.letters,
    layers: {
      LayersLayerIds.letters: _letters,
      LayersLayerIds.numbers: _numbers,
      LayersLayerIds.navigate: _navigate,
      LayersLayerIds.code: _code,
    },
    conditionalLayers: const [
      ConditionalLayer(
        ifLayers: {LayersLayerIds.numbers, LayersLayerIds.navigate},
        thenLayer: LayersLayerIds.code,
      ),
    ],
  );

  static final KeyboardLayer _letters = KeyboardLayer.rows(
    LayersLayerIds.letters,
    [
      [for (var i = 0; i < 10; i++) _letter('qwertyuiop'[i], '1234567890'[i])],
      [
        const RowGap(flex: 0.5),
        for (final letter in 'asdfghjkl'.split('')) _char(letter),
        const RowGap(flex: 0.5),
      ],
      [
        const RowSpan(KeyBinding.shift(), 1.5),
        for (final letter in 'zxcvbnm'.split('')) _char(letter),
        const RowSpan(KeyBinding.backspace(), 1.5),
      ],
      [
        const RowSpan(_numbersToggle, 1.5),
        const RowSpan(_navigateToggle, 1.5),
        const RowSpan(KeyBinding.space(), 4),
        RowSpan(_char('.', shifted: '>'), 1),
        const RowSpan(KeyBinding.enter(), 2),
      ],
    ],
  );

  static final KeyboardLayer _numbers = KeyboardLayer.rows(
    LayersLayerIds.numbers,
    [
      [
        for (final (digit, shifted) in const [
          ('1', '!'),
          ('2', '@'),
          ('3', '#'),
          ('4', r'$'),
          ('5', '%'),
          ('6', '^'),
          ('7', '&'),
          ('8', '*'),
          ('9', '('),
          ('0', ')'),
        ])
          _char(digit, shifted: shifted),
      ],
      [
        for (final (value, shifted) in const [
          ('-', '_'),
          ('=', '+'),
          ('[', '{'),
          (']', '}'),
          (r'\', '|'),
          (';', ':'),
          ("'", '"'),
          (',', '<'),
          ('.', '>'),
        ])
          _char(value, shifted: shifted),
        _char('/'),
      ],
      [
        const RowSpan(KeyBinding.transparent(), 1.5),
        _pair('(', ')', 'Parentheses pair'),
        _pair('{', '}', 'Braces pair'),
        _pair('[', ']', 'Brackets pair'),
        _pair('<', '>', 'Angle brackets pair'),
        _macro('=>', '=>'),
        _macro('->', '->'),
        const KeyBinding(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.tab(),
            hold: KeyboardAction.modifier(ModifierType.ctrl),
          ),
          label: 'Tab',
          hintLabel: 'Ctrl',
          role: KeyRole.action,
          semanticLabel: 'Tab, hold for Control',
        ),
        const RowSpan(KeyBinding.transparent(), 1.5),
      ],
      _toggleRow(),
    ],
  );

  static final KeyboardLayer
  _navigate = KeyboardLayer.rows(LayersLayerIds.navigate, [
    [
      _command(KeyboardAction.home(), label: 'Home', semanticLabel: 'Home'),
      _command(
        KeyboardAction.pageUp(),
        label: 'PgUp',
        semanticLabel: 'Page up',
      ),
      _command(
        KeyboardAction.pageDown(),
        label: 'PgDn',
        semanticLabel: 'Page down',
      ),
      _command(KeyboardAction.end(), label: 'End', semanticLabel: 'End'),
      _command(
        KeyboardAction.deleteWord(),
        label: '⌫W',
        semanticLabel: 'Delete previous word',
      ),
      _command(
        KeyboardAction.selectAll(),
        label: 'All',
        semanticLabel: 'Select all',
      ),
      _command(KeyboardAction.cut(), label: 'Cut', semanticLabel: 'Cut'),
      _command(KeyboardAction.copy(), label: 'Copy', semanticLabel: 'Copy'),
      _command(KeyboardAction.paste(), label: 'Paste', semanticLabel: 'Paste'),
      _command(
        KeyboardAction.clear(),
        label: 'Clear',
        semanticLabel: 'Clear text',
      ),
    ],
    [
      const RowGap(flex: 0.5),
      _command(
        KeyboardAction.modifier(ModifierType.ctrl),
        label: 'Ctrl',
        semanticLabel: 'Control',
      ),
      _command(
        KeyboardAction.modifier(ModifierType.alt),
        label: 'Alt',
        semanticLabel: 'Alt',
      ),
      _command(
        KeyboardAction.modifier(ModifierType.meta),
        label: 'Cmd',
        semanticLabel: 'Command',
      ),
      _command(KeyboardAction.undo(), label: 'Undo', semanticLabel: 'Undo'),
      _command(KeyboardAction.redo(), label: 'Redo', semanticLabel: 'Redo'),
      _command(KeyboardAction.arrowLeft(), label: '←', semanticLabel: 'Left'),
      _command(KeyboardAction.arrowDown(), label: '↓', semanticLabel: 'Down'),
      _command(KeyboardAction.arrowUp(), label: '↑', semanticLabel: 'Up'),
      _command(KeyboardAction.arrowRight(), label: '→', semanticLabel: 'Right'),
      const RowGap(flex: 0.5),
    ],
    [
      const RowSpan(KeyBinding.transparent(), 1.5),
      _char('`', shifted: '~'),
      _char('!'),
      _char('@'),
      _char('#'),
      _char(r'$'),
      _char('%'),
      _char(':'),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
    _toggleRow(),
  ]);

  static final KeyboardLayer _code = KeyboardLayer.rows(LayersLayerIds.code, [
    [
      for (final word in const [
        'await',
        'async',
        'return',
        'void',
        'class',
        'int',
        'double',
        'String',
        'bool',
        'switch',
      ])
        _word(word),
    ],
    [
      _macro('if () {\n  \n}', 'if{}'),
      _macro('for () {\n  \n}', 'for{}'),
      _macro('() =>', '()=>'),
      _macro('=>', '=>'),
      _macro('->', '->'),
      _macro('&&', '&&'),
      _macro('||', '||'),
      _macro('??', '??'),
      _macro('?.', '?.', space: false),
      _macro('...', '...', space: false),
    ],
    [
      const RowSpan(KeyBinding.transparent(), 1.5),
      _word('const'),
      _word('final'),
      _word('var'),
      _word('import'),
      _word('extends'),
      _macro('super', 'super', space: false),
      _macro('this', 'this', space: false),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
    [
      const RowSpan(_backToLetters, 1.5),
      const RowSpan(KeyBinding.transparent(), 1.5),
      const RowSpan(KeyBinding.transparent(), 4),
      const RowSpan(KeyBinding.transparent(), 1),
      const RowSpan(KeyBinding.transparent(), 2),
    ],
  ]);
}
