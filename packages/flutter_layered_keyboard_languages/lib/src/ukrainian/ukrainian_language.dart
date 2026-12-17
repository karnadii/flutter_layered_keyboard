import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'ukrainian_keymap.dart';
import 'ukrainian_strings.dart';

/// The Ukrainian language: ЙЦУКЕН Cyrillic with `ї` and `є` in place, `ґ`
/// and the apostrophe on a long press, and Ukrainian strings.
final KeyboardLanguage ukrainianLanguage = KeyboardLanguage(
  id: 'uk',
  name: 'Ukrainian',
  nativeName: 'Українська',
  locales: const ['uk'],
  alphabet: 'абвгґдеєжзиіїйклмнопрстуфхцчшщьюя',
  accents: ukrainianAccents,
  letters: ukrainianKeymap,
  strings: ukrainianStrings,
);
