// Fixture copy of the example keypad keymap (moved out of the
// package with the other special-purpose keymaps), kept here so
// the multi-tap and golden tests exercise the same layout.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A 12-key phone keypad that types words by multi-tap.
///
/// Each letter key cycles through its letters on repeated presses and ends
/// with its digit, which a long press also types at once. The cycling
/// letter stands in the field as composing text, so these keys show no
/// press popup repeating their digit. The `0` key types a space first and
/// then `0`. The layers are `default`, `digits` and
/// `symbols`, reached with the `123`, `*` and `ABC` keys. Labels are the
/// digits, with the letters as captions. Holding a symbol on the symbols
/// layer offers the remaining punctuation, so every ASCII character is
/// reachable.
abstract final class KeypadTextKeymap {
  /// The keypad keymap.
  static final Keymap standard = Keymap(
    name: 'Keypad text',
    defaultLayerName: 'default',
    layers: [_defaultLayer, _digitsLayer, _symbolsLayer],
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows(
    'default',
    showKeyHints: false,
    [
      [_k1, k2, k3, const KeyBinding.backspace()],
      [k4, k5, k6, _arrowRight],
      [k7, k8, k9, _toDigits],
      [_toSymbols, _k0, _shift, const KeyBinding.enter()],
    ],
  );

  static final KeyboardLayer _digitsLayer = KeyboardLayer.rows(
    'digits',
    showKeyHints: false,
    [
      [_digit('1'), _digit('2'), _digit('3'), const KeyBinding.backspace()],
      [_digit('4'), _digit('5'), _digit('6'), _arrowRight],
      [_digit('7'), _digit('8'), _digit('9'), _toDefault],
      [_toSymbols, _digit('0'), _digit('.'), const KeyBinding.enter()],
    ],
  );

  static final KeyboardLayer _symbolsLayer = KeyboardLayer.rows('symbols', [
    [
      _symbol('.', ["'", '-']),
      _symbol(',', ['"', '_']),
      _symbol('?', ['/', '<']),
      _symbol('!', ['+', '>']),
    ],
    [
      _symbol('(', ['[', '{']),
      _symbol(')', [']', '}']),
      _symbol(':', ['*', r'\']),
      _symbol(';', ['&', '|']),
    ],
    [
      _symbol('@', ['~', '^']),
      _symbol('#', ['=', '`']),
      _symbol(r'$'),
      _symbol('%'),
    ],
    [
      _toDefault,
      _toDigits,
      const KeyBinding.backspace(),
      const KeyBinding.enter(),
    ],
  ]);

  static const KeyBinding _arrowRight = KeyBinding(
    action: KeyboardAction.arrowRight(),
    label: '→',
    semanticLabel: 'Right arrow, settles the letter',
  );

  static const KeyBinding _toDigits = KeyBinding(
    action: KeyboardAction.layerTo('digits'),
    label: '123',
    semanticLabel: 'Digits',
  );

  static const KeyBinding _toSymbols = KeyBinding(
    action: KeyboardAction.layerTo('symbols'),
    label: '*',
    semanticLabel: 'Symbols',
  );

  static const KeyBinding _toDefault = KeyBinding(
    action: KeyboardAction.layerTo('default'),
    label: 'ABC',
    semanticLabel: 'Letters',
  );

  static const KeyBinding _shift = KeyBinding(
    action: KeyboardAction.shift(),
    semanticLabel: 'Shift',
  );

  static const KeyBinding _k1 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['.', ',', '?', '!', '1']),
    label: '1',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('.,?!')},
    semanticLabel: '1, punctuation',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
    ],
  );

  static const KeyBinding _k0 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap([' ', '0']),
    label: '0',
    semanticLabel: '0, space',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('0'), label: '0'),
    ],
  );

  /// The `2` key, captioned ABC.
  static const KeyBinding k2 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['a', 'b', 'c', '2']),
    label: '2',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('ABC')},
    semanticLabel: '2, ABC',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
    ],
  );

  /// The `3` key, captioned DEF.
  static const KeyBinding k3 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['d', 'e', 'f', '3']),
    label: '3',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('DEF')},
    semanticLabel: '3, DEF',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
    ],
  );

  /// The `4` key, captioned GHI.
  static const KeyBinding k4 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['g', 'h', 'i', '4']),
    label: '4',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('GHI')},
    semanticLabel: '4, GHI',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('4'), label: '4'),
    ],
  );

  /// The `5` key, captioned JKL.
  static const KeyBinding k5 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['j', 'k', 'l', '5']),
    label: '5',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('JKL')},
    semanticLabel: '5, JKL',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('5'), label: '5'),
    ],
  );

  /// The `6` key, captioned MNO.
  static const KeyBinding k6 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['m', 'n', 'o', '6']),
    label: '6',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('MNO')},
    semanticLabel: '6, MNO',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('6'), label: '6'),
    ],
  );

  /// The `7` key, captioned PQRS.
  static const KeyBinding k7 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['p', 'q', 'r', 's', '7']),
    label: '7',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('PQRS')},
    semanticLabel: '7, PQRS',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('7'), label: '7'),
    ],
  );

  /// The `8` key, captioned TUV.
  static const KeyBinding k8 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['t', 'u', 'v', '8']),
    label: '8',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('TUV')},
    semanticLabel: '8, TUV',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('8'), label: '8'),
    ],
  );

  /// The `9` key, captioned WXYZ.
  static const KeyBinding k9 = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.multiTap(['w', 'x', 'y', 'z', '9']),
    label: '9',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('WXYZ')},
    semanticLabel: '9, WXYZ',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('9'), label: '9'),
    ],
  );

  static KeyBinding _digit(String value) =>
      KeyBinding(action: KeyboardAction.character(value), label: value);

  static KeyBinding _symbol(
    String value, [
    List<String> alternates = const [],
  ]) => KeyBinding(
    action: KeyboardAction.character(value),
    label: value,
    alternates: [
      for (final alternate in alternates)
        KeyAlternate(
          action: KeyboardAction.character(alternate),
          label: alternate,
        ),
    ],
  );
}
