import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Layer names for [MathKeymap].
abstract final class MathLayerIds {
  static const String numbers = '123';
  static const String functions = 'fx';
  static const String abc = 'abc';
  static const String greek = 'greek';
}

/// Custom action IDs emitted by structural and math-template keys.
abstract final class MathActionIds {
  static const String ans = 'ans';
  static const String square = 'square';
  static const String cube = 'cube';
  static const String reciprocal = 'reciprocal';
  static const String power = 'power';
  static const String subscript = 'subscript';
  static const String exp10 = 'exp10';
  static const String expE = 'expE';
  static const String exp2 = 'exp2';
  static const String sqrt = 'sqrt';
  static const String cbrt = 'cbrt';
  static const String nthRoot = 'nthRoot';
  static const String fraction = 'fraction';
  static const String abs = 'abs';
  static const String norm = 'norm';
  static const String floor = 'floor';
  static const String ceil = 'ceil';
  static const String fn = 'fn';
  static const String sum = 'sum';
  static const String product = 'product';
  static const String integral = 'integral';
  static const String doubleIntegral = 'doubleIntegral';
  static const String contourIntegral = 'contourIntegral';
  static const String derivative = 'derivative';
  static const String partialDerivative = 'partialDerivative';
  static const String limit = 'limit';
  static const String matrix = 'matrix';
}

/// A math keymap with layers for numbers, functions, letters and Greek.
///
/// Long presses offer related symbols, and Greek letters sit on the Latin keys
/// they sound like.
class MathKeymap {
  const MathKeymap._();

  static const KeyDefinition _gap = KeyDefinition(
    action: KeyboardAction.spacer(),
    flex: 0.3,
  );

  static const KeyDefinition _backspace = KeyDefinition(
    action: KeyboardAction.backspace(),
    label: '⌫',
    icon: KeyboardIcons.backspace,
    semanticLabel: 'Backspace',
  );

  static const KeyDefinition _backspaceWide = KeyDefinition(
    action: KeyboardAction.backspace(),
    label: '⌫',
    icon: KeyboardIcons.backspace,
    flex: 1.5,
    semanticLabel: 'Backspace',
  );

  static const KeyDefinition _arrowLeft = KeyDefinition(
    action: KeyboardAction.arrowLeft(),
    label: '←',
    icon: KeyboardIcons.chevronLeft,
    semanticLabel: 'Move cursor left',
  );

  static const KeyDefinition _arrowRight = KeyDefinition(
    action: KeyboardAction.arrowRight(),
    label: '→',
    icon: KeyboardIcons.chevronRight,
    semanticLabel: 'Move cursor right',
  );

  static const KeyDefinition _enter = KeyDefinition(
    action: KeyboardAction.enter(),
    label: '↵',
    icon: KeyboardIcons.enter,
    semanticLabel: 'Evaluate',
  );

  static const KeyDefinition _enterWide = KeyDefinition(
    action: KeyboardAction.enter(),
    label: '↵',
    icon: KeyboardIcons.enter,
    flex: 1.5,
    semanticLabel: 'Evaluate',
  );

  static const KeyDefinition _shiftWide = KeyDefinition(
    action: KeyboardAction.shift(),
    label: '⇧',
    flex: 1.5,
    semanticLabel: 'Shift',
  );

  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Math',
    defaultLayerName: MathLayerIds.numbers,
    layers: {
      MathLayerIds.numbers: _numbersLayer,
      MathLayerIds.functions: _functionsLayer,
      MathLayerIds.abc: _abcLayer,
      MathLayerIds.greek: _greekLayer,
    },
  );

  /// Returns a copy of [defaultKeymap] with tonal overrides applied to digit
  /// keys on the numbers layer and to Enter keys on every layer.
  static KeyboardKeymap withTonalStyles({
    KeyboardTheme? numpadTheme,
    KeyboardTheme? accentTheme,
  }) {
    if (numpadTheme == null && accentTheme == null) return defaultKeymap;

    const numpadChars = {'0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '.'};

    KeyDefinition styleKey(KeyDefinition key) {
      if (accentTheme != null && key.action is EnterAction) {
        return key.copyWith(themeOverride: accentTheme);
      }
      if (numpadTheme != null) {
        final action = key.action;
        if (action case CharacterAction(:final value)
            when numpadChars.contains(value)) {
          return key.copyWith(themeOverride: numpadTheme);
        }
      }
      return key;
    }

    return KeyboardKeymap(
      name: defaultKeymap.name,
      defaultLayerName: defaultKeymap.defaultLayerName,
      layers: defaultKeymap.layers.map((name, layer) {
        final isNumbersLayer = name == MathLayerIds.numbers;
        return MapEntry(
          name,
          KeyboardLayer(
            name: layer.name,
            rows: layer.rows
                .map(
                  (row) => row.map((key) {
                    if (!isNumbersLayer && key.action is! EnterAction) {
                      return key;
                    }
                    return styleKey(key);
                  }).toList(),
                )
                .toList(),
          ),
        );
      }),
    );
  }

  // ─────────────────────────────── Layer 1: 123 ───────────────────────────────
  static const KeyboardLayer _numbersLayer = KeyboardLayer(
    name: MathLayerIds.numbers,
    rows: [
      [
        KeyDefinition(
          action: KeyboardAction.character('x'),
          label: 'x',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('y'), label: 'y'),
            KeyAlternate(action: KeyboardAction.character('z'), label: 'z'),
            KeyAlternate(action: KeyboardAction.character('t'), label: 't'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('y'),
          label: 'y',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('a'), label: 'a'),
            KeyAlternate(action: KeyboardAction.character('b'), label: 'b'),
            KeyAlternate(action: KeyboardAction.character('c'), label: 'c'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('π'),
          label: 'π',
          semanticLabel: 'pi',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('τ'),
              label: 'τ',
              semanticLabel: 'tau',
            ),
            KeyAlternate(
              action: KeyboardAction.character('∞'),
              label: '∞',
              semanticLabel: 'infinity',
            ),
            KeyAlternate(
              action: KeyboardAction.character('°'),
              label: '°',
              semanticLabel: 'degrees',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('e'),
          label: 'e',
          semanticLabel: 'Euler constant e',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('i'),
              label: 'i',
              semanticLabel: 'imaginary unit i',
            ),
            KeyAlternate(
              action: KeyboardAction.character('φ'),
              label: 'φ',
              semanticLabel: 'golden ratio phi',
            ),
          ],
        ),
        _gap,
        KeyDefinition(action: KeyboardAction.character('7'), label: '7'),
        KeyDefinition(action: KeyboardAction.character('8'), label: '8'),
        KeyDefinition(action: KeyboardAction.character('9'), label: '9'),
        KeyDefinition(
          action: KeyboardAction.character('/'),
          label: '÷',
          semanticLabel: 'divide',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('/'),
              label: '/',
              semanticLabel: 'slash',
            ),
            KeyAlternate(
              action: KeyboardAction.character('%'),
              label: '%',
              semanticLabel: 'percent',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('*'),
          label: '×',
          semanticLabel: 'multiply',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('·'),
              label: '·',
              semanticLabel: 'dot product',
            ),
          ],
        ),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.square),
          label: 'x²',
          semanticLabel: 'squared',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.cube),
              label: 'x³',
              semanticLabel: 'cubed',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.reciprocal),
              label: 'x⁻¹',
              semanticLabel: 'reciprocal',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.power),
          label: 'xⁿ',
          semanticLabel: 'exponent',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.subscript),
              label: 'xₙ',
              semanticLabel: 'subscript',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.exp10),
              label: '10ⁿ',
              semanticLabel: 'ten to the power',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.expE),
              label: 'eⁿ',
              semanticLabel: 'e to the power',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.sqrt),
          label: '√',
          semanticLabel: 'square root',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.cbrt),
              label: '∛',
              semanticLabel: 'cube root',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.nthRoot),
              label: 'ⁿ√',
              semanticLabel: 'nth root',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.fraction),
          label: 'a/b',
          semanticLabel: 'fraction',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'mod'},
              ),
              label: 'mod',
              semanticLabel: 'modulo',
            ),
            KeyAlternate(
              action: KeyboardAction.character('!'),
              label: '!',
              semanticLabel: 'factorial',
            ),
          ],
        ),
        _gap,
        KeyDefinition(action: KeyboardAction.character('4'), label: '4'),
        KeyDefinition(action: KeyboardAction.character('5'), label: '5'),
        KeyDefinition(action: KeyboardAction.character('6'), label: '6'),
        KeyDefinition(
          action: KeyboardAction.character('+'),
          label: '+',
          semanticLabel: 'plus',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('±'),
              label: '±',
              semanticLabel: 'plus or minus',
            ),
          ],
        ),
        KeyDefinition(action: KeyboardAction.character('-'), label: '−'),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.character('('),
          label: '(',
          semanticLabel: 'open parenthesis',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('['), label: '['),
            KeyAlternate(action: KeyboardAction.character('{'), label: '{'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character(')'),
          label: ')',
          semanticLabel: 'close parenthesis',
          alternates: [
            KeyAlternate(action: KeyboardAction.character(']'), label: ']'),
            KeyAlternate(action: KeyboardAction.character('}'), label: '}'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.abs),
          label: '|x|',
          semanticLabel: 'absolute value',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.norm),
              label: '‖x‖',
              semanticLabel: 'norm',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.floor),
              label: '⌊x⌋',
              semanticLabel: 'floor',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.ceil),
              label: '⌈x⌉',
              semanticLabel: 'ceiling',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('='),
          label: '=',
          semanticLabel: 'equals',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≈'), label: '≈'),
            KeyAlternate(action: KeyboardAction.character('≠'), label: '≠'),
            KeyAlternate(
              action: KeyboardAction.macro(':='),
              label: ':=',
              semanticLabel: 'assign',
            ),
          ],
        ),
        _gap,
        KeyDefinition(action: KeyboardAction.character('1'), label: '1'),
        KeyDefinition(action: KeyboardAction.character('2'), label: '2'),
        KeyDefinition(action: KeyboardAction.character('3'), label: '3'),
        KeyDefinition(action: KeyboardAction.character(','), label: ','),
        _backspace,
      ],
      [
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.ans),
          label: 'ans',
          semanticLabel: 'previous answer',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.clear(),
              label: 'CLR',
              semanticLabel: 'clear all',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('<'),
          label: '<',
          semanticLabel: 'less than',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≤'), label: '≤'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('>'),
          label: '>',
          semanticLabel: 'greater than',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≥'), label: '≥'),
          ],
        ),
        KeyDefinition(action: KeyboardAction.character('%'), label: '%'),
        _gap,
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.macro('00'),
              label: '00',
              semanticLabel: 'double zero',
            ),
          ],
        ),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        _arrowLeft,
        _arrowRight,
        _enter,
      ],
    ],
  );

  // ────────────────────────────── Layer 2: f(x) ──────────────────────────────
  static const KeyboardLayer _functionsLayer = KeyboardLayer(
    name: MathLayerIds.functions,
    rows: [
      [
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'sin'},
          ),
          label: 'sin',
          semanticLabel: 'sine',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'asin'},
              ),
              label: 'sin⁻¹',
              semanticLabel: 'inverse sine',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'sinh'},
              ),
              label: 'sinh',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'cos'},
          ),
          label: 'cos',
          semanticLabel: 'cosine',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'acos'},
              ),
              label: 'cos⁻¹',
              semanticLabel: 'inverse cosine',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'cosh'},
              ),
              label: 'cosh',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'tan'},
          ),
          label: 'tan',
          semanticLabel: 'tangent',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'atan'},
              ),
              label: 'tan⁻¹',
              semanticLabel: 'inverse tangent',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'ln'}),
          label: 'ln',
          semanticLabel: 'natural log',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'log2'},
              ),
              label: 'log₂',
              semanticLabel: 'log base 2',
            ),
          ],
        ),
        _gap,
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.sum),
          label: '∑',
          semanticLabel: 'summation',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.product),
              label: '∏',
              semanticLabel: 'product',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.integral),
          label: '∫',
          semanticLabel: 'integral',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.doubleIntegral),
              label: '∬',
              semanticLabel: 'double integral',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.contourIntegral),
              label: '∮',
              semanticLabel: 'contour integral',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.derivative),
          label: 'd/dx',
          semanticLabel: 'derivative',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.partialDerivative),
              label: '∂/∂x',
              semanticLabel: 'partial derivative',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.limit),
          label: 'lim',
          semanticLabel: 'limit',
        ),
        KeyDefinition(
          action: KeyboardAction.character('∞'),
          label: '∞',
          semanticLabel: 'infinity',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('ℝ'), label: 'ℝ'),
            KeyAlternate(action: KeyboardAction.character('ℤ'), label: 'ℤ'),
            KeyAlternate(action: KeyboardAction.character('ℕ'), label: 'ℕ'),
          ],
        ),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'log'},
          ),
          label: 'log',
          semanticLabel: 'logarithm',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'log10'},
              ),
              label: 'log₁₀',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.expE),
          label: 'eⁿ',
          semanticLabel: 'e to the power',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.exp10),
              label: '10ⁿ',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.exp2),
              label: '2ⁿ',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.nthRoot),
          label: 'ⁿ√',
          semanticLabel: 'nth root',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.sqrt),
              label: '√',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(MathActionIds.subscript),
          label: 'xₙ',
          semanticLabel: 'subscript',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(MathActionIds.power),
              label: 'xⁿ',
            ),
          ],
        ),
        _gap,
        KeyDefinition(
          action: KeyboardAction.character('∈'),
          label: '∈',
          semanticLabel: 'element of',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('∉'), label: '∉'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('⊂'),
          label: '⊂',
          semanticLabel: 'subset',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('⊆'), label: '⊆'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('∪'),
          label: '∪',
          semanticLabel: 'union',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('∩'), label: '∩'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('∀'),
          label: '∀',
          semanticLabel: 'for all',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('∃'), label: '∃'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('¬'),
          label: '¬',
          semanticLabel: 'logical not',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('∧'), label: '∧'),
            KeyAlternate(action: KeyboardAction.character('∨'), label: '∨'),
          ],
        ),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'abs'},
          ),
          label: 'abs',
          semanticLabel: 'absolute value function',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'floor'},
              ),
              label: 'floor',
            ),
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'ceil'},
              ),
              label: 'ceil',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'min'},
          ),
          label: 'min',
          semanticLabel: 'minimum',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.fn,
                data: {'name': 'max'},
              ),
              label: 'max',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'mod'},
          ),
          label: 'mod',
          semanticLabel: 'modulo',
        ),
        KeyDefinition(
          action: KeyboardAction.character('!'),
          label: '!',
          semanticLabel: 'factorial',
        ),
        _gap,
        KeyDefinition(
          action: KeyboardAction.character('→'),
          label: '→',
          semanticLabel: 'right arrow',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('⇒'), label: '⇒'),
            KeyAlternate(action: KeyboardAction.character('⇔'), label: '⇔'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('≠'),
          label: '≠',
          semanticLabel: 'not equal',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≈'), label: '≈'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('≤'),
          label: '≤',
          semanticLabel: 'less than or equal',
        ),
        KeyDefinition(
          action: KeyboardAction.custom(
            MathActionIds.matrix,
            data: {'rows': 2, 'cols': 2},
          ),
          label: '[□]',
          semanticLabel: '2 by 2 matrix',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.custom(
                MathActionIds.matrix,
                data: {'rows': 3, 'cols': 3},
              ),
              label: '3×3',
            ),
          ],
        ),
        _backspace,
      ],
      [
        KeyDefinition(action: KeyboardAction.character('°'), label: '°'),
        KeyDefinition(
          action: KeyboardAction.character('i'),
          label: 'i',
          semanticLabel: 'imaginary unit i',
        ),
        KeyDefinition(action: KeyboardAction.character('['), label: '['),
        KeyDefinition(action: KeyboardAction.character(']'), label: ']'),
        _gap,
        KeyDefinition(action: KeyboardAction.character('_'), label: '_'),
        KeyDefinition(action: KeyboardAction.macro(':='), label: ':='),
        _arrowLeft,
        _arrowRight,
        _enter,
      ],
    ],
  );

  // ────────────────────────────── Layer 3: abc ───────────────────────────────
  static const KeyboardLayer _abcLayer = KeyboardLayer(
    name: MathLayerIds.abc,
    rows: [
      [
        KeyDefinition(
          action: KeyboardAction.character('q'),
          label: 'q',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('w'),
          label: 'w',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('e'),
          label: 'e',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('r'),
          label: 'r',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('4'), label: '4'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('t'),
          label: 't',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('5'), label: '5'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('y'),
          label: 'y',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('6'), label: '6'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('u'),
          label: 'u',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('7'), label: '7'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('i'),
          label: 'i',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('8'), label: '8'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('o'),
          label: 'o',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('9'), label: '9'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('p'),
          label: 'p',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('0'), label: '0'),
          ],
        ),
      ],
      [
        KeyDefinition(action: KeyboardAction.spacer(), flex: 0.5),
        KeyDefinition(action: KeyboardAction.character('a'), label: 'a'),
        KeyDefinition(action: KeyboardAction.character('s'), label: 's'),
        KeyDefinition(action: KeyboardAction.character('d'), label: 'd'),
        KeyDefinition(action: KeyboardAction.character('f'), label: 'f'),
        KeyDefinition(action: KeyboardAction.character('g'), label: 'g'),
        KeyDefinition(action: KeyboardAction.character('h'), label: 'h'),
        KeyDefinition(action: KeyboardAction.character('j'), label: 'j'),
        KeyDefinition(action: KeyboardAction.character('k'), label: 'k'),
        KeyDefinition(action: KeyboardAction.character('l'), label: 'l'),
        KeyDefinition(action: KeyboardAction.spacer(), flex: 0.5),
      ],
      [
        _shiftWide,
        KeyDefinition(action: KeyboardAction.character('z'), label: 'z'),
        KeyDefinition(action: KeyboardAction.character('x'), label: 'x'),
        KeyDefinition(action: KeyboardAction.character('c'), label: 'c'),
        KeyDefinition(action: KeyboardAction.character('v'), label: 'v'),
        KeyDefinition(action: KeyboardAction.character('b'), label: 'b'),
        KeyDefinition(action: KeyboardAction.character('n'), label: 'n'),
        KeyDefinition(action: KeyboardAction.character('m'), label: 'm'),
        _backspaceWide,
      ],
      [
        KeyDefinition(action: KeyboardAction.character('('), label: '('),
        KeyDefinition(action: KeyboardAction.character(')'), label: ')'),
        KeyDefinition(action: KeyboardAction.character(','), label: ','),
        KeyDefinition(action: KeyboardAction.space(), label: '', flex: 2.5),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        _arrowLeft,
        _arrowRight,
        _enterWide,
      ],
    ],
  );

  // ───────────────────────────── Layer 4: αβγ ────────────────────────────────
  static const KeyboardLayer _greekLayer = KeyboardLayer(
    name: MathLayerIds.greek,
    rows: [
      [
        KeyDefinition(
          action: KeyboardAction.character('θ'),
          label: 'θ',
          semanticLabel: 'theta',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ϑ'),
              label: 'ϑ',
              semanticLabel: 'theta variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('Θ'),
              label: 'Θ',
              semanticLabel: 'theta variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('ω'),
          label: 'ω',
          semanticLabel: 'omega',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Ω'),
              label: 'Ω',
              semanticLabel: 'omega variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('ε'),
          label: 'ε',
          semanticLabel: 'epsilon',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ϵ'),
              label: 'ϵ',
              semanticLabel: 'epsilon variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('∈'),
              label: '∈',
              semanticLabel: 'epsilon variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('ρ'),
          label: 'ρ',
          semanticLabel: 'rho',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ϱ'),
              label: 'ϱ',
              semanticLabel: 'rho variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('τ'),
          label: 'τ',
          semanticLabel: 'tau',
        ),
        KeyDefinition(
          action: KeyboardAction.character('ψ'),
          label: 'ψ',
          semanticLabel: 'psi',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Ψ'),
              label: 'Ψ',
              semanticLabel: 'psi variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('υ'),
          label: 'υ',
          semanticLabel: 'upsilon',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Υ'),
              label: 'Υ',
              semanticLabel: 'upsilon variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('ι'),
          label: 'ι',
          semanticLabel: 'iota',
        ),
        KeyDefinition(
          action: KeyboardAction.character('ο'),
          label: 'ο',
          semanticLabel: 'omicron',
        ),
        KeyDefinition(
          action: KeyboardAction.character('π'),
          label: 'π',
          semanticLabel: 'pi',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ϖ'),
              label: 'ϖ',
              semanticLabel: 'pi variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('Π'),
              label: 'Π',
              semanticLabel: 'pi variant',
            ),
          ],
        ),
      ],
      [
        KeyDefinition(action: KeyboardAction.spacer(), flex: 0.5),
        KeyDefinition(
          action: KeyboardAction.character('α'),
          label: 'α',
          semanticLabel: 'alpha',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Α'),
              label: 'Α',
              semanticLabel: 'alpha variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('σ'),
          label: 'σ',
          semanticLabel: 'sigma',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ς'),
              label: 'ς',
              semanticLabel: 'sigma variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('Σ'),
              label: 'Σ',
              semanticLabel: 'sigma variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('δ'),
          label: 'δ',
          semanticLabel: 'delta',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Δ'),
              label: 'Δ',
              semanticLabel: 'delta variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('∂'),
              label: '∂',
              semanticLabel: 'delta variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('φ'),
          label: 'φ',
          semanticLabel: 'phi',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ϕ'),
              label: 'ϕ',
              semanticLabel: 'phi variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('Φ'),
              label: 'Φ',
              semanticLabel: 'phi variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('γ'),
          label: 'γ',
          semanticLabel: 'gamma',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Γ'),
              label: 'Γ',
              semanticLabel: 'gamma variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('η'),
          label: 'η',
          semanticLabel: 'eta',
        ),
        KeyDefinition(
          action: KeyboardAction.character('ξ'),
          label: 'ξ',
          semanticLabel: 'xi',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Ξ'),
              label: 'Ξ',
              semanticLabel: 'xi variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('κ'),
          label: 'κ',
          semanticLabel: 'kappa',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('ϰ'),
              label: 'ϰ',
              semanticLabel: 'kappa variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('λ'),
          label: 'λ',
          semanticLabel: 'lambda',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Λ'),
              label: 'Λ',
              semanticLabel: 'lambda variant',
            ),
          ],
        ),
        KeyDefinition(action: KeyboardAction.spacer(), flex: 0.5),
      ],
      [
        _shiftWide,
        KeyDefinition(
          action: KeyboardAction.character('ζ'),
          label: 'ζ',
          semanticLabel: 'zeta',
        ),
        KeyDefinition(
          action: KeyboardAction.character('χ'),
          label: 'χ',
          semanticLabel: 'chi',
        ),
        KeyDefinition(
          action: KeyboardAction.character('ς'),
          label: 'ς',
          semanticLabel: 'final sigma',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('Σ'),
              label: 'Σ',
              semanticLabel: 'final sigma variant',
            ),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('ν'),
          label: 'ν',
          semanticLabel: 'nu',
        ),
        KeyDefinition(
          action: KeyboardAction.character('β'),
          label: 'β',
          semanticLabel: 'beta',
        ),
        KeyDefinition(
          action: KeyboardAction.character('μ'),
          label: 'μ',
          semanticLabel: 'mu',
        ),
        KeyDefinition(
          action: KeyboardAction.character('∂'),
          label: '∂',
          semanticLabel: 'partial',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('∇'),
              label: '∇',
              semanticLabel: 'partial variant',
            ),
            KeyAlternate(
              action: KeyboardAction.character('Δ'),
              label: 'Δ',
              semanticLabel: 'partial variant',
            ),
          ],
        ),
        _backspaceWide,
      ],
      [
        KeyDefinition(action: KeyboardAction.character('('), label: '('),
        KeyDefinition(action: KeyboardAction.character(')'), label: ')'),
        KeyDefinition(action: KeyboardAction.character(','), label: ','),
        KeyDefinition(action: KeyboardAction.space(), label: '', flex: 2.5),
        KeyDefinition(action: KeyboardAction.character('='), label: '='),
        _arrowLeft,
        _arrowRight,
        _enterWide,
      ],
    ],
  );
}
