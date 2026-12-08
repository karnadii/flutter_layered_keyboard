import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// Numeric keypad layout.
abstract final class NumericKeymap {
  /// The default numeric keyboard keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Numeric',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const KeyBinding(action: KeyboardAction.character('/'), label: '/'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(action: KeyboardAction.character('*'), label: '*'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(action: KeyboardAction.character('-'), label: '-'),
    ],
    [
      const RowSpan(
        KeyBinding(action: KeyboardAction.character('0'), label: '0'),
        2,
      ),
      const KeyBinding(action: KeyboardAction.character('.'), label: '.'),
      const KeyBinding(action: KeyboardAction.character('+'), label: '+'),
    ],
    [
      const RowSpan(KeyBinding.space(), 3),
      const KeyBinding(
        action: KeyboardAction.backspace(),
        label: '⌫',
        id: KeyId('backspace'),
      ),
      const KeyBinding(
        action: KeyboardAction.enter(),
        label: '↵',
        id: KeyId('enter'),
      ),
    ],
  ]);

  /// A pad for decimal numbers, with a separator and a sign-free layout.
  static final KeyboardKeymap decimalKeymap = KeyboardKeymap(
    name: 'Decimal',
    defaultLayerName: 'default',
    layers: {'default': _decimalLayer},
  );

  /// A pad for signed numbers, with a sign toggle.
  static final KeyboardKeymap signedKeymap = KeyboardKeymap(
    name: 'Signed',
    defaultLayerName: 'default',
    layers: {'default': _signedLayer},
  );

  static final KeyboardLayer _decimalLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(action: KeyboardAction.character('-'), label: '−'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(action: KeyboardAction.character('+'), label: '+'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const RowSpan(KeyBinding.backspace(), 1.5),
    ],
    [
      const RowGap(),
      const RowSpan(
        KeyBinding(action: KeyboardAction.character('0'), label: '0'),
        2,
      ),
      const KeyBinding(action: KeyboardAction.character('.'), label: '.'),
      const RowSpan(KeyBinding.enter(), 1.5),
    ],
  ]);

  static final KeyboardLayer _signedLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(action: KeyboardAction.character('-'), label: '−'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(action: KeyboardAction.character('+'), label: '+'),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const RowSpan(KeyBinding.backspace(), 1.5),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('±'), label: '±'),
      const RowSpan(
        KeyBinding(action: KeyboardAction.character('0'), label: '0'),
        2,
      ),
      const KeyBinding(action: KeyboardAction.character('.'), label: '.'),
      const RowSpan(KeyBinding.enter(), 1.5),
    ],
  ]);
}
