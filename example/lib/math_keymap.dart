import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Layer names for [MathKeymap].
abstract final class MathLayerIds {
  static const String numbers = '123';
  static const String functions = 'fx';
  static const String abc = 'abc';
}

/// Sensor ids for [MathKeymap]: the trackpoint that moves the cursor and
/// the radial menu of quick functions.
abstract final class MathSensorIds {
  static const String trackpoint = 'mathTrackpoint';
  static const String functions = 'mathFunctions';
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

/// A math keymap for graphing calculators: one home layout of numbers,
/// operators and templates, and two layers reached from its bottom row.
///
/// The `fx` key switches to functions (trig, logs, calculus, relations)
/// and `ABC` to letters; both layers carry a `123` key back home. Greek
/// letters are long-press alternates on the Latin keys they sound like,
/// with the lowercase glyph drawn as the key's corner hint.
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

  static const KeyBinding _ansKey = KeyBinding(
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
  );

  /// The eight functions a graphing expression reaches for most, in arc
  /// order: the menu's cap, so the fx layer keeps the long tail.
  static const _quickFunctions = RadialMenuBinding([
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'sin'}),
      label: 'sin',
      semanticLabel: 'sine',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'cos'}),
      label: 'cos',
      semanticLabel: 'cosine',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'tan'}),
      label: 'tan',
      semanticLabel: 'tangent',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'ln'}),
      label: 'ln',
      semanticLabel: 'natural log',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.fn, data: {'name': 'log'}),
      label: 'log',
      semanticLabel: 'logarithm',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.sqrt),
      label: '√',
      semanticLabel: 'square root',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.integral),
      label: '∫',
      semanticLabel: 'integral',
    ),
    RadialMenuItem(
      action: KeyboardAction.custom(MathActionIds.sum),
      label: '∑',
      semanticLabel: 'summation',
    ),
  ]);

  /// The same sensors on every layer, floating between keys so they
  /// take no space of their own: push the trackpoint to move the
  /// cursor, drag from `ƒ` for a quick function.
  static const _sensorBindings = <String, SensorBinding>{
    MathSensorIds.trackpoint: DirectionBinding.arrows(),
    MathSensorIds.functions: _quickFunctions,
  };

  static const KeyBinding _toFunctions = KeyBinding(
    action: KeyboardAction.layerTo(MathLayerIds.functions),
    label: 'fx',
    role: KeyRole.layer,
    semanticLabel: 'Functions layer',
  );

  static const KeyBinding _toAbc = KeyBinding(
    action: KeyboardAction.layerTo(MathLayerIds.abc),
    label: 'ABC',
    role: KeyRole.layer,
    semanticLabel: 'Letters layer',
  );

  static const KeyBinding _toNumbers = KeyBinding(
    action: KeyboardAction.layerTo(MathLayerIds.numbers),
    label: '123',
    role: KeyRole.layer,
    semanticLabel: 'Numbers layer',
  );

  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Math',
    defaultLayerName: MathLayerIds.numbers,
    layers: {
      MathLayerIds.numbers: _numbersLayer,
      MathLayerIds.functions: _functionsLayer,
      MathLayerIds.abc: _abcLayer,
    },
    sensors: {
      MathSensorIds.trackpoint: PointingStickSensor(
        semanticLabel: 'Trackpoint: push to move the cursor',
      ),
      MathSensorIds.functions: RadialMenuSensor(
        label: 'ƒ',
        semanticLabel: 'Quick functions',
      ),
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
      sensors: defaultKeymap.sensors,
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
              action: KeyboardAction.character('°'),
              label: '°',
              semanticLabel: 'degrees',
            ),
          ],
        ),
        KeyBinding(
          action: KeyboardAction.character('θ'),
          label: 'θ',
          semanticLabel: 'theta',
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
          action: KeyboardAction.character('<'),
          label: '<',
          semanticLabel: 'less than',
        ),
        KeyBinding(
          action: KeyboardAction.character('>'),
          label: '>',
          semanticLabel: 'greater than',
        ),
        KeyBinding(
          action: KeyboardAction.character('≤'),
          label: '≤',
          semanticLabel: 'less than or equal',
        ),
        KeyBinding(
          action: KeyboardAction.character('≥'),
          label: '≥',
          semanticLabel: 'greater than or equal',
        ),
        _gap,
        KeyBinding(
          action: KeyboardAction.character('≠'),
          label: '≠',
          semanticLabel: 'not equal',
        ),
        KeyBinding(
          action: KeyboardAction.character('!'),
          label: '!',
          semanticLabel: 'factorial',
        ),
        KeyBinding(
          action: KeyboardAction.character('∞'),
          label: '∞',
          semanticLabel: 'infinity',
        ),
        KeyBinding(
          action: KeyboardAction.character('e'),
          label: 'e',
          semanticLabel: 'Euler constant e',
        ),
      ],
      [
        _toFunctions,
        _toAbc,
        KeyBinding(
          action: KeyboardAction.character('0'),
          label: '0',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.macro('00'),
              label: '00',
              semanticLabel: 'double zero',
            ),
            KeyAlternate(
              action: KeyboardAction.macro('000'),
              label: '000',
              semanticLabel: 'triple zero',
            ),
          ],
        ),
        KeyBinding(action: KeyboardAction.character('.'), label: '.'),
        _gap,
        _ansKey,
        KeyBinding(action: KeyboardAction.character('%'), label: '%'),
        _enter,
      ],
    ],
    sensorBindings: _sensorBindings,
    // Both sensors sit on corners four keys share, like a ThinkPad
    // stick between G H V B: the radial button on the upper corner,
    // the trackpoint on the lower one.
    floatingRegions: const [
      FloatingRegion(
        MathSensorIds.functions,
        between: [
          KeyId('auto:0:2'),
          KeyId('auto:0:3'),
          KeyId('auto:1:2'),
          KeyId('auto:1:3'),
        ],
        size: 0.65,
      ),
      FloatingRegion(
        MathSensorIds.trackpoint,
        between: [
          KeyId('auto:1:2'),
          KeyId('auto:1:3'),
          KeyId('auto:2:2'),
          KeyId('auto:2:3'),
        ],
        size: 0.65,
      ),
    ],
  );

  // ────────────────────────────── Layer 2: f(x) ──────────────────────────────
  static final KeyboardLayer _functionsLayer = KeyboardLayer.rows(
    MathLayerIds.functions,
    [
      [
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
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
        ),
      ],
      [
        KeyBinding(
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
        KeyBinding(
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
        KeyBinding(
          action: KeyboardAction.custom(
            MathActionIds.fn,
            data: {'name': 'mod'},
          ),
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
        KeyBinding(action: KeyboardAction.character('ℝ'), label: 'ℝ'),
        KeyBinding(action: KeyboardAction.character('ℤ'), label: 'ℤ'),
        _gap,
        KeyBinding(action: KeyboardAction.character('ℕ'), label: 'ℕ'),
        KeyBinding(action: KeyboardAction.character('∧'), label: '∧'),
        KeyBinding(action: KeyboardAction.character('∨'), label: '∨'),
        KeyBinding(action: KeyboardAction.character('⇔'), label: '⇔'),
      ],
      [
        _toNumbers,
        _toAbc,
        KeyBinding(
          action: KeyboardAction.character("'"),
          label: "'",
          semanticLabel: 'prime, derivative notation',
        ),
        _ansKey,
        KeyBinding(action: KeyboardAction.character(','), label: ','),
        _gap,
        KeyBinding(action: KeyboardAction.character('_'), label: '_'),
        KeyBinding(
          action: KeyboardAction.macro('f(x)='),
          label: 'f(x)',
          semanticLabel: 'function definition',
        ),
        _enter,
      ],
    ],
    sensorBindings: _sensorBindings,
    // Both sensors sit on corners four keys share, like a ThinkPad
    // stick between G H V B: the radial button on the upper corner,
    // the trackpoint on the lower one.
    floatingRegions: const [
      FloatingRegion(
        MathSensorIds.functions,
        between: [
          KeyId('auto:0:2'),
          KeyId('auto:0:3'),
          KeyId('auto:1:2'),
          KeyId('auto:1:3'),
        ],
        size: 0.65,
      ),
      FloatingRegion(
        MathSensorIds.trackpoint,
        between: [
          KeyId('auto:1:2'),
          KeyId('auto:1:3'),
          KeyId('auto:2:2'),
          KeyId('auto:2:3'),
        ],
        size: 0.65,
      ),
    ],
  );

  // ────────────────────────────── Layer 3: abc ───────────────────────────────

  // Greek letters are alternates on the Latin keys they sound like; the
  // lowercase glyph is the key's corner hint. No fourth layout is needed.
  static const _greekForLetter = <String, (String, String)>{
    'a': ('α', 'alpha'),
    'b': ('β', 'beta'),
    'd': ('δ', 'delta'),
    'e': ('ε', 'epsilon'),
    'f': ('φ', 'phi'),
    'g': ('γ', 'gamma'),
    'h': ('η', 'eta'),
    'i': ('ι', 'iota'),
    'k': ('κ', 'kappa'),
    'l': ('λ', 'lambda'),
    'm': ('μ', 'mu'),
    'n': ('ν', 'nu'),
    'o': ('ο', 'omicron'),
    'p': ('π', 'pi'),
    'r': ('ρ', 'rho'),
    's': ('σ', 'sigma'),
    't': ('τ', 'tau'),
    'u': ('υ', 'upsilon'),
    'w': ('ω', 'omega'),
    'x': ('ξ', 'xi'),
    'y': ('ψ', 'psi'),
    'z': ('ζ', 'zeta'),
  };

  // Capitals come from Shift, never from alternates: a shifted letter
  // key (or a shifted Greek alternate) capitalizes as it types.
  static KeyBinding _abcLetter(String letter) {
    final greek = _greekForLetter[letter];
    return KeyBinding(
      action: KeyboardAction.character(letter),
      label: letter,
      hintLabel: greek?.$1,
      alternates: [
        if (greek != null)
          KeyAlternate(
            action: KeyboardAction.character(greek.$1),
            label: greek.$1,
            semanticLabel: greek.$2,
          ),
        if (letter == 's')
          KeyAlternate(
            action: KeyboardAction.character('ς'),
            label: 'ς',
            semanticLabel: 'final sigma',
          ),
        if (letter == 'x')
          KeyAlternate(
            action: KeyboardAction.character('χ'),
            label: 'χ',
            semanticLabel: 'chi',
          ),
      ],
    );
  }

  static KeyBinding _numberKey(String digit) => KeyBinding(
    action: KeyboardAction.character(digit),
    label: digit,
    alternates: digit == '0'
        ? [
            KeyAlternate(
              action: KeyboardAction.macro('00'),
              label: '00',
              semanticLabel: 'double zero',
            ),
            KeyAlternate(
              action: KeyboardAction.macro('000'),
              label: '000',
              semanticLabel: 'triple zero',
            ),
          ]
        : const [],
  );

  static final KeyboardLayer _abcLayer = KeyboardLayer.rows(
    MathLayerIds.abc,
    [
      [for (final digit in '1234567890'.split('')) _numberKey(digit)],
      [for (final letter in 'qwertyuiop'.split('')) _abcLetter(letter)],
      [
        const RowGap(flex: 0.5),
        for (final letter in 'asdfghjkl'.split('')) _abcLetter(letter),
        const RowGap(flex: 0.5),
      ],
      [
        _shiftWide,
        for (final letter in 'zxcvbnm'.split('')) _abcLetter(letter),
        _backspaceWide,
      ],
      [
        _toNumbers,
        _toFunctions,
        KeyBinding(action: KeyboardAction.character('('), label: '('),
        KeyBinding(action: KeyboardAction.character(')'), label: ')'),
        RowSpan(KeyBinding(action: KeyboardAction.space(), label: ''), 4),
        _enterWide,
      ],
    ],
    sensorBindings: _sensorBindings,
    // FGCV and GHVB corners, as in the pointing stick example: the
    // radial button on FGCV, the trackpoint on GHVB.
    floatingRegions: const [
      FloatingRegion(
        MathSensorIds.functions,
        between: [
          KeyId('auto:2:4'),
          KeyId('auto:2:5'),
          KeyId('auto:3:3'),
          KeyId('auto:3:4'),
        ],
        size: 0.65,
      ),
      FloatingRegion(
        MathSensorIds.trackpoint,
        between: [
          KeyId('auto:2:5'),
          KeyId('auto:2:6'),
          KeyId('auto:3:4'),
          KeyId('auto:3:5'),
        ],
        size: 0.65,
      ),
    ],
  );
}
