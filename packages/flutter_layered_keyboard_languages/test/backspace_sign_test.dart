// Backspace takes back the last sign, not the whole syllable.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (language, keys, left) in [
    (KeyboardLanguages.thai, ['ท', 'ี', '่'], 'ที'),
    (KeyboardLanguages.hindi, ['क', '्', 'ष', 'ि'], 'क्ष'),
    (KeyboardLanguages.bengali, ['ক', 'ি'], 'ক'),
    (KeyboardLanguages.javanese, ['ꦏ', 'ꦿ', 'ꦶ', 'ꦁ'], 'ꦏꦿꦶ'),
    (KeyboardLanguages.sundanese, ['ᮊ', 'ᮥ'], 'ᮊ'),
    (KeyboardLanguages.balinese, ['ᬓ', 'ᬶ'], 'ᬓ'),
    (KeyboardLanguages.burmese, ['က', 'ေ', 'ာ', '်'], 'ကော'),
    (KeyboardLanguages.arabic, ['ب', '\u064E'], 'ب'),
  ]) {
    test('${language.name}: Backspace removes the last sign only', () {
      final controller = TextEditingController();
      final target = TextEditingControllerTarget(controller);
      final keyboard = LayeredKeyboardController(
        keymap: language.resolvedTextKeymap!,
      );
      addTearDown(() {
        keyboard.dispose();
        target.dispose();
        controller.dispose();
      });
      keyboard.attachTarget(target, language: language);
      for (final key in keys) {
        keyboard.tapBinding(KeyBinding.character(key));
      }
      expect(controller.text, keys.join());
      keyboard.tapBinding(const KeyBinding.backspace());
      expect(controller.text, left);
    });
  }
}
