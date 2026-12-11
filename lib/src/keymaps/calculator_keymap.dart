import '../icons/keyboard_icons.dart';
import '../layout/key_shape.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../models/key_role.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import 'dial_pad.dart';

/// Calculator-style numeric keypad.
///
/// Opt-in: the default keymap resolver never routes a field here, so
/// place this keymap with `LayeredKeyboardInputOptions` where a
/// calculator pad is wanted. Its `C` key clears the field.
abstract final class CalculatorKeymap {
  /// The calculator keymap.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Calculator',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer =
      KeyboardLayer.rows('default', [
        [
          const KeyBinding(
            action: KeyboardAction.clear(),
            label: 'C',
            role: KeyRole.action,
          ),
          const KeyBinding(
            showPressPopup: false,
            action: KeyboardAction.character('('),
            label: '(',
            role: KeyRole.action,
          ),
          const KeyBinding(
            showPressPopup: false,
            action: KeyboardAction.character(')'),
            label: ')',
            role: KeyRole.action,
          ),
          const KeyBinding(
            showPressPopup: false,
            action: KeyboardAction.character('/'),
            label: '÷',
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
          const KeyBinding(
            showPressPopup: false,
            action: KeyboardAction.character('*'),
            label: '×',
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
            action: KeyboardAction.character('-'),
            label: '-',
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
            action: KeyboardAction.character('+'),
            label: '+',
            role: KeyRole.action,
          ),
        ],
        [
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
          const KeyBinding(
            action: KeyboardAction.enter(),
            label: '=',
            icon: KeyboardIcons.dragHandle,
            id: KeyId('enter'),
          ),
          const KeyBinding(
            action: KeyboardAction.backspace(),
            label: '⌫',
            icon: KeyboardIcons.backspace,
            id: KeyId('backspace'),
          ),
        ],
      ]).withSlotShape(
        const KeyShape.roundedRectangle(radius: numberPadCornerRadius),
      );
}
