import '../models/key_definition.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// Numeric keypad layout.
abstract final class NumericKeymap {
  /// The default numeric keyboard keymap.
  static const KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Numeric',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static const KeyboardLayer _defaultLayer = KeyboardLayer(
    name: 'default',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('7'), label: '7'),
        KeyDefinition(action: KeyboardAction.character('8'), label: '8'),
        KeyDefinition(action: KeyboardAction.character('9'), label: '9'),
        KeyDefinition(action: KeyboardAction.character('/'), label: '/'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('4'), label: '4'),
        KeyDefinition(action: KeyboardAction.character('5'), label: '5'),
        KeyDefinition(action: KeyboardAction.character('6'), label: '6'),
        KeyDefinition(action: KeyboardAction.character('*'), label: '*'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('1'), label: '1'),
        KeyDefinition(action: KeyboardAction.character('2'), label: '2'),
        KeyDefinition(action: KeyboardAction.character('3'), label: '3'),
        KeyDefinition(action: KeyboardAction.character('-'), label: '-'),
      ],
      [
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          flex: 2,
        ),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition(action: KeyboardAction.character('+'), label: '+'),
      ],
      [
        KeyDefinition.space(flex: 3),
        KeyDefinition(
          action: KeyboardAction.backspace(),
          label: '⌫',
          id: KeyId('backspace'),
        ),
        KeyDefinition(
          action: KeyboardAction.enter(),
          label: '↵',
          id: KeyId('enter'),
        ),
      ],
    ],
  );

  /// A pad for decimal numbers, with a separator and a sign-free layout.
  static const KeyboardKeymap decimalKeymap = KeyboardKeymap(
    name: 'Decimal',
    defaultLayerName: 'default',
    layers: {'default': _decimalLayer},
  );

  /// A pad for signed numbers, with a sign toggle.
  static const KeyboardKeymap signedKeymap = KeyboardKeymap(
    name: 'Signed',
    defaultLayerName: 'default',
    layers: {'default': _signedLayer},
  );

  static const KeyboardLayer _decimalLayer = KeyboardLayer(
    name: 'default',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('1'), label: '1'),
        KeyDefinition(action: KeyboardAction.character('2'), label: '2'),
        KeyDefinition(action: KeyboardAction.character('3'), label: '3'),
        KeyDefinition(action: KeyboardAction.character('-'), label: '−'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('4'), label: '4'),
        KeyDefinition(action: KeyboardAction.character('5'), label: '5'),
        KeyDefinition(action: KeyboardAction.character('6'), label: '6'),
        KeyDefinition(action: KeyboardAction.character('+'), label: '+'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('7'), label: '7'),
        KeyDefinition(action: KeyboardAction.character('8'), label: '8'),
        KeyDefinition(action: KeyboardAction.character('9'), label: '9'),
        KeyDefinition.backspace(),
      ],
      [
        KeyDefinition.spacer(),
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          flex: 2,
        ),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition.enter(),
      ],
    ],
  );

  static const KeyboardLayer _signedLayer = KeyboardLayer(
    name: 'default',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('1'), label: '1'),
        KeyDefinition(action: KeyboardAction.character('2'), label: '2'),
        KeyDefinition(action: KeyboardAction.character('3'), label: '3'),
        KeyDefinition(action: KeyboardAction.character('-'), label: '−'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('4'), label: '4'),
        KeyDefinition(action: KeyboardAction.character('5'), label: '5'),
        KeyDefinition(action: KeyboardAction.character('6'), label: '6'),
        KeyDefinition(action: KeyboardAction.character('+'), label: '+'),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('7'), label: '7'),
        KeyDefinition(action: KeyboardAction.character('8'), label: '8'),
        KeyDefinition(action: KeyboardAction.character('9'), label: '9'),
        KeyDefinition.backspace(),
      ],
      [
        KeyDefinition(action: KeyboardAction.character('±'), label: '±'),
        KeyDefinition(
          action: KeyboardAction.character('0'),
          label: '0',
          flex: 2,
        ),
        KeyDefinition(action: KeyboardAction.character('.'), label: '.'),
        KeyDefinition.enter(),
      ],
    ],
  );
}
