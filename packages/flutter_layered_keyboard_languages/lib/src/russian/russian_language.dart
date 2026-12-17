import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'russian_keymap.dart';
import 'russian_strings.dart';

/// The Russian language: ЙЦУКЕН Cyrillic with `ё` and `ъ` on a long press,
/// and Russian strings.
final KeyboardLanguage russianLanguage = KeyboardLanguage(
  id: 'ru',
  name: 'Russian',
  nativeName: 'Русский',
  locales: const ['ru'],
  alphabet: 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
  accents: russianAccents,
  letters: russianKeymap,
  strings: russianStrings,
);
