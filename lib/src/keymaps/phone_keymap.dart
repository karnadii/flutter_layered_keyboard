import 'package:flutter/widgets.dart';

import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_node.dart';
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
/// Gboard draws its dial pad, and Enter is an action key here rather
/// than a primary one, so the whole right-hand column stays one colour.
abstract final class PhoneKeymap {
  /// The phone keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Phone',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer, 'symbols': _symbolsLayer},
  );

  static final KeyboardLayer _defaultLayer = _stadiumLayer(
    KeyboardLayer.rows('default', [
      [
        const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
        k2,
        k3,
        _minus,
      ],
      [k4, k5, k6, _space],
      [k7, k8, k9, const KeyBinding.backspace()],
      [_toSymbols, _k0, _dot, _enter],
    ]),
  );

  static final KeyboardLayer _symbolsLayer = _stadiumLayer(
    KeyboardLayer.rows('symbols', [
      [_symbol('('), _symbol('/'), _symbol(')'), _minus],
      [_symbol('N'), _pause, _symbol(','), _space],
      [_symbol('*'), _wait, _symbol('#'), const KeyBinding.backspace()],
      [_toDigits, _symbol('+'), _dot, _enter],
    ]),
  );

  // An action key, not a primary one: Gboard colours the whole column.
  static const KeyBinding _enter = KeyBinding.enter(role: KeyRole.action);

  static const KeyBinding _minus = KeyBinding(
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
    action: KeyboardAction.character('.'),
    label: '.',
  );

  // The builder shows the + beside the 0, so the corner hint stays
  // empty: with an alternate the hint would repeat it.
  static final KeyBinding _k0 = KeyBinding(
    action: const KeyboardAction.character('0'),
    label: '0',
    hintLabel: '',
    alternates: [
      const KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
    ],
    semanticLabel: '0, plus',
    labelBuilder: _digitLabel('0', '+'),
  );

  static const KeyBinding _pause = KeyBinding(
    action: KeyboardAction.character(','),
    label: 'Pause',
    semanticLabel: 'Pause, comma',
  );

  static const KeyBinding _wait = KeyBinding(
    action: KeyboardAction.character(';'),
    label: 'Wait',
    semanticLabel: 'Wait, semicolon',
  );

  static KeyBinding _symbol(String value) =>
      KeyBinding(action: KeyboardAction.character(value), label: value);

  /// The `2` key, with ABC beside the digit.
  static final KeyBinding k2 = KeyBinding(
    action: const KeyboardAction.character('2'),
    label: '2',
    semanticLabel: '2, ABC',
    labelBuilder: _digitLabel('2', 'ABC'),
  );

  /// The `3` key, with DEF beside the digit.
  static final KeyBinding k3 = KeyBinding(
    action: const KeyboardAction.character('3'),
    label: '3',
    semanticLabel: '3, DEF',
    labelBuilder: _digitLabel('3', 'DEF'),
  );

  /// The `4` key, with GHI beside the digit.
  static final KeyBinding k4 = KeyBinding(
    action: const KeyboardAction.character('4'),
    label: '4',
    semanticLabel: '4, GHI',
    labelBuilder: _digitLabel('4', 'GHI'),
  );

  /// The `5` key, with JKL beside the digit.
  static final KeyBinding k5 = KeyBinding(
    action: const KeyboardAction.character('5'),
    label: '5',
    semanticLabel: '5, JKL',
    labelBuilder: _digitLabel('5', 'JKL'),
  );

  /// The `6` key, with MNO beside the digit.
  static final KeyBinding k6 = KeyBinding(
    action: const KeyboardAction.character('6'),
    label: '6',
    semanticLabel: '6, MNO',
    labelBuilder: _digitLabel('6', 'MNO'),
  );

  /// The `7` key, with PQRS beside the digit.
  static final KeyBinding k7 = KeyBinding(
    action: const KeyboardAction.character('7'),
    label: '7',
    semanticLabel: '7, PQRS',
    labelBuilder: _digitLabel('7', 'PQRS'),
  );

  /// The `8` key, with TUV beside the digit.
  static final KeyBinding k8 = KeyBinding(
    action: const KeyboardAction.character('8'),
    label: '8',
    semanticLabel: '8, TUV',
    labelBuilder: _digitLabel('8', 'TUV'),
  );

  /// The `9` key, with WXYZ beside the digit.
  static final KeyBinding k9 = KeyBinding(
    action: const KeyboardAction.character('9'),
    label: '9',
    semanticLabel: '9, WXYZ',
    labelBuilder: _digitLabel('9', 'WXYZ'),
  );
}

/// [layer] with every slot shaped as a stadium, the pill Gboard draws
/// its dial-pad keys as. The layout keeps its id and slots, so bindings
/// and fall-through by position are unchanged; a touch in a stadium's
/// corners goes to the nearest key, as shapes do.
KeyboardLayer _stadiumLayer(KeyboardLayer layer) {
  final layout = layer.layout!;
  return layer.withRowsLayout(
    KeyboardLayout.validated(
      layout.id,
      _stadiumNode(layout.root),
      pinnedRoot: layout.pinnedRoot == null
          ? null
          : _stadiumNode(layout.pinnedRoot!),
      floatingRegions: layout.floatingRegions,
    ),
  );
}

LayoutNode _stadiumNode(LayoutNode node) => switch (node) {
  KeySlot(:final id) => KeySlot(id, shape: const KeyShape.stadium()),
  ColumnNode(:final children) => ColumnNode([
    for (final child in children) _stadiumChild(child),
  ]),
  RowNode(:final children) => RowNode([
    for (final child in children) _stadiumChild(child),
  ]),
  _ => node,
};

LayoutChild _stadiumChild(LayoutChild child) {
  final node = _stadiumNode(child.node);
  return child.flex != null
      ? LayoutChild.flex(node, child.flex!)
      : LayoutChild.fixed(node, child.units!);
}

/// The face of a dial-pad digit key: the big [digit] in the left half
/// and [side] (its letters, or `+` on `0`) in the right half, as Gboard
/// draws them. Captions sit under a label, so they cannot do this; a
/// label builder draws the pair itself. Popup surfaces get the digit
/// alone, at the size a plain label would be.
KeyLabelBuilder _digitLabel(String digit, String side) {
  return (context, info) {
    final scale = info.scaleFactor;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    final digitText = Text(
      digit,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      textScaler: scaler,
      style: TextStyle(color: info.color, fontSize: 20 * scale, height: 1),
    );
    if (info.surface != KeyLabelSurface.key) return digitText;
    return Row(
      children: [
        Expanded(child: digitText),
        Expanded(
          child: Text(
            side,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            textScaler: scaler,
            style: TextStyle(
              color: info.color,
              fontSize: 11 * scale,
              height: 1,
            ),
          ),
        ),
      ],
    );
  };
}
