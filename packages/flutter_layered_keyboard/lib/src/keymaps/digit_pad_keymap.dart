import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../layout/key_shape.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import 'dial_pad.dart';

/// A compact grid of digits for numeric fields, PINs and one-time codes.
///
/// There is no spacebar and no sign or separator key. The Enter key follows the
/// field's [TextInputAction], so the same pad can end with Done, Go or Send.
abstract final class DigitPadKeymap {
  /// The digit pad.
  static final Keymap standard = Keymap(
    name: 'Digit pad',
    defaultLayerName: 'default',
    layers: [_defaultLayer],
  );

  /// A digit pad with [digits] in reading order.
  ///
  /// The first nine entries fill the three digit rows and the tenth sits
  /// between Backspace and Enter. [digits] must have exactly ten entries.
  /// [name] names the keymap.
  ///
  /// When [showPlusOnZero] is true, holding `'0'` types `+`, as on
  /// [standard]. By default it is plain, so on a shuffled PIN pad no key
  /// hints that it is the zero.
  ///
  /// Throws an [ArgumentError] when [digits] does not have ten entries.
  static Keymap withDigits(
    List<String> digits, {
    String name = 'Digit pad',
    bool showPlusOnZero = false,
  }) {
    if (digits.length != 10) {
      throw ArgumentError.value(
        digits,
        'digits',
        'A digit pad needs exactly 10 digits, not ${digits.length}',
      );
    }
    KeyBinding digit(String value) => KeyBinding(
      showPressPopup: false,
      action: KeyboardAction.character(value),
      label: value,
      alternates: [
        if (showPlusOnZero && value == '0')
          const KeyAlternate(action: KeyboardAction.character('+'), label: '+'),
      ],
    );
    final layer =
        KeyboardLayer.rows('default', [
          [for (final value in digits.take(3)) digit(value)],
          [for (final value in digits.skip(3).take(3)) digit(value)],
          [for (final value in digits.skip(6).take(3)) digit(value)],
          [
            const KeyBinding.backspace(),
            digit(digits[9]),
            const KeyBinding.enter(),
          ],
        ]).withSlotShape(
          const KeyShape.roundedRectangle(radius: numberPadCornerRadius),
        );
    return Keymap(name: name, defaultLayerName: 'default', layers: [layer]);
  }

  /// A digit pad with the ten digits in a random order.
  ///
  /// A shuffled pad hides where each digit is, which a PIN field wants.
  /// [random] fixes the order: the same seed gives the same pad, and null
  /// shuffles freshly. Backspace stays at the bottom left and Enter at the
  /// bottom right. [name] and [showPlusOnZero] are as in [withDigits]; by
  /// default the zero carries no `+` hint, so its key does not stand out.
  static Keymap shuffled({
    math.Random? random,
    String name = 'Digit pad',
    bool showPlusOnZero = false,
  }) {
    final digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']
      ..shuffle(random);
    return withDigits(digits, name: name, showPlusOnZero: showPlusOnZero);
  }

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
