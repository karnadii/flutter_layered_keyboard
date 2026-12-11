import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import 'dial_pad.dart';

/// Numeric keypad layouts for general, decimal and signed numeric input.
///
/// Every key is a square with a small corner radius and Enter takes
/// the theme's primary colour, as on the phone pad. No key shows a
/// press popup. The
/// decimal and signed pads are variants of the shared dial-pad layout
/// the phone and date pads use; the general pad keeps calculator order.
///
/// The default keymap resolver routes numeric fields to
/// [decimalKeymap], [signedKeymap] and the digit pad, never to
/// [defaultKeymap]: the general pad is an opt-in calculator-style
/// layout for hosts that place it themselves.
abstract final class NumericKeymap {
  /// The calculator-order numeric pad. Opt-in; see [NumericKeymap].
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Numeric',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer =
      KeyboardLayer.rows('default', [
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
      ]).withSlotShape(
        const KeyShape.roundedRectangle(radius: numberPadCornerRadius),
      );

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

  static const KeyBinding _enter = KeyBinding.enter();

  static const KeyBinding _spaceActionKey = KeyBinding(
    action: KeyboardAction.space(),
    icon: KeyboardIcons.spaceBar,
    role: KeyRole.action,
    semanticLabel: 'Space',
    id: KeyId('space'),
  );

  static final KeyboardLayer _decimalLayer = dialPadLayer(
    name: 'default',
    digits: plainDialDigits(),
    bottomLeft: _comma,
    minusKey: dialMinusPlusKey,
  );

  static const KeyBinding _comma = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character(','),
    label: ',',
  );

  static final KeyboardLayer _signedLayer = dialPadLayer(
    name: 'default',
    digits: plainDialDigits(),
    bottomLeft: _spaceActionKey,
    secondRowAction: _plus,
    dotKey: _dotComma,
  );

  static const KeyBinding _dotComma = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character('.'),
    label: '.',
    alternates: [
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
    ],
  );

  static const KeyBinding _plus = KeyBinding(
    showPressPopup: false,
    action: KeyboardAction.character('+'),
    label: '+',
    role: KeyRole.action,
  );
}
