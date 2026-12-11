import 'package:flutter/services.dart';

import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
import 'dial_pad.dart';

/// A compact grid of digits for numeric fields, PINs and one-time codes.
///
/// There is no spacebar and no sign or separator key. The Enter key follows the
/// field's [TextInputAction], so the same pad can end with Done, Go or Send.
abstract final class DigitPadKeymap {
  /// The digit pad.
  static final KeyboardKeymap defaultKeymap = KeyboardKeymap(
    name: 'Digit pad',
    defaultLayerName: 'default',
    layers: {'default': _defaultLayer},
  );

  static final KeyboardLayer _defaultLayer =
      KeyboardLayer.rows('default', [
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
        ],
        [
          const KeyBinding.backspace(),
          const KeyBinding(
            showPressPopup: false,
            action: KeyboardAction.character('0'),
            label: '0',
            // Holding 0 types +, as AOSP hints on its number-password pad.
            alternates: [
              KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
            ],
          ),
          const KeyBinding.enter(),
        ],
      ]).withSlotShape(
        const KeyShape.roundedRectangle(radius: numberPadCornerRadius),
      );
}
