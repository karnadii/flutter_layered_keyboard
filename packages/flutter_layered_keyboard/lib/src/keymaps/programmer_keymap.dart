import '../models/conditional_layer.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A keymap for writing code, built from four layers.
///
/// - `base`: QWERTY with Shift, `&tog lower` (`123`), `&sl raise` (`SYM`), `&lt`
///   space/raise hold-tap, and `&mo lower`.
/// - `lower`: Numbers with shifted symbol pairs (`1/!`..`0/)`), operators,
///   coding macro sequences (`()`, `{}`, `[]`, `<>`, `=>`), mod-tap `Tab/Ctrl`,
///   and `&trans` fall-throughs to `base`.
/// - `raise`: Vim/editor navigation (`←`, `↓`, `↑`, `→`, `Home`, `PgUp`,
///   `PgDn`, `End`), modifiers, word delete, and `&trans` bottom/side keys.
/// - `adjust`: a conditional layer, on while `lower` and `raise` both are.
abstract final class ProgrammerKeymap {
  /// The name of the QWERTY layer shown first.
  static const String baseLayerName = 'base';

  /// The name of the layer of numbers, operators and snippets.
  static const String lowerLayerName = 'lower';

  /// The name of the layer of navigation, modifiers and brackets.
  static const String raiseLayerName = 'raise';

  /// The name of the layer on while `lower` and `raise` both are.
  static const String adjustLayerName = 'adjust';

  /// The programmer keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Programmer ZMK',
    defaultLayerName: baseLayerName,
    layers: {
      baseLayerName: _base,
      lowerLayerName: _lower,
      raiseLayerName: _raise,
      adjustLayerName: _adjust,
    },
    conditionalLayers: [
      const ConditionalLayer(
        ifLayers: {lowerLayerName, raiseLayerName},
        thenLayer: adjustLayerName,
      ),
    ],
  );

  static final KeyboardLayer _base = KeyboardLayer.rows(baseLayerName, [
    [
      const KeyBinding(
        action: KeyboardAction.character('q'),
        label: 'q',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('w'),
        label: 'w',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('e'),
        label: 'e',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('r'),
        label: 'r',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('4'), label: '4'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('t'),
        label: 't',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('5'), label: '5'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('y'),
        label: 'y',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('6'), label: '6'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('7'), label: '7'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('i'),
        label: 'i',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('8'), label: '8'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('o'),
        label: 'o',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('9'), label: '9'),
        ],
      ),
      const KeyBinding(
        action: KeyboardAction.character('p'),
        label: 'p',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('0'), label: '0'),
        ],
      ),
    ],
    [
      const RowGap(flex: 0.5),
      const KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      const KeyBinding(action: KeyboardAction.character('s'), label: 's'),
      const KeyBinding(action: KeyboardAction.character('d'), label: 'd'),
      const KeyBinding(action: KeyboardAction.character('f'), label: 'f'),
      const KeyBinding(action: KeyboardAction.character('g'), label: 'g'),
      const KeyBinding(action: KeyboardAction.character('h'), label: 'h'),
      const KeyBinding(action: KeyboardAction.character('j'), label: 'j'),
      const KeyBinding(action: KeyboardAction.character('k'), label: 'k'),
      const KeyBinding(action: KeyboardAction.character('l'), label: 'l'),
      const RowGap(flex: 0.5),
    ],
    [
      const RowSpan(KeyBinding.shift(), 1.5),
      const KeyBinding(action: KeyboardAction.character('z'), label: 'z'),
      const KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
      const KeyBinding(action: KeyboardAction.character('c'), label: 'c'),
      const KeyBinding(action: KeyboardAction.character('v'), label: 'v'),
      const KeyBinding(action: KeyboardAction.character('b'), label: 'b'),
      const KeyBinding(action: KeyboardAction.character('n'), label: 'n'),
      const KeyBinding(action: KeyboardAction.character('m'), label: 'm'),
      const RowSpan(KeyBinding.backspace(), 1.5),
    ],
    [
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerToggle(lowerLayerName),
          label: '123',
        ),
        1.5,
      ),
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerSticky(raiseLayerName),
          label: 'SYM',
        ),
        1.2,
      ),
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.space(),
            hold: KeyboardAction.layerMomentary(raiseLayerName),
          ),
          label: '',
          hintLabel: 'NAV',

          role: KeyRole.space,
          semanticLabel: 'Space, hold for navigation layer',
        ),
        3.8,
      ),
      const KeyBinding(
        action: KeyboardAction.character('/'),
        label: '/',
        shiftedLabel: '?',
        shiftedAction: KeyboardAction.character('?'),
        hintLabel: '?',
      ),
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerMomentary(lowerLayerName),
          label: 'LWR',
        ),
        1,
      ),
      const RowSpan(KeyBinding.enter(), 1.5),
    ],
  ]);

  static final KeyboardLayer _lower = KeyboardLayer.rows(lowerLayerName, [
    [
      const KeyBinding(
        action: KeyboardAction.character('1'),
        label: '1',
        shiftedLabel: '!',
        shiftedAction: KeyboardAction.character('!'),
        hintLabel: '!',
      ),
      const KeyBinding(
        action: KeyboardAction.character('2'),
        label: '2',
        shiftedLabel: '@',
        shiftedAction: KeyboardAction.character('@'),
        hintLabel: '@',
      ),
      const KeyBinding(
        action: KeyboardAction.character('3'),
        label: '3',
        shiftedLabel: '#',
        shiftedAction: KeyboardAction.character('#'),
        hintLabel: '#',
      ),
      const KeyBinding(
        action: KeyboardAction.character('4'),
        label: '4',
        shiftedLabel: '\$',
        shiftedAction: KeyboardAction.character('\$'),
        hintLabel: '\$',
      ),
      const KeyBinding(
        action: KeyboardAction.character('5'),
        label: '5',
        shiftedLabel: '%',
        shiftedAction: KeyboardAction.character('%'),
        hintLabel: '%',
      ),
      const KeyBinding(
        action: KeyboardAction.character('6'),
        label: '6',
        shiftedLabel: '^',
        shiftedAction: KeyboardAction.character('^'),
        hintLabel: '^',
      ),
      const KeyBinding(
        action: KeyboardAction.character('7'),
        label: '7',
        shiftedLabel: '&',
        shiftedAction: KeyboardAction.character('&'),
        hintLabel: '&',
      ),
      const KeyBinding(
        action: KeyboardAction.character('8'),
        label: '8',
        shiftedLabel: '*',
        shiftedAction: KeyboardAction.character('*'),
        hintLabel: '*',
      ),
      const KeyBinding(
        action: KeyboardAction.character('9'),
        label: '9',
        shiftedLabel: '(',
        shiftedAction: KeyboardAction.character('('),
        hintLabel: '(',
      ),
      const KeyBinding(
        action: KeyboardAction.character('0'),
        label: '0',
        shiftedLabel: ')',
        shiftedAction: KeyboardAction.character(')'),
        hintLabel: ')',
      ),
    ],
    [
      const KeyBinding(
        action: KeyboardAction.character('-'),
        label: '-',
        shiftedLabel: '_',
        shiftedAction: KeyboardAction.character('_'),
        hintLabel: '_',
      ),
      const KeyBinding(
        action: KeyboardAction.character('='),
        label: '=',
        shiftedLabel: '+',
        shiftedAction: KeyboardAction.character('+'),
        hintLabel: '+',
      ),
      const KeyBinding(
        action: KeyboardAction.character('['),
        label: '[',
        shiftedLabel: '{',
        shiftedAction: KeyboardAction.character('{'),
        hintLabel: '{',
      ),
      const KeyBinding(
        action: KeyboardAction.character(']'),
        label: ']',
        shiftedLabel: '}',
        shiftedAction: KeyboardAction.character('}'),
        hintLabel: '}',
      ),
      const KeyBinding(
        action: KeyboardAction.character('\\'),
        label: '\\',
        shiftedLabel: '|',
        shiftedAction: KeyboardAction.character('|'),
        hintLabel: '|',
      ),
      const KeyBinding(
        action: KeyboardAction.character(';'),
        label: ';',
        shiftedLabel: ':',
        shiftedAction: KeyboardAction.character(':'),
        hintLabel: ':',
      ),
      const KeyBinding(
        action: KeyboardAction.character('\''),
        label: '\'',
        shiftedLabel: '"',
        shiftedAction: KeyboardAction.character('"'),
        hintLabel: '"',
      ),
      const KeyBinding(
        action: KeyboardAction.character('`'),
        label: '`',
        shiftedLabel: '~',
        shiftedAction: KeyboardAction.character('~'),
        hintLabel: '~',
      ),
      const KeyBinding(
        action: KeyboardAction.character(','),
        label: ',',
        shiftedLabel: '<',
        shiftedAction: KeyboardAction.character('<'),
        hintLabel: '<',
      ),
      const KeyBinding(
        action: KeyboardAction.character('.'),
        label: '.',
        shiftedLabel: '>',
        shiftedAction: KeyboardAction.character('>'),
        hintLabel: '>',
      ),
    ],
    [
      const RowSpan(KeyBinding.transparent(), 1.5),
      const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.character('('),
          KeyboardAction.character(')'),
          KeyboardAction.arrowLeft(),
        ]),
        label: '()',
        semanticLabel: 'Parentheses pair',
      ),
      const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.character('{'),
          KeyboardAction.character('}'),
          KeyboardAction.arrowLeft(),
        ]),
        label: '{}',
        semanticLabel: 'Braces pair',
      ),
      const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.character('['),
          KeyboardAction.character(']'),
          KeyboardAction.arrowLeft(),
        ]),
        label: '[]',
        semanticLabel: 'Brackets pair',
      ),
      const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.character('<'),
          KeyboardAction.character('>'),
          KeyboardAction.arrowLeft(),
        ]),
        label: '<>',
        semanticLabel: 'Angle brackets pair',
      ),
      const KeyBinding(action: KeyboardAction.macro('=> '), label: '=>'),
      const KeyBinding(action: KeyboardAction.macro('-> '), label: '->'),
      const KeyBinding(
        action: KeyboardAction.holdTap(
          tap: KeyboardAction.tab(),
          hold: KeyboardAction.modifier(ModifierType.ctrl),
        ),
        label: '⇥',
        hintLabel: 'Ctrl',
        role: KeyRole.action,
        semanticLabel: 'Tab, hold for Control',
      ),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
    [
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerToggle(lowerLayerName),
          label: '123',
        ),
        1.5,
      ),
      const RowSpan(KeyBinding.transparent(), 1.2),
      const RowSpan(KeyBinding.transparent(), 3.8),
      const KeyBinding.transparent(),
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerMomentary(raiseLayerName),
          label: 'RSE',
        ),
        1,
      ),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
  ]);

  static final KeyboardLayer _raise = KeyboardLayer.rows(raiseLayerName, [
    [
      const KeyBinding(action: KeyboardAction.home(), label: 'Home'),
      const KeyBinding(action: KeyboardAction.pageDown(), label: 'PgDn'),
      const KeyBinding(action: KeyboardAction.pageUp(), label: 'PgUp'),
      const KeyBinding(action: KeyboardAction.end(), label: 'End'),
      const KeyBinding(action: KeyboardAction.character('~'), label: '~'),
      const KeyBinding(action: KeyboardAction.character('&'), label: '&'),
      const KeyBinding(action: KeyboardAction.character('|'), label: '|'),
      const KeyBinding(action: KeyboardAction.character('^'), label: '^'),
      const KeyBinding(action: KeyboardAction.selectAll(), label: 'All'),
      const KeyBinding(action: KeyboardAction.deleteWord(), label: '⌫W'),
    ],
    [
      const KeyBinding(
        action: KeyboardAction.modifier(ModifierType.ctrl),
        label: 'Ctrl',
      ),
      const KeyBinding(
        action: KeyboardAction.modifier(ModifierType.alt),
        label: 'Alt',
      ),
      const KeyBinding(
        action: KeyboardAction.modifier(ModifierType.meta),
        label: 'Cmd',
      ),
      const KeyBinding(action: KeyboardAction.macro('const '), label: 'const'),
      const KeyBinding(action: KeyboardAction.macro('final '), label: 'final'),
      const KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
      const KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
      const KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
      const KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
      const KeyBinding(action: KeyboardAction.character('_'), label: '_'),
    ],
    [
      const RowSpan(KeyBinding.transparent(), 1.5),
      const KeyBinding(action: KeyboardAction.character('!'), label: '!'),
      const KeyBinding(action: KeyboardAction.character('@'), label: '@'),
      const KeyBinding(action: KeyboardAction.character('#'), label: '#'),
      const KeyBinding(action: KeyboardAction.character('\$'), label: '\$'),
      const KeyBinding(action: KeyboardAction.character('%'), label: '%'),
      const KeyBinding(action: KeyboardAction.character(':'), label: ':'),
      const KeyBinding(action: KeyboardAction.character(';'), label: ';'),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
    [
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerMomentary(lowerLayerName),
          label: 'LWR',
        ),
        1.5,
      ),
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerToggle(raiseLayerName),
          label: 'SYM',
        ),
        1.2,
      ),
      const RowSpan(KeyBinding.transparent(), 3.8),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
  ]);

  static final KeyboardLayer _adjust = KeyboardLayer.rows(adjustLayerName, [
    [
      const KeyBinding(action: KeyboardAction.macro('return '), label: 'ret'),
      const KeyBinding(action: KeyboardAction.macro('async '), label: 'async'),
      const KeyBinding(action: KeyboardAction.macro('await '), label: 'await'),
      const KeyBinding(action: KeyboardAction.macro('switch '), label: 'sw'),
      const KeyBinding(action: KeyboardAction.macro('class '), label: 'cls'),
      const KeyBinding(action: KeyboardAction.macro('void '), label: 'void'),
      const KeyBinding(action: KeyboardAction.macro('String '), label: 'Str'),
      const KeyBinding(action: KeyboardAction.macro('bool '), label: 'bool'),
      const KeyBinding(action: KeyboardAction.macro('int '), label: 'int'),
      const KeyBinding(action: KeyboardAction.macro('double '), label: 'dbl'),
    ],
    [
      const KeyBinding(
        action: KeyboardAction.macro('if () {\n  \n}'),
        label: 'if{}',
      ),
      const KeyBinding(
        action: KeyboardAction.macro('for () {\n  \n}'),
        label: 'for{}',
      ),
      const KeyBinding(action: KeyboardAction.macro('() => '), label: '()=>'),
      const KeyBinding(
        action: KeyboardAction.macro('// TODO: '),
        label: 'TODO',
      ),
      const KeyBinding(action: KeyboardAction.macro('=== '), label: '==='),
      const KeyBinding(action: KeyboardAction.macro('!== '), label: '!=='),
      const KeyBinding(action: KeyboardAction.macro('?? '), label: '??'),
      const KeyBinding(action: KeyboardAction.macro('?.'), label: '?.'),
      const KeyBinding(action: KeyboardAction.macro('...'), label: '...'),
      const KeyBinding(action: KeyboardAction.clear(), label: 'CLR'),
    ],
    [
      const RowSpan(KeyBinding.transparent(), 1.5),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
    [
      const RowSpan(
        KeyBinding(
          action: KeyboardAction.layerTo(baseLayerName),
          label: 'BASE',
        ),
        1.5,
      ),
      const RowSpan(KeyBinding.transparent(), 1.2),
      const RowSpan(KeyBinding.transparent(), 3.8),
      const KeyBinding.transparent(),
      const KeyBinding.transparent(),
      const RowSpan(KeyBinding.transparent(), 1.5),
    ],
  ]);
}
