import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import 'punctuation_slots.dart';
import 'us_en_keymap.dart';

/// A letters keymap with a number row, for obscured and visible passwords.
///
/// The number row makes digits reachable without leaving the letters layer, and
/// types symbols while Shift is on. The comma and period keys follow the
/// same physical US mapping under Shift (`<` and `>`), instead of the
/// prose keyboard's `!` and `…`.
/// Press previews are still controlled by the keyboard's behavior
/// (`KeyboardBehavior.showPressPopups`).
abstract final class PasswordKeymap {
  /// The password keymap, with five rows on the letters layer.
  static final Keymap standard = Keymap(
    name: 'Password (US)',
    defaultLayerName: 'default',
    layouts: [UsEnKeymap.numbersLayout],
    layers: [
      KeyboardLayer.rows('default', [_numberRow, ..._rows]),
      for (final layer in UsEnKeymap.standard.layers)
        if (layer.name != 'default') layer,
    ],
  );

  /// [base] with the punctuation keys beside its spacebar shifted to the
  /// physical US symbols a password is likely to need.
  ///
  /// The comma slot shifts to `<` and the period slot to `>`, with the same
  /// alternates as [standard]. The slots are matched by position (see
  /// [PunctuationSlots]), so a language that types its own punctuation there,
  /// such as Arabic `،`, still reaches both. The base's rows are kept as they
  /// are: unlike [standard], no number row is added.
  static Keymap from(Keymap base) {
    final slots = PunctuationSlots.of(base);
    return base
        .mapBindings((layer, id, key) {
          if (layer != base.defaultLayerName) return key;
          if (id == slots.comma) return _lessThan(key);
          if (id == slots.period) return _greaterThan(key);
          return key;
        })
        .copyWith(name: 'Password (${base.name})');
  }

  static KeyBinding _lessThan(KeyBinding key) {
    return key.copyWith(
      shiftedLabel: '<',
      shiftedAction: const KeyboardAction.character('<'),
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('<'), label: '<'),
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    );
  }

  static KeyBinding _greaterThan(KeyBinding key) {
    return key.copyWith(
      shiftedLabel: '>',
      shiftedAction: const KeyboardAction.character('>'),
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('>'), label: '>'),
        KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    );
  }

  /// The letters rows with Shift-punctuation remapped to the physical
  /// US symbols a password is likely to need.
  static final List<List<RowItem>> _rows = [
    for (final row in UsEnKeymap.defaultRows)
      [for (final item in row) _passwordItem(item)],
  ];

  static RowItem _passwordItem(RowItem item) => switch (item) {
    KeyBinding(:final action) => _shiftedPunctuation(item, action),
    RowSpan(:final binding, :final flex) => RowSpan(
      _shiftedPunctuation(binding, binding.action),
      flex,
    ),
    _ => item,
  };

  static KeyBinding _shiftedPunctuation(KeyBinding key, KeyboardAction action) {
    if (action is! CharacterAction) return key;
    return switch (action.character) {
      ',' => key.copyWith(
        shiftedLabel: '<',
        shiftedAction: const KeyboardAction.character('<'),
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('<'), label: '<'),
          KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
          KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
        ],
      ),
      '.' => key.copyWith(
        shiftedLabel: '>',
        shiftedAction: const KeyboardAction.character('>'),
        alternates: const [
          KeyAlternate(action: KeyboardAction.character('>'), label: '>'),
          KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
          KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
          KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
        ],
      ),
      _ => key,
    };
  }

  static const List<KeyBinding> _numberRow = [
    KeyBinding(
      action: KeyboardAction.character('1'),
      label: '1',
      shiftedLabel: '!',
      shiftedAction: KeyboardAction.character('!'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('2'),
      label: '2',
      shiftedLabel: '@',
      shiftedAction: KeyboardAction.character('@'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('3'),
      label: '3',
      shiftedLabel: '#',
      shiftedAction: KeyboardAction.character('#'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('4'),
      label: '4',
      shiftedLabel: '\$',
      shiftedAction: KeyboardAction.character('\$'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\$'), label: '\$'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('5'),
      label: '5',
      shiftedLabel: '%',
      shiftedAction: KeyboardAction.character('%'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('%'), label: '%'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('6'),
      label: '6',
      shiftedLabel: '^',
      shiftedAction: KeyboardAction.character('^'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('^'), label: '^'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('7'),
      label: '7',
      shiftedLabel: '&',
      shiftedAction: KeyboardAction.character('&'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('8'),
      label: '8',
      shiftedLabel: '*',
      shiftedAction: KeyboardAction.character('*'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('*'), label: '*'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('9'),
      label: '9',
      shiftedLabel: '(',
      shiftedAction: KeyboardAction.character('('),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('('), label: '('),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('0'),
      label: '0',
      shiftedLabel: ')',
      shiftedAction: KeyboardAction.character(')'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character(')'), label: ')'),
      ],
    ),
  ];
}
