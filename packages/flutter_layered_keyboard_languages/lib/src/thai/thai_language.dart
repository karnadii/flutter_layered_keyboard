import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'thai_keymap.dart';
import 'thai_strings.dart';

/// The Thai language: a Thai letters layout and Thai strings.
///
/// Thai types directly (vowel signs and tone marks are characters of their
/// own), so the language brings no input stage.
final KeyboardLanguage thaiLanguage = KeyboardLanguage(
  id: 'th',
  name: 'Thai',
  nativeName: 'ไทย',
  locales: const ['th'],
  alphabet: 'กขฃคฅฆงจฉชซฌญฎฏฐฑฒณดตถทธนบปผฝพฟภมยรฤลฦวศษสหฬอฮ',
  letters: thaiKeymap,
  strings: thaiStrings,
);
