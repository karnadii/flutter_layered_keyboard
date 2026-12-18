import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'burmese_keymap.dart';
import 'burmese_strings.dart';

/// The Burmese language: a Burmese letters layout and Burmese strings.
///
/// Burmese types directly (medials, vowel signs and the asat are characters
/// of their own), so the language brings no input stage.
final KeyboardLanguage burmeseLanguage = KeyboardLanguage(
  id: 'my',
  name: 'Burmese',
  nativeName: 'မြန်မာ',
  locales: const ['my'],
  alphabet: 'ကခဂဃငစဆဇဈဉညဋဌဍဎဏတထဒဓနပဖဗဘမယရလဝသဟဠအ',
  letters: burmeseKeymap,
  strings: burmeseStrings,
);
