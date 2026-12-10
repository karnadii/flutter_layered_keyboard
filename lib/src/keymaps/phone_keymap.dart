import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_label_builder.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A 4×4 phone dial pad, drawn as Gboard draws it: on a digit key the
/// big digit stands on the left and its letters on the right.
///
/// Like Gboard's phone pad it has two layers: `default` with the digits,
/// and `symbols` behind the `*#` key, left again with `123`. Pause types
/// a comma and Wait a semicolon, as they do in a dialled number, and the
/// right-hand column of `-`, space, Backspace and Enter is the same on
/// both. Holding `0` types `+` at once. Every key is a stadium, as
/// Gboard draws its dial pad, Enter is an action key here rather than
/// a primary one, so the whole right-hand column stays one colour,
/// and no key shows a press popup.
abstract final class PhoneKeymap {
  /// The phone keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Phone',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer, 'symbols': _symbolsLayer},
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('1'),
        label: '1',
      ),
      k2,
      k3,
      _minus,
    ],
    [k4, k5, k6, _space],
    [k7, k8, k9, const KeyBinding.backspace()],
    [_toSymbols, _k0, _dot, _enter],
  ]).withSlotShape(const KeyShape.stadium());

  static final KeyboardLayer _symbolsLayer = KeyboardLayer.rows('symbols', [
    [_symbol('('), _symbol('/'), _symbol(')'), _minus],
    [_symbol('N'), _pause, _symbol(','), _space],
    [_symbol('*'), _wait, _symbol('#'), const KeyBinding.backspace()],
    [_toDigits, _symbol('+'), _dot, _enter],
  ]).withSlotShape(const KeyShape.stadium());

  // An action key, not a primary one: Gboard colours the whole column.
  static const KeyBinding _enter = KeyBinding.enter(role: KeyRole.action);

  static const KeyBinding _minus = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character('-'),
    label: '-',
    role: KeyRole.action,
  );

  static const KeyBinding _space = KeyBinding(
    action: KeyboardAction.space(),
    icon: KeyboardIcons.spaceBar,
    role: KeyRole.action,
    semanticLabel: 'Space',
    id: KeyId('space'),
  );

  static const KeyBinding _toSymbols = KeyBinding(
    action: KeyboardAction.layerTo('symbols'),
    label: '*#',
    semanticLabel: 'Symbols',
  );

  static const KeyBinding _toDigits = KeyBinding(
    action: KeyboardAction.layerTo('default'),
    label: '123',
    semanticLabel: 'Digits',
  );

  static const KeyBinding _dot = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character('.'),
    label: '.',
  );

  // The builder shows the + beside the 0, so the corner hint stays
  // empty: with an alternate the hint would repeat it.
  static final KeyBinding _k0 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('0'),
    label: '0',
    hintLabel: '',
    alternates: [
      const KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
    ],
    semanticLabel: '0, plus',
    labelBuilder: leftRightLabel('0', '+'),
  );

  static const KeyBinding _pause = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character(','),
    label: 'Pause',
    semanticLabel: 'Pause, comma',
  );

  static const KeyBinding _wait = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character(';'),
    label: 'Wait',
    semanticLabel: 'Wait, semicolon',
  );

  static KeyBinding _symbol(String value) => KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character(value),
    label: value,
  );

  /// The `2` key, with ABC beside the digit.
  static final KeyBinding k2 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('2'),
    label: '2',
    semanticLabel: '2, ABC',
    labelBuilder: leftRightLabel('2', 'ABC'),
  );

  /// The `3` key, with DEF beside the digit.
  static final KeyBinding k3 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('3'),
    label: '3',
    semanticLabel: '3, DEF',
    labelBuilder: leftRightLabel('3', 'DEF'),
  );

  /// The `4` key, with GHI beside the digit.
  static final KeyBinding k4 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('4'),
    label: '4',
    semanticLabel: '4, GHI',
    labelBuilder: leftRightLabel('4', 'GHI'),
  );

  /// The `5` key, with JKL beside the digit.
  static final KeyBinding k5 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('5'),
    label: '5',
    semanticLabel: '5, JKL',
    labelBuilder: leftRightLabel('5', 'JKL'),
  );

  /// The `6` key, with MNO beside the digit.
  static final KeyBinding k6 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('6'),
    label: '6',
    semanticLabel: '6, MNO',
    labelBuilder: leftRightLabel('6', 'MNO'),
  );

  /// The `7` key, with PQRS beside the digit.
  static final KeyBinding k7 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('7'),
    label: '7',
    semanticLabel: '7, PQRS',
    labelBuilder: leftRightLabel('7', 'PQRS'),
  );

  /// The `8` key, with TUV beside the digit.
  static final KeyBinding k8 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('8'),
    label: '8',
    semanticLabel: '8, TUV',
    labelBuilder: leftRightLabel('8', 'TUV'),
  );

  /// The `9` key, with WXYZ beside the digit.
  static final KeyBinding k9 = KeyBinding(
    showPressPopup: false,
    action: const KeyboardAction.character('9'),
    label: '9',
    semanticLabel: '9, WXYZ',
    labelBuilder: leftRightLabel('9', 'WXYZ'),
  );
}
