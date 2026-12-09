import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import 'us_en_keymap.dart';

/// A letters keymap with a number row, for obscured and visible passwords.
///
/// The number row makes digits reachable without leaving the letters layer, and
/// types symbols while Shift is on.
/// Press previews are still controlled by the keyboard's `showPressPopups`.
abstract final class PasswordKeymap {
  /// The password keymap, with five rows on the letters layer.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Password (US)',
    defaultLayerName: 'default',
    layouts: {'numbers': UsEnKeymap.numbersLayout},
    layers: {
      ...UsEnKeymap.withoutEmojiKey.layers,
      'default': KeyboardLayer.rows('default', [
        _numberRow,
        ...UsEnKeymap.rowsWithoutEmojiKey,
      ]),
    },
  );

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
