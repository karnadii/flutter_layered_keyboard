import 'package:flutter/painting.dart' show Axis;

import '../emoji/emoji_panel.dart';
import '../icons/keyboard_icons.dart';
import '../layout/floating_region.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_node.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_sensor.dart';
import '../models/sensor_binding.dart';

/// Where [UsEnKeymap.withPointingStick] puts the stick.
///
/// Each is named after the letters around the stick. A corner that four keys
/// share suits it best, as every keycap then loses only a corner.
enum PointingStickPlacement {
  /// Between G, H, V and B, as on a ThinkPad.
  ghvb,

  /// Between F, G, C and V, one key further left.
  fgcv,

  /// On the edge between G and V, above one another in the middle.
  ///
  /// Both keycaps lose a bite from their middle, so a large stick comes close
  /// to their letters.
  gv,
}

/// A US English phone layout with `default`, `symbols`, `symbolsAlt` and
/// `numbers` layers.
abstract final class UsEnKeymap {
  /// The default US English keyboard keymap.
  ///
  /// Its emoji key opens `EmojiPanel`, which every `LayeredKeyboard` has.
  static final KeyboardKeymap defaultKeymap = _keymap(
    'English (US)',
    defaultRows,
  );

  /// [defaultKeymap] without the emoji key, with a wider spacebar.
  ///
  /// Use it where emoji make no sense, such as a keyboard that drives
  /// emulated devices. The email, URL and password keymaps build on it.
  static final KeyboardKeymap withoutEmojiKey = _keymap(
    'English (US), no emoji key',
    rowsWithoutEmojiKey,
  );

  /// The region id of the stick in [withPointingStick] and
  /// [withPointingStickKey].
  static const String pointingStickId = 'pointingStick';

  /// The stick size [withPointingStick] uses when none is given.
  static const double defaultPointingStickSize = 0.55;

  /// The smallest stick [withPointingStick] takes.
  ///
  /// A finger hardly finds a smaller one.
  static const double minPointingStickSize = 0.5;

  /// The largest stick [withPointingStick] takes.
  ///
  /// A larger one would cut into the letters and their hints.
  static const double maxPointingStickSize = 0.9;

  /// [defaultKeymap] with a pointing stick in the middle of the letters, like a
  /// ThinkPad's.
  ///
  /// [withPointingStickKey] gives the stick a key's place instead.
  /// [KeyboardKeymap.withFloatingRegion] puts one between any other keys.
  ///
  /// [placement] is the corner or edge of the keys it sits on, whose keycaps
  /// are cut around it. No key moves. [size] is its diameter as a fraction of a letter
  /// key's shorter side, from [minPointingStickSize] to [maxPointingStickSize].
  /// A larger stick is easier to hit, and takes more of the keys' touch area.
  ///
  /// [sensor] is how the stick feels, and [binding] what it does. The default
  /// arrows move the cursor in any text field. [MotionBinding.mouse] needs a
  /// controller with an emulated mouse.
  ///
  /// Each call builds a new keymap, so keep the result instead of calling it in
  /// a build method. Throws a [RangeError] when [size] is out of range.
  static KeyboardKeymap withPointingStick({
    PointingStickPlacement placement = PointingStickPlacement.ghvb,
    double size = defaultPointingStickSize,
    PointingStickSensor sensor = const PointingStickSensor(),
    SensorBinding binding = const DirectionBinding.arrows(),
  }) {
    if (!(size >= minPointingStickSize && size <= maxPointingStickSize)) {
      throw RangeError.value(
        size,
        'size',
        'Must be from $minPointingStickSize to $maxPointingStickSize',
      );
    }
    return _keymap(
      'English (US), pointing stick',
      defaultRows,
      floatingRegions: [
        FloatingRegion(
          pointingStickId,
          between: [
            for (final letter in placement.name.split('')) KeyId(letter),
          ],
          size: size,
        ),
      ],
      pointingStick: sensor,
      pointingStickBinding: binding,
    );
  }

  /// [defaultKeymap] with a pointing stick as a key of its own between G and H.
  ///
  /// The home row has room for it beside its nine letters, so every key stays
  /// as wide as it was and the stick is as large as they are. A to G move half
  /// a key to the left and H to L half a key to the right. For a stick that
  /// moves no key, see [withPointingStick].
  ///
  /// [sensor] and [binding] are as in [withPointingStick]. Each call builds a new keymap, so
  /// keep the result instead of calling it in a build method.
  static KeyboardKeymap withPointingStickKey({
    PointingStickSensor sensor = const PointingStickSensor(),
    SensorBinding binding = const DirectionBinding.arrows(),
  }) => _keymap(
    'English (US), pointing stick key',
    [
      for (final row in defaultRows)
        if (identical(row, _letterRowHome))
          [
            for (final item in row)
              if (item is! RowGap) ...[
                item,
                if (item case KeyBinding(action: CharacterAction(value: 'g')))
                  const RowRegion(pointingStickId),
              ],
          ]
        else
          row,
    ],
    pointingStick: sensor,
    pointingStickBinding: binding,
  );

  /// The digit row [withNumberRow] puts above the letters.
  ///
  /// These are the same keys as the top row of the symbols layer, so a
  /// digit does not change its alternates when the layer changes. Exposed
  /// for hosts that compose their own letters variants from [defaultRows].
  static const List<KeyBinding> numberRow = _numberRow;

  /// [defaultKeymap] with a number row above the letters, as Gboard offers
  /// as a setting.
  ///
  /// The letters layer grows from four rows to five; the symbols and
  /// numbers layers are unchanged. With [emojiKey] false it builds on
  /// [withoutEmojiKey] instead, with a wider spacebar.
  ///
  /// Pass the result to the resolver's `text:` slot (see
  /// `DefaultKeymapResolver`) to have ordinary fields use it. Password
  /// fields already get a number row from `PasswordKeymap`. Each call
  /// builds a new keymap, so keep the result instead of calling it in a
  /// build method.
  static KeyboardKeymap withNumberRow({bool emojiKey = true}) => _keymap(
    emojiKey
        ? 'English (US), number row'
        : 'English (US), number row, no emoji key',
    [_numberRow, ...(emojiKey ? defaultRows : rowsWithoutEmojiKey)],
  );

  static KeyboardKeymap _keymap(
    String name,
    List<List<RowItem>> rows, {
    List<FloatingRegion> floatingRegions = const [],
    PointingStickSensor? pointingStick,
    SensorBinding? pointingStickBinding,
  }) => KeyboardKeymap(
    name: name,
    defaultLayerName: 'default',
    layouts: {'numbers': numbersLayout},
    sensors: {pointingStickId: ?pointingStick},
    layers: {
      'default': KeyboardLayer.rows(
        'default',
        rows,
        floatingRegions: floatingRegions,
        sensorBindings: {pointingStickId: ?pointingStickBinding},
      ),
      'symbols': _symbolsLayer,
      'symbolsAlt': _symbolsAltLayer,
      'numbers': _numbersLayer,
    },
  );

  /// The rows of the default letters layer.
  static const List<List<RowItem>> defaultRows = [
    _letterRowTopDefault,
    _letterRowHome,
    _letterRowBottom,
    [
      _symbolsKey,
      _commaKey,
      _emojiKey,
      RowSpan(KeyBinding.space(), 4),
      _periodKey,
      RowSpan(KeyBinding.enter(), 1.5),
    ],
  ];

  /// The rows of the letters layer of [withoutEmojiKey].
  ///
  /// Keymaps that add a row, such as the password keymap, build on them.
  static const List<List<RowItem>> rowsWithoutEmojiKey = [
    _letterRowTopDefault,
    _letterRowHome,
    _letterRowBottom,
    [
      _symbolsKey,
      _commaKey,
      RowSpan(KeyBinding.space(), 5),
      _periodKey,
      RowSpan(KeyBinding.enter(), 1.5),
    ],
  ];

  static final KeyboardLayer _symbolsLayer = KeyboardLayer.rows(
    'symbols',
    showKeyHints: false,
    [
      _numberRow,
      [
        const KeyBinding(action: KeyboardAction.character('@'), label: '@'),
        const KeyBinding(
          action: KeyboardAction.character('#'),
          label: '#',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('№'), label: '№'),
          ],
        ),
        const KeyBinding(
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
        const KeyBinding(
          action: KeyboardAction.character('_'),
          label: '_',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('%'), label: '%'),
            KeyAlternate(action: KeyboardAction.character('‰'), label: '‰'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('&'),
          label: '&',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('§'), label: '§'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('-'),
          label: '-',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('_'), label: '_'),
            KeyAlternate(action: KeyboardAction.character('–'), label: '–'),
            KeyAlternate(action: KeyboardAction.character('—'), label: '—'),
            KeyAlternate(action: KeyboardAction.character('·'), label: '·'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('+'),
          label: '+',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('±'), label: '±'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('('),
          label: '(',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('<'), label: '<'),
            KeyAlternate(action: KeyboardAction.character('{'), label: '{'),
            KeyAlternate(action: KeyboardAction.character('['), label: '['),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character(')'),
          label: ')',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('>'), label: '>'),
            KeyAlternate(action: KeyboardAction.character('}'), label: '}'),
            KeyAlternate(action: KeyboardAction.character(']'), label: ']'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('/'),
          label: '/',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('\\'), label: '\\'),
          ],
        ),
      ],
      [
        const RowSpan(
          KeyBinding(
            action: KeyboardAction.layerTo('symbolsAlt'),
            label: '=\\<',
            // Secondary layer key: action-toned and square, as only the
            // main layer key (and Enter) is a pill. See the Gboard
            // proportions test.
            role: KeyRole.action,
          ),
          1.5,
        ),
        const KeyBinding(
          action: KeyboardAction.character('*'),
          label: '*',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('†'), label: '†'),
            KeyAlternate(action: KeyboardAction.character('‡'), label: '‡'),
            KeyAlternate(action: KeyboardAction.character('★'), label: '★'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('"'),
          label: '"',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('„'), label: '„'),
            KeyAlternate(action: KeyboardAction.character('“'), label: '“'),
            KeyAlternate(action: KeyboardAction.character('”'), label: '”'),
            KeyAlternate(action: KeyboardAction.character('«'), label: '«'),
            KeyAlternate(action: KeyboardAction.character('»'), label: '»'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('\''),
          label: '\'',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('‚'), label: '‚'),
            KeyAlternate(action: KeyboardAction.character('‘'), label: '‘'),
            KeyAlternate(action: KeyboardAction.character('’'), label: '’'),
            KeyAlternate(action: KeyboardAction.character('‹'), label: '‹'),
            KeyAlternate(action: KeyboardAction.character('›'), label: '›'),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character(':'), label: ':'),
        const KeyBinding(action: KeyboardAction.character(';'), label: ';'),
        const KeyBinding(
          action: KeyboardAction.character('!'),
          label: '!',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('¡'), label: '¡'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('?'),
          label: '?',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('¿'), label: '¿'),
          ],
        ),
        const RowSpan(KeyBinding.backspace(), 1.5),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.layerTo('default'), label: 'ABC'),
          1.5,
        ),
        const KeyBinding(
          action: KeyboardAction.character(','),
          label: ',',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
            KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
          ],
        ),
        _numbersKey,
        const RowSpan(KeyBinding.space(), 4),
        const KeyBinding(action: KeyboardAction.character('.'), label: '.'),
        const RowSpan(KeyBinding.enter(), 1.5),
      ],
    ],
  );

  static final KeyboardLayer _symbolsAltLayer = KeyboardLayer.rows(
    'symbolsAlt',
    showKeyHints: false,
    [
      [
        const KeyBinding(action: KeyboardAction.character('~'), label: '~'),
        const KeyBinding(action: KeyboardAction.character('`'), label: '`'),
        const KeyBinding(action: KeyboardAction.character('|'), label: '|'),
        const KeyBinding(
          action: KeyboardAction.character('•'),
          label: '•',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('♪'), label: '♪'),
            KeyAlternate(action: KeyboardAction.character('♥'), label: '♥'),
            KeyAlternate(action: KeyboardAction.character('♠'), label: '♠'),
            KeyAlternate(action: KeyboardAction.character('♦'), label: '♦'),
            KeyAlternate(action: KeyboardAction.character('♣'), label: '♣'),
            KeyAlternate(
              action: KeyboardAction.character('\u25E6'),
              label: '\u25E6',
            ),
            KeyAlternate(
              action: KeyboardAction.character('\u2023'),
              label: '\u2023',
            ),
            KeyAlternate(
              action: KeyboardAction.character('\u2661'),
              label: '\u2661',
            ),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character('√'), label: '√'),
        const KeyBinding(
          action: KeyboardAction.character('π'),
          label: 'π',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('Π'), label: 'Π'),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character('÷'), label: '÷'),
        const KeyBinding(action: KeyboardAction.character('×'), label: '×'),
        const KeyBinding(
          action: KeyboardAction.character('¶'),
          label: '¶',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('§'), label: '§'),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character('Δ'), label: 'Δ'),
      ],
      [
        const KeyBinding(action: KeyboardAction.character('£'), label: '£'),
        const KeyBinding(action: KeyboardAction.character('¢'), label: '¢'),
        const KeyBinding(action: KeyboardAction.character('€'), label: '€'),
        const KeyBinding(action: KeyboardAction.character('¥'), label: '¥'),
        const KeyBinding(
          action: KeyboardAction.character('^'),
          label: '^',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('↑'), label: '↑'),
            KeyAlternate(action: KeyboardAction.character('↓'), label: '↓'),
            KeyAlternate(action: KeyboardAction.character('←'), label: '←'),
            KeyAlternate(action: KeyboardAction.character('→'), label: '→'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('°'),
          label: '°',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('′'), label: '′'),
            KeyAlternate(action: KeyboardAction.character('″'), label: '″'),
          ],
        ),
        const KeyBinding(
          action: KeyboardAction.character('='),
          label: '=',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('≠'), label: '≠'),
            KeyAlternate(action: KeyboardAction.character('≈'), label: '≈'),
            KeyAlternate(action: KeyboardAction.character('∞'), label: '∞'),
            KeyAlternate(action: KeyboardAction.character('≤'), label: '≤'),
            KeyAlternate(action: KeyboardAction.character('≥'), label: '≥'),
            KeyAlternate(
              action: KeyboardAction.character('\u2206'),
              label: '\u2206',
            ),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character('{'), label: '{'),
        const KeyBinding(action: KeyboardAction.character('}'), label: '}'),
        const KeyBinding(action: KeyboardAction.character('\\'), label: '\\'),
      ],
      [
        const RowSpan(
          KeyBinding(
            action: KeyboardAction.layerTo('symbols'),
            label: '?123',
            // Secondary layer key: square, as on `=\<`.
            role: KeyRole.action,
          ),
          1.5,
        ),
        const KeyBinding(
          action: KeyboardAction.character('%'),
          label: '%',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('‰'), label: '‰'),
            KeyAlternate(
              action: KeyboardAction.character('\u2105'),
              label: '\u2105',
            ),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character('©'), label: '©'),
        const KeyBinding(action: KeyboardAction.character('®'), label: '®'),
        const KeyBinding(action: KeyboardAction.character('™'), label: '™'),
        const KeyBinding(
          action: KeyboardAction.character('✓'),
          label: '✓',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('\u2714'),
              label: '\u2714',
            ),
            KeyAlternate(
              action: KeyboardAction.character('\u2717'),
              label: '\u2717',
            ),
            KeyAlternate(
              action: KeyboardAction.character('\u2606'),
              label: '\u2606',
            ),
            KeyAlternate(
              action: KeyboardAction.character('\u2605'),
              label: '\u2605',
            ),
          ],
        ),
        const KeyBinding(action: KeyboardAction.character('['), label: '['),
        const KeyBinding(action: KeyboardAction.character(']'), label: ']'),
        const RowSpan(KeyBinding.backspace(), 1.5),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.layerTo('default'), label: 'ABC'),
          1.5,
        ),
        const KeyBinding(
          action: KeyboardAction.character('<'),
          label: '<',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('\u2039'),
              label: '\u2039',
            ),
            KeyAlternate(action: KeyboardAction.character('≤'), label: '≤'),
            KeyAlternate(action: KeyboardAction.character('«'), label: '«'),
          ],
        ),
        _numbersKey,
        const RowSpan(KeyBinding.space(), 4),
        const KeyBinding(
          action: KeyboardAction.character('>'),
          label: '>',
          alternates: [
            KeyAlternate(
              action: KeyboardAction.character('\u203A'),
              label: '\u203A',
            ),
            KeyAlternate(action: KeyboardAction.character('≥'), label: '≥'),
            KeyAlternate(action: KeyboardAction.character('»'), label: '»'),
          ],
        ),
        const RowSpan(KeyBinding.enter(), 1.5),
      ],
    ],
  );

  // The numbers layer is a Gboard-style pad: a scrollable operator strip on
  // the left, the digit grid in the middle and a symbol column on the right.

  static const List<KeyBinding> _numberOperatorKeys = [
    KeyBinding(
      action: KeyboardAction.character('+'),
      label: '+',
      role: KeyRole.action,
      id: KeyId('numbers.op:+'),
    ),
    KeyBinding(
      action: KeyboardAction.character('-'),
      label: '-',
      role: KeyRole.action,
      id: KeyId('numbers.op:-'),
    ),
    KeyBinding(
      action: KeyboardAction.character('*'),
      label: '*',
      role: KeyRole.action,
      id: KeyId('numbers.op:*'),
    ),
    KeyBinding(
      action: KeyboardAction.character('/'),
      label: '/',
      role: KeyRole.action,
      id: KeyId('numbers.op:/'),
    ),
    KeyBinding(
      action: KeyboardAction.character('('),
      label: '(',
      role: KeyRole.action,
      id: KeyId('numbers.op:('),
    ),
    KeyBinding(
      action: KeyboardAction.character(')'),
      label: ')',
      role: KeyRole.action,
      id: KeyId('numbers.op:)'),
    ),
    KeyBinding(
      action: KeyboardAction.character('='),
      label: '=',
      role: KeyRole.action,
      id: KeyId('numbers.op:='),
    ),
    KeyBinding(
      action: KeyboardAction.character('#'),
      label: '#',
      role: KeyRole.action,
      id: KeyId('numbers.op:#'),
    ),
  ];

  static const List<KeyBinding> _numberDigitKeys = [
    KeyBinding(
      action: KeyboardAction.character('1'),
      label: '1',
      id: KeyId('numbers.1'),
    ),
    KeyBinding(
      action: KeyboardAction.character('2'),
      label: '2',
      id: KeyId('numbers.2'),
    ),
    KeyBinding(
      action: KeyboardAction.character('3'),
      label: '3',
      id: KeyId('numbers.3'),
    ),
    KeyBinding(
      action: KeyboardAction.character('4'),
      label: '4',
      id: KeyId('numbers.4'),
    ),
    KeyBinding(
      action: KeyboardAction.character('5'),
      label: '5',
      id: KeyId('numbers.5'),
    ),
    KeyBinding(
      action: KeyboardAction.character('6'),
      label: '6',
      id: KeyId('numbers.6'),
    ),
    KeyBinding(
      action: KeyboardAction.character('7'),
      label: '7',
      id: KeyId('numbers.7'),
    ),
    KeyBinding(
      action: KeyboardAction.character('8'),
      label: '8',
      id: KeyId('numbers.8'),
    ),
    KeyBinding(
      action: KeyboardAction.character('9'),
      label: '9',
      id: KeyId('numbers.9'),
    ),
  ];

  static const List<KeyBinding> _numberSideKeys = [
    KeyBinding(
      action: KeyboardAction.character('%'),
      label: '%',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('‰'), label: '‰'),
        KeyAlternate(
          action: KeyboardAction.character('\u2105'),
          label: '\u2105',
        ),
      ],
      role: KeyRole.action,
      id: KeyId('numbers.side:%'),
    ),
    KeyBinding(
      action: KeyboardAction.space(),
      icon: KeyboardIcons.spaceBar,
      role: KeyRole.action,
      semanticLabel: 'Space',
      id: KeyId('space'),
    ),
    KeyBinding.backspace(),
  ];

  static const List<(KeyBinding, double)> _numberBottomKeys = [
    (
      KeyBinding(
        action: KeyboardAction.layerTo('default'),
        label: 'ABC',
        id: KeyId('numbers.abc'),
      ),
      1.5,
    ),
    (
      KeyBinding(
        action: KeyboardAction.character(','),
        label: ',',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
          KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
        ],
        role: KeyRole.action,
        id: KeyId('numbers.comma'),
      ),
      1,
    ),
    (
      KeyBinding(
        action: KeyboardAction.layerTo('symbols'),
        label: '!?#',
        // Secondary layer key: square, as on the symbols layers.
        role: KeyRole.action,
        id: KeyId('numbers.symbols'),
      ),
      1.2,
    ),
    (
      KeyBinding(
        action: KeyboardAction.character('0'),
        label: '0',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('⁰'), label: '⁰'),
        ],
        id: KeyId('numbers.0'),
      ),
      2.6,
    ),
    (
      KeyBinding(
        action: KeyboardAction.character('='),
        label: '=',
        role: KeyRole.action,
        id: KeyId('numbers.bottom:='),
      ),
      1.2,
    ),
    (
      KeyBinding(
        action: KeyboardAction.character('.'),
        label: '.',
        role: KeyRole.action,
        id: KeyId('numbers.bottom:.'),
      ),
      1,
    ),
    (KeyBinding.enter(), 1.5),
  ];

  /// The layout of the numbers layer.
  ///
  /// Keymaps that reuse the US English numbers layer, such as the password
  /// keymap, register it too.
  static final KeyboardLayout numbersLayout = _numbersLayout;

  static final KeyboardLayout _numbersLayout = KeyboardLayout.validated(
    'numbers',
    ColumnNode([
      LayoutChild.flex(
        RowNode([
          LayoutChild.flex(
            // The 1x1 grid keeps the strip from making the row taller: four
            // operators share the height of the three digit rows.
            GridNode(
              columns: 1,
              rows: 1,
              cells: [
                GridCell(
                  node: ScrollNode(
                    id: 'numbers.operators',
                    axis: Axis.vertical,
                    visibleUnits: 4,
                    children: [
                      for (final key in _numberOperatorKeys) KeySlot(key.id!),
                    ],
                  ),
                  column: 0,
                  row: 0,
                ),
              ],
            ),
            1.5,
          ),
          LayoutChild.flex(
            GridNode(
              columns: 3,
              rows: 3,
              cells: [
                for (var i = 0; i < _numberDigitKeys.length; i++)
                  GridCell(
                    node: KeySlot(_numberDigitKeys[i].id!),
                    column: i % 3,
                    row: i ~/ 3,
                  ),
              ],
            ),
            7,
          ),
          LayoutChild.flex(
            ColumnNode([
              for (final key in _numberSideKeys)
                LayoutChild.flex(KeySlot(key.id!), 1),
            ]),
            1.5,
          ),
        ]),
        3,
      ),
      LayoutChild.flex(
        RowNode([
          for (final (key, flex) in _numberBottomKeys)
            LayoutChild.flex(KeySlot(key.id!), flex),
        ]),
        1,
      ),
    ]),
  );

  static final KeyboardLayer _numbersLayer = KeyboardLayer(
    name: 'numbers',
    layoutId: 'numbers',
    showKeyHints: false,
    bindings: {
      for (final key in [
        ..._numberOperatorKeys,
        ..._numberDigitKeys,
        ..._numberSideKeys,
      ])
        key.id!: key,
      for (final (key, _) in _numberBottomKeys) key.id!: key,
    },
  );

  static const List<KeyBinding> _numberRow = [
    KeyBinding(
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
    KeyBinding(
      action: KeyboardAction.character('2'),
      label: '2',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('²'), label: '²'),
        KeyAlternate(action: KeyboardAction.character('⅔'), label: '⅔'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('3'),
      label: '3',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('³'), label: '³'),
        KeyAlternate(action: KeyboardAction.character('¾'), label: '¾'),
        KeyAlternate(action: KeyboardAction.character('⅜'), label: '⅜'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('4'),
      label: '4',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁴'), label: '⁴'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('5'),
      label: '5',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⅝'), label: '⅝'),
        KeyAlternate(action: KeyboardAction.character('⁵'), label: '⁵'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('6'),
      label: '6',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁶'), label: '⁶'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('7'),
      label: '7',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⅞'), label: '⅞'),
        KeyAlternate(action: KeyboardAction.character('⁷'), label: '⁷'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('8'),
      label: '8',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁸'), label: '⁸'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('9'),
      label: '9',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('⁹'), label: '⁹'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('0'),
      label: '0',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('ⁿ'), label: 'ⁿ'),
        KeyAlternate(action: KeyboardAction.character('∅'), label: '∅'),
      ],
    ),
  ];

  static const List<KeyBinding> _letterRowTopDefault = [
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
        KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
        KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
        KeyAlternate(action: KeyboardAction.character('ê'), label: 'ê'),
        KeyAlternate(action: KeyboardAction.character('ë'), label: 'ë'),
        KeyAlternate(action: KeyboardAction.character('ē'), label: 'ē'),
        KeyAlternate(action: KeyboardAction.character('ė'), label: 'ė'),
        KeyAlternate(action: KeyboardAction.character('ę'), label: 'ę'),
        KeyAlternate(action: KeyboardAction.character('ě'), label: 'ě'),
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
        KeyAlternate(action: KeyboardAction.character('þ'), label: 'þ'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('y'),
      label: 'y',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('6'), label: '6'),
        KeyAlternate(action: KeyboardAction.character('ý'), label: 'ý'),
        KeyAlternate(action: KeyboardAction.character('ÿ'), label: 'ÿ'),
        KeyAlternate(action: KeyboardAction.character('ŷ'), label: 'ŷ'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('u'),
      label: 'u',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('7'), label: '7'),
        KeyAlternate(action: KeyboardAction.character('û'), label: 'û'),
        KeyAlternate(action: KeyboardAction.character('ü'), label: 'ü'),
        KeyAlternate(action: KeyboardAction.character('ù'), label: 'ù'),
        KeyAlternate(action: KeyboardAction.character('ú'), label: 'ú'),
        KeyAlternate(action: KeyboardAction.character('ū'), label: 'ū'),
        KeyAlternate(action: KeyboardAction.character('ų'), label: 'ų'),
        KeyAlternate(action: KeyboardAction.character('ů'), label: 'ů'),
      ],
    ),
    KeyBinding(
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
        KeyAlternate(action: KeyboardAction.character('ı'), label: 'ı'),
      ],
    ),
    KeyBinding(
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
    KeyBinding(
      action: KeyboardAction.character('p'),
      label: 'p',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('0'), label: '0'),
      ],
    ),
  ];

  static const List<RowItem> _letterRowHome = [
    RowGap(flex: 0.5),
    KeyBinding(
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
        KeyAlternate(action: KeyboardAction.character('ą'), label: 'ą'),
        KeyAlternate(action: KeyboardAction.character('æ'), label: 'æ'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('s'),
      label: 's',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
        KeyAlternate(action: KeyboardAction.character('ś'), label: 'ś'),
        KeyAlternate(action: KeyboardAction.character('š'), label: 'š'),
        KeyAlternate(action: KeyboardAction.character('ß'), label: 'ß'),
        KeyAlternate(action: KeyboardAction.character('ş'), label: 'ş'),
        KeyAlternate(action: KeyboardAction.character('ș'), label: 'ș'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('d'),
      label: 'd',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\$'), label: '\$'),
        KeyAlternate(action: KeyboardAction.character('ð'), label: 'ð'),
        KeyAlternate(action: KeyboardAction.character('ď'), label: 'ď'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('f'),
      label: 'f',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('_'), label: '_'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('g'),
      label: 'g',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('h'),
      label: 'h',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('-'), label: '-'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('j'),
      label: 'j',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('k'),
      label: 'k',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('('), label: '('),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('l'),
      label: 'l',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(')'), label: ')'),
        KeyAlternate(action: KeyboardAction.character('ł'), label: 'ł'),
      ],
    ),
    RowGap(flex: 0.5),
  ];

  static const List<RowItem> _letterRowBottom = [
    RowSpan(KeyBinding.shift(), 1.5),
    KeyBinding(
      action: KeyboardAction.character('z'),
      label: 'z',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('*'), label: '*'),
        KeyAlternate(action: KeyboardAction.character('ź'), label: 'ź'),
        KeyAlternate(action: KeyboardAction.character('ž'), label: 'ž'),
        KeyAlternate(action: KeyboardAction.character('ż'), label: 'ż'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('x'),
      label: 'x',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('"'), label: '"'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('c'),
      label: 'c',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\''), label: '\''),
        KeyAlternate(action: KeyboardAction.character('ç'), label: 'ç'),
        KeyAlternate(action: KeyboardAction.character('ć'), label: 'ć'),
        KeyAlternate(action: KeyboardAction.character('č'), label: 'č'),
        KeyAlternate(action: KeyboardAction.character('ĉ'), label: 'ĉ'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('v'),
      label: 'v',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(':'), label: ':'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('b'),
      label: 'b',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(';'), label: ';'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('n'),
      label: 'n',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('ñ'), label: 'ñ'),
        KeyAlternate(action: KeyboardAction.character('ń'), label: 'ń'),
        KeyAlternate(action: KeyboardAction.character('ň'), label: 'ň'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('m'),
      label: 'm',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    ),
    RowSpan(KeyBinding.backspace(), 1.5),
  ];

  static const RowItem _symbolsKey = RowSpan(
    KeyBinding(action: KeyboardAction.layerTo('symbols'), label: '?123'),
    1.5,
  );

  static const KeyBinding _numbersKey = KeyBinding(
    action: KeyboardAction.layerTo('numbers'),
    label: '1 2\n3 4',
    semanticLabel: 'Numbers',
    // Secondary layer key: square, as on `=\<`.
    role: KeyRole.action,
  );

  static const KeyBinding _emojiKey = KeyBinding(
    action: KeyboardAction.openPanel(EmojiPanel.defaultPanelId),
    icon: KeyboardIcons.sentimentSatisfied,
    semanticLabel: 'Emoji',
    id: KeyId('emoji'),
  );

  static const KeyBinding _commaKey = KeyBinding(
    action: KeyboardAction.character(','),
    label: ',',
    shiftedAction: KeyboardAction.character('!'),
    shiftedLabel: '!',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  );

  static const KeyBinding _periodKey = KeyBinding(
    action: KeyboardAction.character('.'),
    label: '.',
    shiftedAction: KeyboardAction.character('…'),
    shiftedLabel: '…',
    // The full punctuation panel AOSP and Gboard hold on the period
    // key, led by … so Shift keeps typing it.
    alternates: [
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
      KeyAlternate(action: KeyboardAction.character('('), label: '('),
      KeyAlternate(action: KeyboardAction.character(')'), label: ')'),
      KeyAlternate(action: KeyboardAction.character('/'), label: '/'),
      KeyAlternate(action: KeyboardAction.character(';'), label: ';'),
      KeyAlternate(action: KeyboardAction.character('\''), label: '\''),
      KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
      KeyAlternate(action: KeyboardAction.character(':'), label: ':'),
      KeyAlternate(action: KeyboardAction.character('-'), label: '-'),
      KeyAlternate(action: KeyboardAction.character('"'), label: '"'),
      KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
      KeyAlternate(action: KeyboardAction.character('%'), label: '%'),
      KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
    ],
  );
}
