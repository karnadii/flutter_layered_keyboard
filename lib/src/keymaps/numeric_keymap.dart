import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';

/// Numeric keypad layouts for general, decimal and signed numeric input.
///
/// Every key is a stadium and Enter is an action key rather than a
/// primary one, as on the phone pad. No key shows a press popup.
abstract final class NumericKeymap {
  /// The default numeric keyboard keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Numeric',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('7'),
        label: '7',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('8'),
        label: '8',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('9'),
        label: '9',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('/'),
        label: '/',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('4'),
        label: '4',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('5'),
        label: '5',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('6'),
        label: '6',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('*'),
        label: '*',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('1'),
        label: '1',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('2'),
        label: '2',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('3'),
        label: '3',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('-'),
        label: '-',
        role: KeyRole.action,
      ),
    ],
    [
      const RowSpan(
        KeyBinding(
          showPressPopup: false,
          action: KeyboardAction.character('0'),
          label: '0',
        ),
        2,
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('.'),
        label: '.',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('+'),
        label: '+',
        role: KeyRole.action,
      ),
    ],
    [
      const RowSpan(KeyBinding.space(), 2),
      const KeyBinding.backspace(),
      _enter,
    ],
  ]).withSlotShape(const KeyShape.stadium());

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

  // An action key, not a primary one: the column it ends stays one colour.
  static const KeyBinding _enter = KeyBinding.enter(role: KeyRole.action);

  static const KeyBinding _spaceActionKey = KeyBinding(
    action: KeyboardAction.space(),
    icon: KeyboardIcons.spaceBar,
    role: KeyRole.action,
    semanticLabel: 'Space',
    id: KeyId('space'),
  );

  static final KeyboardLayer _decimalLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('1'),
        label: '1',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('2'),
        label: '2',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('3'),
        label: '3',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('-'),
        label: '-',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('4'),
        label: '4',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('5'),
        label: '5',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('6'),
        label: '6',
      ),
      _spaceActionKey,
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('7'),
        label: '7',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('8'),
        label: '8',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('9'),
        label: '9',
      ),
      const KeyBinding.backspace(),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character(','),
        label: ',',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('0'),
        label: '0',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('.'),
        label: '.',
      ),
      _enter,
    ],
  ]).withSlotShape(const KeyShape.stadium());

  static final KeyboardLayer _signedLayer = KeyboardLayer.rows('default', [
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('1'),
        label: '1',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('2'),
        label: '2',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('3'),
        label: '3',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('-'),
        label: '-',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('4'),
        label: '4',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('5'),
        label: '5',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('6'),
        label: '6',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('+'),
        label: '+',
        role: KeyRole.action,
      ),
    ],
    [
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('7'),
        label: '7',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('8'),
        label: '8',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('9'),
        label: '9',
      ),
      const KeyBinding.backspace(),
    ],
    [
      _spaceActionKey,
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('0'),
        label: '0',
      ),
      const KeyBinding(
        showPressPopup: false,
        action: KeyboardAction.character('.'),
        label: '.',
      ),
      _enter,
    ],
  ]).withSlotShape(const KeyShape.stadium());
}
