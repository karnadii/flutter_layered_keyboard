import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'turkish_keymap.dart';
import 'turkish_strings.dart';

final Keymap _textKeymap = turkishKeymap.build();

/// The Turkish language: Turkish QWERTY with `ğ`, `ı`, `ş`, `ö`, `ü` and `ç`,
/// Turkish casing, Turkish strings and Latin address layouts derived from its
/// letters.
final KeyboardLanguage turkishLanguage = KeyboardLanguage(
  id: 'tr',
  name: 'Turkish',
  nativeName: 'Türkçe',
  locales: const ['tr'],
  alphabet: 'abcçdefgğhıijklmnoöprsştuüvyz',
  accents: turkishAccents,
  letters: turkishKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: turkishStrings,
);
