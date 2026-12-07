import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:katex/katex.dart';
import 'package:material_ui/material_ui.dart';

import 'math_keymap.dart';

/// The slot the cursor lands in after the key is pressed.
const _cursor = r'{\color{#60a5fa}\blacksquare}';

/// A slot that is filled in afterwards.
const _slot = r'\square';

/// What each template key draws, by custom action id.
const _templates = <String, String>{
  MathActionIds.square: '$_cursor^2',
  MathActionIds.cube: '$_cursor^3',
  MathActionIds.reciprocal: '$_cursor^{-1}',
  MathActionIds.power: '$_cursor^{$_slot}',
  MathActionIds.subscript: '${_cursor}_{$_slot}',
  MathActionIds.exp10: '10^{$_cursor}',
  MathActionIds.expE: 'e^{$_cursor}',
  MathActionIds.exp2: '2^{$_cursor}',
  MathActionIds.sqrt: '\\sqrt{$_cursor}',
  MathActionIds.cbrt: '\\sqrt[3]{$_cursor}',
  MathActionIds.nthRoot: '\\sqrt[$_slot]{$_cursor}',
  MathActionIds.fraction: '\\dfrac{$_cursor}{$_slot}',
  MathActionIds.abs: '|$_cursor|',
  MathActionIds.norm: '\\|$_cursor\\|',
  MathActionIds.floor: '\\lfloor $_cursor \\rfloor',
  MathActionIds.ceil: '\\lceil $_cursor \\rceil',
  MathActionIds.sum: '\\sum_{$_slot}^{$_slot}',
  MathActionIds.product: '\\prod_{$_slot}^{$_slot}',
  MathActionIds.integral: '\\int $_cursor',
  MathActionIds.doubleIntegral: '\\iint $_cursor',
  MathActionIds.contourIntegral: '\\oint $_cursor',
  MathActionIds.derivative: '\\frac{d}{d$_slot}',
  MathActionIds.partialDerivative: '\\frac{\\partial}{\\partial $_slot}',
  MathActionIds.limit: '\\lim_{$_slot}',
  MathActionIds.matrix:
      '\\begin{bmatrix}$_cursor & $_slot \\\\ $_slot & $_slot\\end{bmatrix}',
};

/// Operators whose limits belong above and below.
const _displayStyle = {
  MathActionIds.sum,
  MathActionIds.product,
  MathActionIds.limit,
};

/// [keymap] with typeset template keys and named Greek letters.
///
/// Call it once: a keymap compares label builders by identity.
KeyboardKeymap withMathLabels(KeyboardKeymap keymap) => KeyboardKeymap(
  name: keymap.name,
  defaultLayerName: keymap.defaultLayerName,
  conditionalLayers: keymap.conditionalLayers,
  layers: {
    for (final MapEntry(key: name, value: layer) in keymap.layers.entries)
      name: KeyboardLayer(
        name: layer.name,
        rows: [
          for (final row in layer.rows)
            [for (final key in row) _decorate(key, name)],
        ],
      ),
  },
);

KeyDefinition _decorate(KeyDefinition key, String layer) {
  final isNamedLetter =
      layer == MathLayerIds.greek && key.action is CharacterAction;
  return key.copyWith(
    labelBuilder: _labelFor(key.action),
    caption: isNamedLetter ? key.semanticLabel : null,
    alternates: [
      for (final alternate in key.alternates)
        alternate.copyWith(labelBuilder: _labelFor(alternate.action)),
    ],
  );
}

KeyLabelBuilder? _labelFor(KeyboardAction action) {
  if (action is! CustomAction) return null;
  final tex = _templates[action.id];
  if (tex == null) return null;
  final display = _displayStyle.contains(action.id);
  // The label gets the key's constraints, so shrink formulas that are too big.
  return (context, info) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Math(
      tex,
      displayMode: display,
      fontSize: 17 * info.scaleFactor,
      color: info.color,
    ),
  );
}
