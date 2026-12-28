import 'package:flutter/painting.dart' show Axis;

import '../icons/keyboard_icons.dart';
import '../layout/floating_sensor.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_node.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_panel.dart';
import '../models/keyboard_sensor.dart';
import '../models/sensor_binding.dart';

/// Where [UsEnKeymap.build] puts the pointing stick.
///
/// Each floating value is named after the letters around the stick. A corner
/// that four keys share suits it best, as every keycap then loses only a
/// corner.
///
/// A minor release may add values: end a `switch` with a default case.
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

  /// As a key of its own in the home row, between G and H.
  ///
  /// The home row has room for it beside its nine letters, so every key stays
  /// as wide as it was and the stick is as large as they are. A to G move half
  /// a key to the left and H to L half a key to the right.
  key,
}

/// A US English phone layout with `default`, `symbols`, `symbolsAlt` and
/// `numbers` layers.
abstract final class UsEnKeymap {
  /// The US English keyboard keymap, as [build] makes it with no options.
  static final Keymap standard = build();

  /// Builds a US English keymap with the options a host needs.
  ///
  /// [hasEmojiKey] puts an emoji key beside the spacebar; it opens the emoji
  /// panel ([KeyboardPanelIds.emoji]) from
  /// `flutter_layered_keyboard_panels`, so register that panel to use it.
  /// [hasNumberRow] puts a digit row above the letters, as Gboard offers as a
  /// setting; the letters layer grows from four rows to five, and the other
  /// layers are unchanged. Pass the result to the resolver's `text:` slot
  /// (see `DefaultKeymapResolver`) to have ordinary fields use it.
  ///
  /// [pointingStick] adds a pointing stick like a ThinkPad's, doing what
  /// the default arrows do in any text field. A floating placement sits
  /// between keys, whose keycaps are cut around it, and no key moves; its
  /// size is [pointingStickSize], a fraction of a letter key's shorter side
  /// from [minPointingStickSize] to [maxPointingStickSize]. A larger stick
  /// is easier to hit, and takes more of the keys' touch area.
  /// [PointingStickPlacement.key] gives the stick a key's place between G
  /// and H instead, and [pointingStickSize] does not apply.
  /// [pointingStickSensor] is how the stick feels, and
  /// [pointingStickBinding] what it does. The default arrows move the
  /// cursor in any text field; [MotionBinding.mouse] needs a controller
  /// with an emulated mouse. [Keymap.withFloatingSensor] puts a
  /// stick between any other keys of any keymap.
  ///
  /// Each call builds a new keymap, so keep the result instead of calling it
  /// in a build method. Throws a [RangeError] when a floating stick's
  /// [pointingStickSize] is out of range.
  static Keymap build({
    bool hasEmojiKey = false,
    bool hasNumberRow = false,
    PointingStickPlacement? pointingStick,
    double pointingStickSize = defaultPointingStickSize,
    PointingStickSensor pointingStickSensor = const PointingStickSensor(),
    SensorBinding pointingStickBinding = const DirectionBinding.arrows(),
  }) {
    final isFloatingStick =
        pointingStick != null && pointingStick != PointingStickPlacement.key;
    if (isFloatingStick &&
        !(pointingStickSize >= minPointingStickSize &&
            pointingStickSize <= maxPointingStickSize)) {
      throw RangeError.value(
        pointingStickSize,
        'pointingStickSize',
        'Must be from $minPointingStickSize to $maxPointingStickSize',
      );
    }
    final parts = <String>[
      if (hasNumberRow) 'number row',
      if (hasEmojiKey) 'emoji key',
      if (pointingStick == PointingStickPlacement.key) 'pointing stick key',
      if (isFloatingStick) 'pointing stick',
    ];
    final name = parts.isEmpty
        ? 'English (US)'
        : 'English (US), ${parts.join(', ')}';
    final letterRows = hasEmojiKey ? rowsWithEmojiKey : defaultRows;
    return _keymap(
      name,
      [
        if (hasNumberRow) _numberRow,
        if (pointingStick == PointingStickPlacement.key)
          for (final row in letterRows)
            if (identical(row, _letterRowHome))
              [
                for (final item in row)
                  if (item is! RowGap) ...[
                    item,
                    if (item case KeyBinding(
                      action: CharacterAction(character: 'g'),
                    ))
                      const RowSensor(pointingStickId),
                  ],
              ]
            else
              row
        else
          ...letterRows,
      ],
      floatingSensors: [
        if (isFloatingStick)
          FloatingSensor(
            pointingStickId,
            between: pointingStick.name.split(''),
            size: pointingStickSize,
          ),
      ],
      pointingStick: pointingStick == null ? null : pointingStickSensor,
      pointingStickBinding: pointingStick == null ? null : pointingStickBinding,
    );
  }

  /// The sensor id of the stick [build] installs.
  static const String pointingStickId = 'pointingStick';

  /// The stick size [build] uses for a floating stick when none is given.
  static const double defaultPointingStickSize = 0.55;

  /// The smallest floating stick [build] takes.
  ///
  /// A finger hardly finds a smaller one.
  static const double minPointingStickSize = 0.5;

  /// The largest floating stick [build] takes.
  ///
  /// A larger one would cut into the letters and their hints.
  static const double maxPointingStickSize = 0.9;

  /// The digit row [build] puts above the letters when `hasNumberRow` is on.
  ///
  /// These are the same keys as the top row of the symbols layer, so a
  /// digit does not change its alternates when the layer changes. Exposed
  /// for hosts that compose their own letters variants from [defaultRows].
  static const List<KeyBinding> numberRow = _numberRow;

  static Keymap _keymap(
    String name,
    List<List<RowItem>> rows, {
    List<FloatingSensor> floatingSensors = const [],
    PointingStickSensor? pointingStick,
    SensorBinding? pointingStickBinding,
  }) => Keymap(
    name: name,
    defaultLayerName: 'default',
    layouts: [numbersLayout],
    sensors: {pointingStickId: ?pointingStick},
    layers: [
      KeyboardLayer.rows(
        'default',
        rows,
        floatingSensors: floatingSensors,
        sensorBindings: {pointingStickId: ?pointingStickBinding},
      ),
      _symbolsLayer,
      _symbolsAltLayer,
      _numbersLayer,
    ],
  );

  /// The rows of the default letters layer.
  ///
  /// Keymaps that add a row, such as the password keymap, build on them.
  static const List<List<RowItem>> defaultRows = [
    _letterRowTopDefault,
    _letterRowHome,
    _letterRowBottom,
    [
      symbolsKey,
      commaKey,
      RowSpan(KeyBinding.space(), 5),
      periodKey,
      RowSpan(KeyBinding.enter(), 1.5),
    ],
  ];

  /// The rows of the letters layer [build] makes with `hasEmojiKey` on.
  static const List<List<RowItem>> rowsWithEmojiKey = [
    _letterRowTopDefault,
    _letterRowHome,
    _letterRowBottom,
    [
      symbolsKey,
      commaKey,
      emojiKey,
      RowSpan(KeyBinding.space(), 4),
      periodKey,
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
            KeyAlternate(action: KeyboardAction.character('₹'), label: '₹'),
            KeyAlternate(action: KeyboardAction.character('₺'), label: '₺'),
            KeyAlternate(action: KeyboardAction.character('₽'), label: '₽'),
            KeyAlternate(action: KeyboardAction.character('₴'), label: '₴'),
            KeyAlternate(action: KeyboardAction.character('฿'), label: '฿'),
            KeyAlternate(action: KeyboardAction.character('₪'), label: '₪'),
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
            // Secondary layer key: action-toned, like the operator strip.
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
        numbersKey,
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
        numbersKey,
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
      fallThroughId: 'numbers.op:+',
    ),
    KeyBinding(
      action: KeyboardAction.character('-'),
      label: '-',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:-',
    ),
    KeyBinding(
      action: KeyboardAction.character('*'),
      label: '*',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:*',
    ),
    KeyBinding(
      action: KeyboardAction.character('/'),
      label: '/',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:/',
    ),
    KeyBinding(
      action: KeyboardAction.character('('),
      label: '(',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:(',
    ),
    KeyBinding(
      action: KeyboardAction.character(')'),
      label: ')',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:)',
    ),
    KeyBinding(
      action: KeyboardAction.character('='),
      label: '=',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:=',
    ),
    KeyBinding(
      action: KeyboardAction.character('#'),
      label: '#',
      role: KeyRole.action,
      fallThroughId: 'numbers.op:#',
    ),
  ];

  static const List<KeyBinding> _numberDigitKeys = [
    KeyBinding(
      action: KeyboardAction.character('1'),
      label: '1',
      fallThroughId: 'numbers.1',
    ),
    KeyBinding(
      action: KeyboardAction.character('2'),
      label: '2',
      fallThroughId: 'numbers.2',
    ),
    KeyBinding(
      action: KeyboardAction.character('3'),
      label: '3',
      fallThroughId: 'numbers.3',
    ),
    KeyBinding(
      action: KeyboardAction.character('4'),
      label: '4',
      fallThroughId: 'numbers.4',
    ),
    KeyBinding(
      action: KeyboardAction.character('5'),
      label: '5',
      fallThroughId: 'numbers.5',
    ),
    KeyBinding(
      action: KeyboardAction.character('6'),
      label: '6',
      fallThroughId: 'numbers.6',
    ),
    KeyBinding(
      action: KeyboardAction.character('7'),
      label: '7',
      fallThroughId: 'numbers.7',
    ),
    KeyBinding(
      action: KeyboardAction.character('8'),
      label: '8',
      fallThroughId: 'numbers.8',
    ),
    KeyBinding(
      action: KeyboardAction.character('9'),
      label: '9',
      fallThroughId: 'numbers.9',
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
      fallThroughId: 'numbers.side:%',
    ),
    KeyBinding(
      action: KeyboardAction.space(),
      icon: KeyboardIcons.spaceBar,
      role: KeyRole.action,
      semanticLabel: 'Space',
      fallThroughId: 'space',
    ),
    KeyBinding.backspace(),
  ];

  static const List<(KeyBinding, double)> _numberBottomKeys = [
    (
      KeyBinding(
        action: KeyboardAction.layerTo('default'),
        label: 'ABC',
        fallThroughId: 'numbers.abc',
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
        fallThroughId: 'numbers.comma',
      ),
      1,
    ),
    (
      KeyBinding(
        action: KeyboardAction.layerTo('symbols'),
        label: '!?#',
        // Secondary layer key: square, as on the symbols layers.
        role: KeyRole.action,
        fallThroughId: 'numbers.symbols',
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
        fallThroughId: 'numbers.0',
      ),
      2.6,
    ),
    (
      KeyBinding(
        action: KeyboardAction.character('='),
        label: '=',
        role: KeyRole.action,
        fallThroughId: 'numbers.bottom:=',
      ),
      1.2,
    ),
    (
      KeyBinding(
        action: KeyboardAction.character('.'),
        label: '.',
        role: KeyRole.action,
        fallThroughId: 'numbers.bottom:.',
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
                      for (final key in _numberOperatorKeys)
                        KeySlot(key.fallThroughId!),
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
                    node: KeySlot(_numberDigitKeys[i].fallThroughId!),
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
                LayoutChild.flex(KeySlot(key.fallThroughId!), 1),
            ]),
            1.5,
          ),
        ]),
        3,
      ),
      LayoutChild.flex(
        RowNode([
          for (final (key, flex) in _numberBottomKeys)
            LayoutChild.flex(KeySlot(key.fallThroughId!), flex),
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
        key.fallThroughId!: key,
      for (final (key, _) in _numberBottomKeys) key.fallThroughId!: key,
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

  /// The `?123` key that opens the symbols layer.
  static const RowSpan symbolsKey = RowSpan(
    KeyBinding(action: KeyboardAction.layerTo('symbols'), label: '?123'),
    1.5,
  );

  /// The key that opens the numbers layer.
  static const KeyBinding numbersKey = KeyBinding(
    action: KeyboardAction.layerTo('numbers'),
    label: '1 2\n3 4',
    semanticLabel: 'Numbers',
    // Secondary layer key: square, as on `=\<`.
    role: KeyRole.action,
  );

  /// The emoji key beside the spacebar when `hasEmojiKey` is on.
  static const KeyBinding emojiKey = KeyBinding(
    action: KeyboardAction.openPanel(KeyboardPanelIds.emoji),
    icon: KeyboardIcons.sentimentSatisfied,
    semanticLabel: 'Emoji',
    fallThroughId: 'emoji',
  );

  /// The comma key of the bottom action row, with its shifted `!`.
  static const KeyBinding commaKey = KeyBinding(
    action: KeyboardAction.character(','),
    label: ',',
    shiftedAction: KeyboardAction.character('!'),
    shiftedLabel: '!',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  );

  /// The period key of the bottom action row, with its shifted `…` and the
  /// full punctuation panel on a long press.
  static const KeyBinding periodKey = KeyBinding(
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
