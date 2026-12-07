import '../models/key_alternate.dart';
import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import 'us_en_keymap.dart';

/// A letters keymap with a number row, for obscured and visible passwords.
///
/// The number row makes digits reachable without leaving the letters layer.
/// Press previews are still controlled by the keyboard's `showPressPopups`.
abstract final class PasswordKeymap {
  /// The password keymap, with five rows on the letters layer.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Password (US)',
    defaultLayerName: 'default',
    layers: {
      ...UsEnKeymap.defaultKeymap.layers,
      'default': KeyboardLayer(
        name: 'default',
        rows: [_numberRow, ...UsEnKeymap.defaultKeymap.layers['default']!.rows],
      ),
    },
  );

  static const List<KeyDefinition> _numberRow = [
    KeyDefinition(
      action: KeyboardAction.character('1'),
      label: '1',
      hintLabel: '!',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('2'),
      label: '2',
      hintLabel: '@',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('3'),
      label: '3',
      hintLabel: '#',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('4'),
      label: '4',
      hintLabel: '\$',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\$'), label: '\$'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('5'),
      label: '5',
      hintLabel: '%',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('%'), label: '%'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('6'),
      label: '6',
      hintLabel: '^',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('^'), label: '^'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('7'),
      label: '7',
      hintLabel: '&',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('8'),
      label: '8',
      hintLabel: '*',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('*'), label: '*'),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('9'),
      label: '9',
      hintLabel: '(',
      alternates: [
        KeyAlternate(action: KeyboardAction.character('('), label: '('),
      ],
    ),
    KeyDefinition(
      action: KeyboardAction.character('0'),
      label: '0',
      hintLabel: ')',
      alternates: [
        KeyAlternate(action: KeyboardAction.character(')'), label: ')'),
      ],
    ),
  ];
}
