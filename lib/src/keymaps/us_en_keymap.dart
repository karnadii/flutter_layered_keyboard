import '../icons/keyboard_icons.dart';
import '../models/key_alternate.dart';
import '../models/key_definition.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// A US English phone layout with `default`, `symbols`, `symbolsAlt` and
/// `numbers` layers.
abstract final class UsEnKeymap {
  /// The default US English keyboard keymap.
  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'English (US)',
    defaultLayerName: 'default',
    layers: {
      'default': _defaultLayer,
      'symbols': _symbolsLayer,
      'symbolsAlt': _symbolsAltLayer,
      'numbers': _numbersLayer,
    },
  );

  static const KeyboardLayer _defaultLayer = KeyboardLayer(
    name: 'default',
    rows: [
      _letterRowTopDefault,
      _letterRowHome,
      _letterRowBottom,
      _standardBottomRow,
    ],
  );

  static const KeyboardLayer _symbolsLayer = KeyboardLayer(
    name: 'symbols',
    rows: [
      _numberRow,
      [
        KeyDefinition(action: KeyboardAction.character('@'), label: '@'),
        KeyDefinition(
          action: KeyboardAction.character('#'),
          label: '#',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('№'), label: '№'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('\$'),
          label: '\$',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('¢'), label: '¢'),
            KeyAlternate(action: KeyboardAction.character('£'), label: '£'),
            KeyAlternate(action: KeyboardAction.character('€'), label: '€'),
            KeyAlternate(action: KeyboardAction.character('¥'), label: '¥'),
            KeyAlternate(action: KeyboardAction.character('₱'), label: '₱'),
          ],
        ),
        KeyDefinition(action: KeyboardAction.character('%'), label: '%'),
        KeyDefinition(
          action: KeyboardAction.character('&'),
          label: '&',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('§'), label: '§'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('-'),
          label: '-',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('_'), label: '_'),
            KeyAlternate(action: KeyboardAction.character('–'), label: '–'),
            KeyAlternate(action: KeyboardAction.character('—'), label: '—'),
            KeyAlternate(action: KeyboardAction.character('·'), label: '·'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('+'),
          label: '+',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('±'), label: '±'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('('),
          label: '(',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('['), label: '['),
            KeyAlternate(action: KeyboardAction.character('{'), label: '{'),
            KeyAlternate(action: KeyboardAction.character('<'), label: '<'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character(')'),
          label: ')',
          alternates: [
            KeyAlternate(action: KeyboardAction.character(']'), label: ']'),
            KeyAlternate(action: KeyboardAction.character('}'), label: '}'),
            KeyAlternate(action: KeyboardAction.character('>'), label: '>'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('/'),
          label: '/',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('\\'), label: '\\'),
          ],
        ),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerTo('symbolsAlt'),
          label: '=\\<',
          flex: 1.5,
        ),
        KeyDefinition(
          action: KeyboardAction.character('*'),
          label: '*',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('†'), label: '†'),
            KeyAlternate(action: KeyboardAction.character('‡'), label: '‡'),
            KeyAlternate(action: KeyboardAction.character('★'), label: '★'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('"'),
          label: '"',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('«'), label: '«'),
            KeyAlternate(action: KeyboardAction.character('»'), label: '»'),
            KeyAlternate(action: KeyboardAction.character('„'), label: '„'),
            KeyAlternate(action: KeyboardAction.character('“'), label: '“'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('\''),
          label: '\'',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('‹'), label: '‹'),
            KeyAlternate(action: KeyboardAction.character('›'), label: '›'),
            KeyAlternate(action: KeyboardAction.character('‘'), label: '‘'),
            KeyAlternate(action: KeyboardAction.character('’'), label: '’'),
          ],
        ),
        KeyDefinition(action: KeyboardAction.character(':'), label: ':'),
        KeyDefinition(action: KeyboardAction.character(';'), label: ';'),
        KeyDefinition(
          action: KeyboardAction.character('!'),
          label: '!',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('¡'), label: '¡'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.character('?'),
          label: '?',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('¿'), label: '¿'),
          ],
        ),
        KeyDefinition.backspace(),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerTo('default'),
          label: 'ABC',
          flex: 1.5,
        ),
        KeyDefinition(
          action: KeyboardAction.character(','),
          label: ',',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
            KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.layerTo('numbers'),
          label: '123',
          flex: 1.2,
        ),
        KeyDefinition.space(flex: 3.8),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition.enter(),
      ],
    ],
  );

  static const KeyboardLayer _symbolsAltLayer = KeyboardLayer(
    name: 'symbolsAlt',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('~'), label: '~'),
        KeyDefinition(action: KeyboardAction.character('`'), label: '`'),
        KeyDefinition(action: KeyboardAction.character('|'), label: '|'),
        KeyDefinition(action: KeyboardAction.character('•'), label: '•'),
        KeyDefinition(action: KeyboardAction.character('√'), label: '√'),
        KeyDefinition(action: KeyboardAction.character('π'), label: 'π'),
        KeyDefinition(action: KeyboardAction.character('÷'), label: '÷'),
        KeyDefinition(action: KeyboardAction.character('×'), label: '×'),
        KeyDefinition(action: KeyboardAction.character('¶'), label: '¶'),
        KeyDefinition(action: KeyboardAction.character('Δ'), label: 'Δ'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('¥'), label: '¥'),
        KeyDefinition(action: KeyboardAction.character('£'), label: '£'),
        KeyDefinition(action: KeyboardAction.character('€'), label: '€'),
        KeyDefinition(action: KeyboardAction.character('¢'), label: '¢'),
        KeyDefinition(action: KeyboardAction.character('^'), label: '^'),
        KeyDefinition(action: KeyboardAction.character('°'), label: '°'),
        KeyDefinition(action: KeyboardAction.character('='), label: '='),
        KeyDefinition(action: KeyboardAction.character('{'), label: '{'),
        KeyDefinition(action: KeyboardAction.character('}'), label: '}'),
        KeyDefinition(action: KeyboardAction.character('\\'), label: '\\'),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
          flex: 1.5,
        ),
        KeyDefinition(action: KeyboardAction.character('_'), label: '_'),
        KeyDefinition(action: KeyboardAction.character('©'), label: '©'),
        KeyDefinition(action: KeyboardAction.character('®'), label: '®'),
        KeyDefinition(action: KeyboardAction.character('™'), label: '™'),
        KeyDefinition(action: KeyboardAction.character('✓'), label: '✓'),
        KeyDefinition(action: KeyboardAction.character('['), label: '['),
        KeyDefinition(action: KeyboardAction.character(']'), label: ']'),
        KeyDefinition.backspace(),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerTo('default'),
          label: 'ABC',
          flex: 1.5,
        ),
        KeyDefinition(action: KeyboardAction.character('<'), label: '<'),
        KeyDefinition(
          action: KeyboardAction.layerTo('numbers'),
          label: '123',
          flex: 1.2,
        ),
        KeyDefinition.space(flex: 3.8),
        KeyDefinition(action: KeyboardAction.character('>'), label: '>'),
        KeyDefinition.enter(),
      ],
    ],
  );

  static const KeyboardLayer _numbersLayer = KeyboardLayer(
    name: 'numbers',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('+'), label: '+'),
        KeyDefinition(
          action: KeyboardAction.character('1'),
          label: '1',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.character('2'),
          label: '2',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.character('3'),
          label: '3',
          flex: 2.0,
        ),
        KeyDefinition(action: KeyboardAction.character('%'), label: '%'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('('), label: '('),
        KeyDefinition(
          action: KeyboardAction.character('4'),
          label: '4',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.character('5'),
          label: '5',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.character('6'),
          label: '6',
          flex: 2.0,
        ),
        KeyDefinition(action: KeyboardAction.character('-'), label: '-'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character(')'), label: ')'),
        KeyDefinition(
          action: KeyboardAction.character('7'),
          label: '7',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.character('8'),
          label: '8',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.character('9'),
          label: '9',
          flex: 2.0,
        ),
        KeyDefinition(
          action: KeyboardAction.backspace(),
          label: '⌫',
          icon: KeyboardIcons.backspace,
          id: KeyId('backspace'),
        ),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.layerTo('default'),
          label: 'ABC',
          flex: 1.5,
        ),
        KeyDefinition(
          action: KeyboardAction.character(','),
          label: ',',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
            KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
          ],
        ),
        KeyDefinition(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
          flex: 1.2,
        ),
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('⁰'), label: '⁰'),
          ],
          flex: 2.8,
        ),
        KeyDefinition(action: KeyboardAction.character('='), label: '='),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition.enter(),
      ],
    ],
  );

  static const List<KeyDefinition> _numberRow = [
    KeyDefinition(
      action: KeyboardAction.character('1'),
      label: '1',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('¹'), label: '¹'),
        KeyAlternate(action: KeyboardAction.character('½'), label: '½'),
        KeyAlternate(action: KeyboardAction.character('⅓'), label: '⅓'),
        KeyAlternate(action: KeyboardAction.character('¼'), label: '¼'),
        KeyAlternate(action: KeyboardAction.character('⅛'), label: '⅛'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('2'),
      label: '2',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('²'), label: '²'),
        KeyAlternate(action: KeyboardAction.character('⅔'), label: '⅔'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('3'),
      label: '3',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('³'), label: '³'),
        KeyAlternate(action: KeyboardAction.character('¾'), label: '¾'),
        KeyAlternate(action: KeyboardAction.character('⅜'), label: '⅜'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('4'),
      label: '4',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁴'), label: '⁴'),
        KeyAlternate(action: KeyboardAction.character('⅝'), label: '⅝'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('5'),
      label: '5',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁵'), label: '⁵'),
        KeyAlternate(action: KeyboardAction.character('⅞'), label: '⅞'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('6'),
      label: '6',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁶'), label: '⁶'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('7'),
      label: '7',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁷'), label: '⁷'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('8'),
      label: '8',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁸'), label: '⁸'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('9'),
      label: '9',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁹'), label: '⁹'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('0'),
      label: '0',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁰'), label: '⁰'),
        KeyAlternate(action: KeyboardAction.character('∅'), label: '∅'),
      ],
    ),
  ];

  static const List<KeyDefinition> _letterRowTopDefault = [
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
        KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
        KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
        KeyAlternate(action: KeyboardAction.character('ê'), label: 'ê'),
        KeyAlternate(action: KeyboardAction.character('ë'), label: 'ë'),
        KeyAlternate(action: KeyboardAction.character('ē'), label: 'ē'),
        KeyAlternate(action: KeyboardAction.character('ė'), label: 'ė'),
        KeyAlternate(action: KeyboardAction.character('ę'), label: 'ę'),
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
        KeyAlternate(action: KeyboardAction.character('þ'), label: 'þ'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('y'),
      label: 'y',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('6'), label: '6'),
        KeyAlternate(action: KeyboardAction.character('ý'), label: 'ý'),
        KeyAlternate(action: KeyboardAction.character('ÿ'), label: 'ÿ'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('u'),
      label: 'u',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('7'), label: '7'),
        KeyAlternate(action: KeyboardAction.character('û'), label: 'û'),
        KeyAlternate(action: KeyboardAction.character('ü'), label: 'ü'),
        KeyAlternate(action: KeyboardAction.character('ù'), label: 'ù'),
        KeyAlternate(action: KeyboardAction.character('ú'), label: 'ú'),
        KeyAlternate(action: KeyboardAction.character('ū'), label: 'ū'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('i'),
      label: 'i',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('8'), label: '8'),
        KeyAlternate(action: KeyboardAction.character('î'), label: 'î'),
        KeyAlternate(action: KeyboardAction.character('ï'), label: 'ï'),
        KeyAlternate(action: KeyboardAction.character('í'), label: 'í'),
        KeyAlternate(action: KeyboardAction.character('ī'), label: 'ī'),
        KeyAlternate(action: KeyboardAction.character('į'), label: 'į'),
        KeyAlternate(action: KeyboardAction.character('ì'), label: 'ì'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('o'),
      label: 'o',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('9'), label: '9'),
        KeyAlternate(action: KeyboardAction.character('ô'), label: 'ô'),
        KeyAlternate(action: KeyboardAction.character('ö'), label: 'ö'),
        KeyAlternate(action: KeyboardAction.character('ò'), label: 'ò'),
        KeyAlternate(action: KeyboardAction.character('ó'), label: 'ó'),
        KeyAlternate(action: KeyboardAction.character('œ'), label: 'œ'),
        KeyAlternate(action: KeyboardAction.character('ø'), label: 'ø'),
        KeyAlternate(action: KeyboardAction.character('ō'), label: 'ō'),
        KeyAlternate(action: KeyboardAction.character('õ'), label: 'õ'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('p'),
      label: 'p',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('0'), label: '0'),
      ],
    ),
  ];

  static const List<KeyDefinition> _letterRowHome = [
    KeyDefinition.spacer(flex: 0.5),
    KeyDefinition(
      action: KeyboardAction.character('a'),
      label: 'a',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
        KeyAlternate(action: KeyboardAction.character('á'), label: 'á'),
        KeyAlternate(action: KeyboardAction.character('à'), label: 'à'),
        KeyAlternate(action: KeyboardAction.character('â'), label: 'â'),
        KeyAlternate(action: KeyboardAction.character('ä'), label: 'ä'),
        KeyAlternate(action: KeyboardAction.character('ã'), label: 'ã'),
        KeyAlternate(action: KeyboardAction.character('å'), label: 'å'),
        KeyAlternate(action: KeyboardAction.character('ā'), label: 'ā'),
        KeyAlternate(action: KeyboardAction.character('æ'), label: 'æ'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('s'),
      label: 's',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
        KeyAlternate(action: KeyboardAction.character('ś'), label: 'ś'),
        KeyAlternate(action: KeyboardAction.character('š'), label: 'š'),
        KeyAlternate(action: KeyboardAction.character('ß'), label: 'ß'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('d'),
      label: 'd',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\$'), label: '\$'),
        KeyAlternate(action: KeyboardAction.character('ð'), label: 'ð'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('f'),
      label: 'f',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('%'), label: '%'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('g'),
      label: 'g',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('h'),
      label: 'h',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('*'), label: '*'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('j'),
      label: 'j',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('-'), label: '-'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('k'),
      label: 'k',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('l'),
      label: 'l',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('('), label: '('),
        KeyAlternate(action: KeyboardAction.character('ł'), label: 'ł'),
      ],
    ),
    KeyDefinition.spacer(flex: 0.5),
  ];

  static const List<KeyDefinition> _letterRowBottom = [
    KeyDefinition.shift(),
    KeyDefinition(
      action: KeyboardAction.character('z'),
      label: 'z',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(')'), label: ')'),
        KeyAlternate(action: KeyboardAction.character('ź'), label: 'ź'),
        KeyAlternate(action: KeyboardAction.character('ž'), label: 'ž'),
        KeyAlternate(action: KeyboardAction.character('ż'), label: 'ż'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('x'),
      label: 'x',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('"'), label: '"'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('c'),
      label: 'c',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\''), label: '\''),
        KeyAlternate(action: KeyboardAction.character('ç'), label: 'ç'),
        KeyAlternate(action: KeyboardAction.character('ć'), label: 'ć'),
        KeyAlternate(action: KeyboardAction.character('č'), label: 'č'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('v'),
      label: 'v',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(':'), label: ':'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('b'),
      label: 'b',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(';'), label: ';'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('n'),
      label: 'n',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('ñ'), label: 'ñ'),
        KeyAlternate(action: KeyboardAction.character('ń'), label: 'ń'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('m'),
      label: 'm',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    ),
    KeyDefinition.backspace(),
  ];

  static const List<KeyDefinition> _standardBottomRow = [
    KeyDefinition(
      action: KeyboardAction.layerTo('symbols'),
      label: '?123',
      flex: 1.5,
    ),
    KeyDefinition(
      action: KeyboardAction.character(','),
      label: ',',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    ),
    KeyDefinition.space(),
    KeyDefinition(
      action: KeyboardAction.character('.'),
      label: '.',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    ),
    KeyDefinition.enter(),
  ];
}
