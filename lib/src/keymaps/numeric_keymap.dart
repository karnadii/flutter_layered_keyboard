import '../icons/keyboard_icons.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// Numeric keypad layouts for general, decimal and signed numeric input.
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
      const KeyBinding(
        action: KeyboardAction.character('/'),
        label: '/',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(
        action: KeyboardAction.character('*'),
        label: '*',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(
        action: KeyboardAction.character('-'),
        label: '-',
        role: KeyRole.action,
      ),
    ],
    [
      const RowSpan(
        KeyBinding(action: KeyboardAction.character('0'), label: '0'),
        2,
      ),
      const KeyBinding(action: KeyboardAction.character('.'), label: '.'),
      const KeyBinding(
        action: KeyboardAction.character('+'),
        label: '+',
        role: KeyRole.action,
      ),
    ],
    [
      const RowSpan(KeyBinding.space(), 2),
      const KeyBinding.backspace(),
      const KeyBinding.enter(),
    ],
  ]);

  /// A 4×4 pad for decimal numbers with aligned columns and `.` / `,` keys.
  static final KeyboardKeymap decimalKeymap = KeyboardKeymap(
    name: 'Decimal',
    defaultLayerName: 'default',
    layers: {'default': _decimalLayer},
  );

  /// A 4×4 pad for signed numbers with `-` and `+` action keys.
  static final KeyboardKeymap signedKeymap = KeyboardKeymap(
    name: 'Signed',
    defaultLayerName: 'default',
    layers: {'default': _signedLayer},
  );

  static const KeyBinding _spaceActionKey = KeyBinding(
    action: KeyboardAction.space(),
    icon: KeyboardIcons.spaceBar,
    role: KeyRole.action,
    semanticLabel: 'Space',
    id: KeyId('space'),
  );

  static final KeyboardLayer _decimalLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(
        action: KeyboardAction.character('-'),
        label: '-',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      _spaceActionKey,
    ],
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const KeyBinding.backspace(),
    ],
    [
      const KeyBinding(
        action: KeyboardAction.character(','),
        label: ',',
        role: KeyRole.action,
      ),
      const KeyBinding(action: KeyboardAction.character('0'), label: '0'),
      const KeyBinding(
        action: KeyboardAction.character('.'),
        label: '.',
        role: KeyRole.action,
      ),
      const KeyBinding.enter(),
    ],
  ]);

  static final KeyboardLayer _signedLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(action: KeyboardAction.character('1'), label: '1'),
      const KeyBinding(action: KeyboardAction.character('2'), label: '2'),
      const KeyBinding(action: KeyboardAction.character('3'), label: '3'),
      const KeyBinding(
        action: KeyboardAction.character('-'),
        label: '-',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('4'), label: '4'),
      const KeyBinding(action: KeyboardAction.character('5'), label: '5'),
      const KeyBinding(action: KeyboardAction.character('6'), label: '6'),
      const KeyBinding(
        action: KeyboardAction.character('+'),
        label: '+',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(action: KeyboardAction.character('7'), label: '7'),
      const KeyBinding(action: KeyboardAction.character('8'), label: '8'),
      const KeyBinding(action: KeyboardAction.character('9'), label: '9'),
      const KeyBinding.backspace(),
    ],
    [
      _spaceActionKey,
      const KeyBinding(action: KeyboardAction.character('0'), label: '0'),
      const KeyBinding(
        action: KeyboardAction.character('.'),
        label: '.',
        role: KeyRole.action,
      ),
      const KeyBinding.enter(),
    ],
  ]);
}
