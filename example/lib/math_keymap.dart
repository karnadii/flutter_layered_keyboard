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

  static const RowGap _gap = RowGap(flex: 0.3);

  static const KeyBinding _backspace = KeyBinding(
    action: KeyboardAction.backspace(),
    label: '⌫',
    icon: KeyboardIcons.backspace,
    semanticLabel: 'Backspace',
  );

  static const RowSpan _backspaceWide = RowSpan(_backspace, 1.5);

  static const KeyBinding _arrowLeft = KeyBinding(
    action: KeyboardAction.arrowLeft(),
    label: '←',
    icon: KeyboardIcons.chevronLeft,
    semanticLabel: 'Move cursor left',
  );

  static const KeyBinding _arrowUp = KeyBinding(
    action: KeyboardAction.arrowUp(),
    label: '↑',
    semanticLabel: 'Move cursor up',
  );

  static const KeyBinding _arrowDown = KeyBinding(
    action: KeyboardAction.arrowDown(),
    label: '↓',
    semanticLabel: 'Move cursor down',
  );

  static const KeyBinding _arrowRight = KeyBinding(
    action: KeyboardAction.arrowRight(),
    label: '→',
    icon: KeyboardIcons.chevronRight,
    semanticLabel: 'Move cursor right',
  );

  static const KeyBinding _enter = KeyBinding(
    action: KeyboardAction.enter(),
    label: '↵',
    icon: KeyboardIcons.enter,
    semanticLabel: 'Evaluate',
  );

  static const RowSpan _enterWide = RowSpan(_enter, 1.5);

  static const RowSpan _shiftWide = RowSpan(
    KeyBinding(
      action: KeyboardAction.shift(),
      label: '⇧',
      semanticLabel: 'Shift',
    ),
    1.5,
  );

  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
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

    KeyBinding styleKey(KeyBinding key) {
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
          layer.mapBindings((id, key) {
            if (!isNumbersLayer && key.action is! EnterAction) {
              return key;
            }
            return styleKey(key);
          }),
        );
      }),
    );
  }

  // ─────────────────────────────── Layer 1: 123 ───────────────────────────────
  static final KeyboardLayer _numbersLayer = KeyboardLayer.rows(
    MathLayerIds.numbers,
    [
      [
        KeyBinding(
          action: KeyboardAction.character('x'),
          label: 'x',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('y'), label: 'y'),
            KeyAlternate(action: KeyboardAction.character('z'), label: 'z'),
            KeyAlternate(action: KeyboardAction.character('t'), label: 't'),
          ],
        ),
        KeyBinding(
          action: KeyboardAction.character('y'),
          label: 'y',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('a'), label: 'a'),
            KeyAlternate(action: KeyboardAction.character('b'), label: 'b'),
            KeyAlternate(action: KeyboardAction.character('c'), label: 'c'),
          ],
        ),
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(action: KeyboardAction.character('7'), label: '7'),
        KeyBinding(action: KeyboardAction.character('8'), label: '8'),
        KeyBinding(action: KeyboardAction.character('9'), label: '9'),
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(action: KeyboardAction.character('4'), label: '4'),
        KeyBinding(action: KeyboardAction.character('5'), label: '5'),
        KeyBinding(action: KeyboardAction.character('6'), label: '6'),
        KeyBinding(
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
        KeyBinding(action: KeyboardAction.character('-'), label: '−'),
      ],
      [
        KeyBinding(
          action: KeyboardAction.character('('),
          label: '(',
          semanticLabel: 'open parenthesis',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('['), label: '['),
            KeyAlternate(action: KeyboardAction.character('{'), label: '{'),
          ],
        ),
        KeyBinding(
          action: KeyboardAction.character(')'),
          label: ')',
          semanticLabel: 'close parenthesis',
          alternates: [
            KeyAlternate(action: KeyboardAction.character(']'), label: ']'),
            KeyAlternate(action: KeyboardAction.character('}'), label: '}'),
          ],
        ),
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(action: KeyboardAction.character('1'), label: '1'),
        KeyBinding(action: KeyboardAction.character('2'), label: '2'),
        KeyBinding(action: KeyboardAction.character('3'), label: '3'),
        KeyBinding(action: KeyboardAction.character(','), label: ','),
        _backspace,
      ],
      [
        KeyBinding(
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
        KeyBinding(
          action: KeyboardAction.character('<'),
          label: '<',
          semanticLabel: 'less than',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≤'), label: '≤'),
          ],
        ),
        KeyBinding(
          action: KeyboardAction.character('>'),
          label: '>',
          semanticLabel: 'greater than',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≥'), label: '≥'),
          ],
        ),
        KeyBinding(action: KeyboardAction.character('%'), label: '%'),
        _gap,
        KeyBinding(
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
        KeyBinding(action: KeyboardAction.character('.'), label: '.'),
        _arrowLeft,
        RowSplit.vertical([_arrowUp, _arrowDown]),
        _arrowRight,
        _enter,
      ],
    ],
  );

  // ────────────────────────────── Layer 2: f(x) ──────────────────────────────
  static final KeyboardLayer
  _functionsLayer = KeyboardLayer.rows(MathLayerIds.functions, [
    [
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'sin'}),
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'cos'}),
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'tan'}),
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
      KeyBinding(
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
      KeyBinding(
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
      KeyBinding(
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
      KeyBinding(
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.limit),
        label: 'lim',
        semanticLabel: 'limit',
      ),
      KeyBinding(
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'log'}),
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
      KeyBinding(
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
      KeyBinding(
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
      KeyBinding(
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
      KeyBinding(
        action: KeyboardAction.character('∈'),
        label: '∈',
        semanticLabel: 'element of',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('∉'), label: '∉'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('⊂'),
        label: '⊂',
        semanticLabel: 'subset',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('⊆'), label: '⊆'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('∪'),
        label: '∪',
        semanticLabel: 'union',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('∩'), label: '∩'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('∀'),
        label: '∀',
        semanticLabel: 'for all',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('∃'), label: '∃'),
        ],
      ),
      KeyBinding(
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'abs'}),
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'min'}),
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
      KeyBinding(
        action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'mod'}),
        label: 'mod',
        semanticLabel: 'modulo',
      ),
      KeyBinding(
        action: KeyboardAction.character('!'),
        label: '!',
        semanticLabel: 'factorial',
      ),
      _gap,
      KeyBinding(
        action: KeyboardAction.character('→'),
        label: '→',
        semanticLabel: 'right arrow',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('⇒'), label: '⇒'),
          KeyAlternate(action: KeyboardAction.character('⇔'), label: '⇔'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('≠'),
        label: '≠',
        semanticLabel: 'not equal',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('≈'), label: '≈'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('≤'),
        label: '≤',
        semanticLabel: 'less than or equal',
      ),
      KeyBinding(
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
      KeyBinding(action: KeyboardAction.character('°'), label: '°'),
      KeyBinding(
        action: KeyboardAction.character('i'),
        label: 'i',
        semanticLabel: 'imaginary unit i',
      ),
      KeyBinding(action: KeyboardAction.character('['), label: '['),
      KeyBinding(action: KeyboardAction.character(']'), label: ']'),
      _gap,
      KeyBinding(action: KeyboardAction.character('_'), label: '_'),
      KeyBinding(action: KeyboardAction.macro(':='), label: ':='),
      _arrowLeft,
      _arrowRight,
      _enter,
    ],
  ]);

  // ────────────────────────────── Layer 3: abc ───────────────────────────────
  static final KeyboardLayer _abcLayer = KeyboardLayer.rows(MathLayerIds.abc, [
    [
      KeyBinding(
        action: KeyboardAction.character('q'),
        label: 'q',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('w'),
        label: 'w',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('e'),
        label: 'e',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('r'),
        label: 'r',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('4'), label: '4'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('t'),
        label: 't',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('5'), label: '5'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('y'),
        label: 'y',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('6'), label: '6'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('7'), label: '7'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('i'),
        label: 'i',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('8'), label: '8'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('o'),
        label: 'o',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('9'), label: '9'),
        ],
      ),
      KeyBinding(
        action: KeyboardAction.character('p'),
        label: 'p',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('0'), label: '0'),
        ],
      ),
    ],
    [
      RowGap(flex: 0.5),
      KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      KeyBinding(action: KeyboardAction.character('s'), label: 's'),
      KeyBinding(action: KeyboardAction.character('d'), label: 'd'),
      KeyBinding(action: KeyboardAction.character('f'), label: 'f'),
      KeyBinding(action: KeyboardAction.character('g'), label: 'g'),
      KeyBinding(action: KeyboardAction.character('h'), label: 'h'),
      KeyBinding(action: KeyboardAction.character('j'), label: 'j'),
      KeyBinding(action: KeyboardAction.character('k'), label: 'k'),
      KeyBinding(action: KeyboardAction.character('l'), label: 'l'),
      RowGap(flex: 0.5),
    ],
    [
      _shiftWide,
      KeyBinding(action: KeyboardAction.character('z'), label: 'z'),
      KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
      KeyBinding(action: KeyboardAction.character('c'), label: 'c'),
      KeyBinding(action: KeyboardAction.character('v'), label: 'v'),
      KeyBinding(action: KeyboardAction.character('b'), label: 'b'),
      KeyBinding(action: KeyboardAction.character('n'), label: 'n'),
      KeyBinding(action: KeyboardAction.character('m'), label: 'm'),
      _backspaceWide,
    ],
    [
      KeyBinding(action: KeyboardAction.character('('), label: '('),
      KeyBinding(action: KeyboardAction.character(')'), label: ')'),
      KeyBinding(action: KeyboardAction.character(','), label: ','),
      RowSpan(KeyBinding(action: KeyboardAction.space(), label: ''), 2.5),
      KeyBinding(action: KeyboardAction.character('.'), label: '.'),
      _arrowLeft,
      _arrowRight,
      _enterWide,
    ],
  ]);

  // ───────────────────────────── Layer 4: αβγ ────────────────────────────────
  static final KeyboardLayer _greekLayer = KeyboardLayer.rows(
    MathLayerIds.greek,
    [
      [
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
          action: KeyboardAction.character('τ'),
          label: 'τ',
          semanticLabel: 'tau',
        ),
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
          action: KeyboardAction.character('ι'),
          label: 'ι',
          semanticLabel: 'iota',
        ),
        KeyBinding(
          action: KeyboardAction.character('ο'),
          label: 'ο',
          semanticLabel: 'omicron',
        ),
        KeyBinding(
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
        RowGap(flex: 0.5),
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
          action: KeyboardAction.character('η'),
          label: 'η',
          semanticLabel: 'eta',
        ),
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        RowGap(flex: 0.5),
      ],
      [
        _shiftWide,
        KeyBinding(
          action: KeyboardAction.character('ζ'),
          label: 'ζ',
          semanticLabel: 'zeta',
        ),
        KeyBinding(
          action: KeyboardAction.character('χ'),
          label: 'χ',
          semanticLabel: 'chi',
        ),
        KeyBinding(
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
        KeyBinding(
          action: KeyboardAction.character('ν'),
          label: 'ν',
          semanticLabel: 'nu',
        ),
        KeyBinding(
          action: KeyboardAction.character('β'),
          label: 'β',
          semanticLabel: 'beta',
        ),
        KeyBinding(
          action: KeyboardAction.character('μ'),
          label: 'μ',
          semanticLabel: 'mu',
        ),
        KeyBinding(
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
        KeyBinding(action: KeyboardAction.character('('), label: '('),
        KeyBinding(action: KeyboardAction.character(')'), label: ')'),
        KeyBinding(action: KeyboardAction.character(','), label: ','),
        RowSpan(KeyBinding(action: KeyboardAction.space(), label: ''), 2.5),
        KeyBinding(action: KeyboardAction.character('='), label: '='),
        _arrowLeft,
        _arrowRight,
        _enterWide,
      ],
    ],
  );
}
