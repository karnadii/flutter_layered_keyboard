import '../models/conditional_layer.dart';
import '../models/key_alternate.dart';
import '../models/key_definition.dart';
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
  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Programmer ZMK',
    defaultLayerName: baseLayerName,
    layers: {
      baseLayerName: _base,
      lowerLayerName: _lower,
      raiseLayerName: _raise,
      adjustLayerName: _adjust,
    },
    conditionalLayers: [
      ConditionalLayer(
        ifLayers: {lowerLayerName, raiseLayerName},
        thenLayer: adjustLayerName,
      ),
    ],
  );

  static const KeyboardLayer _base = KeyboardLayer(
    name: baseLayerName,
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
        KeyDefinition.spacer(flex: 0.5),
        KeyDefinition(action: KeyboardAction.character('a'), label: 'a'),
        KeyDefinition(action: KeyboardAction.character('s'), label: 's'),
        KeyDefinition(action: KeyboardAction.character('d'), label: 'd'),
        KeyDefinition(action: KeyboardAction.character('f'), label: 'f'),
        KeyDefinition(action: KeyboardAction.character('g'), label: 'g'),
        KeyDefinition(action: KeyboardAction.character('h'), label: 'h'),
        KeyDefinition(action: KeyboardAction.character('j'), label: 'j'),
        KeyDefinition(action: KeyboardAction.character('k'), label: 'k'),
        KeyDefinition(action: KeyboardAction.character('l'), label: 'l'),
        KeyDefinition.spacer(flex: 0.5),
      ],
      [
        KeyDefinition.shift(),
        KeyDefinition(action: KeyboardAction.character('z'), label: 'z'),
        KeyDefinition(action: KeyboardAction.character('x'), label: 'x'),
        KeyDefinition(action: KeyboardAction.character('c'), label: 'c'),
        KeyDefinition(action: KeyboardAction.character('v'), label: 'v'),
        KeyDefinition(action: KeyboardAction.character('b'), label: 'b'),
        KeyDefinition(action: KeyboardAction.character('n'), label: 'n'),
        KeyDefinition(action: KeyboardAction.character('m'), label: 'm'),
        KeyDefinition.backspace(),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerToggle(lowerLayerName),
          label: '123',
          flex: 1.5,
        ),
        KeyDefinition(
          action: KeyboardAction.layerSticky(raiseLayerName),
          label: 'SYM',
          flex: 1.2,
        ),
        KeyDefinition(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.space(),
            hold: KeyboardAction.layerMomentary(raiseLayerName),
          ),
          label: '',
          hintLabel: 'NAV',
          flex: 3.8,
          role: KeyRole.space,
          semanticLabel: 'Space, hold for navigation layer',
        ),
        KeyDefinition(
          action: KeyboardAction.character('/'),
          label: '/',
          shiftedLabel: '?',
          shiftedAction: KeyboardAction.character('?'),
          hintLabel: '?',
        ),
        KeyDefinition(
          action: KeyboardAction.layerMomentary(lowerLayerName),
          label: 'LWR',
          flex: 1.0,
        ),
        KeyDefinition.enter(),
      ],
    ],
  );

  static const KeyboardLayer _lower = KeyboardLayer(
    name: lowerLayerName,
    rows: [
      [
        KeyDefinition(
          action: KeyboardAction.character('1'),
          label: '1',
          shiftedLabel: '!',
          shiftedAction: KeyboardAction.character('!'),
          hintLabel: '!',
        ),
        KeyDefinition(
          action: KeyboardAction.character('2'),
          label: '2',
          shiftedLabel: '@',
          shiftedAction: KeyboardAction.character('@'),
          hintLabel: '@',
        ),
        KeyDefinition(
          action: KeyboardAction.character('3'),
          label: '3',
          shiftedLabel: '#',
          shiftedAction: KeyboardAction.character('#'),
          hintLabel: '#',
        ),
        KeyDefinition(
          action: KeyboardAction.character('4'),
          label: '4',
          shiftedLabel: '\$',
          shiftedAction: KeyboardAction.character('\$'),
          hintLabel: '\$',
        ),
        KeyDefinition(
          action: KeyboardAction.character('5'),
          label: '5',
          shiftedLabel: '%',
          shiftedAction: KeyboardAction.character('%'),
          hintLabel: '%',
        ),
        KeyDefinition(
          action: KeyboardAction.character('6'),
          label: '6',
          shiftedLabel: '^',
          shiftedAction: KeyboardAction.character('^'),
          hintLabel: '^',
        ),
        KeyDefinition(
          action: KeyboardAction.character('7'),
          label: '7',
          shiftedLabel: '&',
          shiftedAction: KeyboardAction.character('&'),
          hintLabel: '&',
        ),
        KeyDefinition(
          action: KeyboardAction.character('8'),
          label: '8',
          shiftedLabel: '*',
          shiftedAction: KeyboardAction.character('*'),
          hintLabel: '*',
        ),
        KeyDefinition(
          action: KeyboardAction.character('9'),
          label: '9',
          shiftedLabel: '(',
          shiftedAction: KeyboardAction.character('('),
          hintLabel: '(',
        ),
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          shiftedLabel: ')',
          shiftedAction: KeyboardAction.character(')'),
          hintLabel: ')',
        ),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.character('-'),
          label: '-',
          shiftedLabel: '_',
          shiftedAction: KeyboardAction.character('_'),
          hintLabel: '_',
        ),
        KeyDefinition(
          action: KeyboardAction.character('='),
          label: '=',
          shiftedLabel: '+',
          shiftedAction: KeyboardAction.character('+'),
          hintLabel: '+',
        ),
        KeyDefinition(
          action: KeyboardAction.character('['),
          label: '[',
          shiftedLabel: '{',
          shiftedAction: KeyboardAction.character('{'),
          hintLabel: '{',
        ),
        KeyDefinition(
          action: KeyboardAction.character(']'),
          label: ']',
          shiftedLabel: '}',
          shiftedAction: KeyboardAction.character('}'),
          hintLabel: '}',
        ),
        KeyDefinition(
          action: KeyboardAction.character('\\'),
          label: '\\',
          shiftedLabel: '|',
          shiftedAction: KeyboardAction.character('|'),
          hintLabel: '|',
        ),
        KeyDefinition(
          action: KeyboardAction.character(';'),
          label: ';',
          shiftedLabel: ':',
          shiftedAction: KeyboardAction.character(':'),
          hintLabel: ':',
        ),
        KeyDefinition(
          action: KeyboardAction.character('\''),
          label: '\'',
          shiftedLabel: '"',
          shiftedAction: KeyboardAction.character('"'),
          hintLabel: '"',
        ),
        KeyDefinition(
          action: KeyboardAction.character('`'),
          label: '`',
          shiftedLabel: '~',
          shiftedAction: KeyboardAction.character('~'),
          hintLabel: '~',
        ),
        KeyDefinition(
          action: KeyboardAction.character(','),
          label: ',',
          shiftedLabel: '<',
          shiftedAction: KeyboardAction.character('<'),
          hintLabel: '<',
        ),
        KeyDefinition(
          action: KeyboardAction.character('.'),
          label: '.',
          shiftedLabel: '>',
          shiftedAction: KeyboardAction.character('>'),
          hintLabel: '>',
        ),
      ],
      [
        KeyDefinition.transparent(flex: 1.5),
        KeyDefinition(
          action: KeyboardAction.macroSequence([
            KeyboardAction.character('('),
            KeyboardAction.character(')'),
            KeyboardAction.arrowLeft(),
          ]),
          label: '()',
          semanticLabel: 'Parentheses pair',
        ),
        KeyDefinition(
          action: KeyboardAction.macroSequence([
            KeyboardAction.character('{'),
            KeyboardAction.character('}'),
            KeyboardAction.arrowLeft(),
          ]),
          label: '{}',
          semanticLabel: 'Braces pair',
        ),
        KeyDefinition(
          action: KeyboardAction.macroSequence([
            KeyboardAction.character('['),
            KeyboardAction.character(']'),
            KeyboardAction.arrowLeft(),
          ]),
          label: '[]',
          semanticLabel: 'Brackets pair',
        ),
        KeyDefinition(
          action: KeyboardAction.macroSequence([
            KeyboardAction.character('<'),
            KeyboardAction.character('>'),
            KeyboardAction.arrowLeft(),
          ]),
          label: '<>',
          semanticLabel: 'Angle brackets pair',
        ),
        KeyDefinition(action: KeyboardAction.macro('=> '), label: '=>'),
        KeyDefinition(action: KeyboardAction.macro('-> '), label: '->'),
        KeyDefinition(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.tab(),
            hold: KeyboardAction.modifier(ModifierType.ctrl),
          ),
          label: '⇥',
          hintLabel: 'Ctrl',
          role: KeyRole.action,
          semanticLabel: 'Tab, hold for Control',
        ),
        KeyDefinition.transparent(flex: 1.5),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerToggle(lowerLayerName),
          label: '123',
          flex: 1.5,
        ),
        KeyDefinition.transparent(flex: 1.2),
        KeyDefinition.transparent(flex: 3.8),
        KeyDefinition.transparent(),
        KeyDefinition(
          action: KeyboardAction.layerMomentary(raiseLayerName),
          label: 'RSE',
          flex: 1.0,
        ),
        KeyDefinition.transparent(flex: 1.5),
      ],
    ],
  );

  static const KeyboardLayer _raise = KeyboardLayer(
    name: raiseLayerName,
    rows: [
      [
        KeyDefinition(action: KeyboardAction.home(), label: 'Home'),
        KeyDefinition(action: KeyboardAction.pageDown(), label: 'PgDn'),
        KeyDefinition(action: KeyboardAction.pageUp(), label: 'PgUp'),
        KeyDefinition(action: KeyboardAction.end(), label: 'End'),
        KeyDefinition(action: KeyboardAction.character('~'), label: '~'),
        KeyDefinition(action: KeyboardAction.character('&'), label: '&'),
        KeyDefinition(action: KeyboardAction.character('|'), label: '|'),
        KeyDefinition(action: KeyboardAction.character('^'), label: '^'),
        KeyDefinition(action: KeyboardAction.selectAll(), label: 'All'),
        KeyDefinition(action: KeyboardAction.deleteWord(), label: '⌫W'),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.modifier(ModifierType.ctrl),
          label: 'Ctrl',
        ),
        KeyDefinition(
          action: KeyboardAction.modifier(ModifierType.alt),
          label: 'Alt',
        ),
        KeyDefinition(
          action: KeyboardAction.modifier(ModifierType.meta),
          label: 'Cmd',
        ),
        KeyDefinition(action: KeyboardAction.macro('const '), label: 'const'),
        KeyDefinition(action: KeyboardAction.macro('final '), label: 'final'),
        KeyDefinition(action: KeyboardAction.arrowLeft(), label: '←'),
        KeyDefinition(action: KeyboardAction.arrowDown(), label: '↓'),
        KeyDefinition(action: KeyboardAction.arrowUp(), label: '↑'),
        KeyDefinition(action: KeyboardAction.arrowRight(), label: '→'),
        KeyDefinition(action: KeyboardAction.character('_'), label: '_'),
      ],
      [
        KeyDefinition.transparent(flex: 1.5),
        KeyDefinition(action: KeyboardAction.character('!'), label: '!'),
        KeyDefinition(action: KeyboardAction.character('@'), label: '@'),
        KeyDefinition(action: KeyboardAction.character('#'), label: '#'),
        KeyDefinition(action: KeyboardAction.character('\$'), label: '\$'),
        KeyDefinition(action: KeyboardAction.character('%'), label: '%'),
        KeyDefinition(action: KeyboardAction.character(':'), label: ':'),
        KeyDefinition(action: KeyboardAction.character(';'), label: ';'),
        KeyDefinition.transparent(flex: 1.5),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerMomentary(lowerLayerName),
          label: 'LWR',
          flex: 1.5,
        ),
        KeyDefinition(
          action: KeyboardAction.layerToggle(raiseLayerName),
          label: 'SYM',
          flex: 1.2,
        ),
        KeyDefinition.transparent(flex: 3.8),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(flex: 1.5),
      ],
    ],
  );

  static const KeyboardLayer _adjust = KeyboardLayer(
    name: adjustLayerName,
    rows: [
      [
        KeyDefinition(action: KeyboardAction.macro('return '), label: 'ret'),
        KeyDefinition(action: KeyboardAction.macro('async '), label: 'async'),
        KeyDefinition(action: KeyboardAction.macro('await '), label: 'await'),
        KeyDefinition(action: KeyboardAction.macro('switch '), label: 'sw'),
        KeyDefinition(action: KeyboardAction.macro('class '), label: 'cls'),
        KeyDefinition(action: KeyboardAction.macro('void '), label: 'void'),
        KeyDefinition(action: KeyboardAction.macro('String '), label: 'Str'),
        KeyDefinition(action: KeyboardAction.macro('bool '), label: 'bool'),
        KeyDefinition(action: KeyboardAction.macro('int '), label: 'int'),
        KeyDefinition(action: KeyboardAction.macro('double '), label: 'dbl'),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.macro('if () {\n  \n}'),
          label: 'if{}',
        ),
        KeyDefinition(
          action: KeyboardAction.macro('for () {\n  \n}'),
          label: 'for{}',
        ),
        KeyDefinition(action: KeyboardAction.macro('() => '), label: '()=>'),
        KeyDefinition(action: KeyboardAction.macro('// TODO: '), label: 'TODO'),
        KeyDefinition(action: KeyboardAction.macro('=== '), label: '==='),
        KeyDefinition(action: KeyboardAction.macro('!== '), label: '!=='),
        KeyDefinition(action: KeyboardAction.macro('?? '), label: '??'),
        KeyDefinition(action: KeyboardAction.macro('?.'), label: '?.'),
        KeyDefinition(action: KeyboardAction.macro('...'), label: '...'),
        KeyDefinition(action: KeyboardAction.clear(), label: 'CLR'),
      ],
      [
        KeyDefinition.transparent(flex: 1.5),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(flex: 1.5),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerTo(baseLayerName),
          label: 'BASE',
          flex: 1.5,
        ),
        KeyDefinition.transparent(flex: 1.2),
        KeyDefinition.transparent(flex: 3.8),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(),
        KeyDefinition.transparent(flex: 1.5),
      ],
    ],
  );
}
