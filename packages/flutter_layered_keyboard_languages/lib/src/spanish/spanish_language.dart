import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'spanish_keymap.dart';
import 'spanish_strings.dart';

final Keymap _textKeymap = spanishKeymap.build();

/// The Spanish language: QWERTY with `ñ`, Spanish strings and Latin address
/// layouts derived from its letters.
final KeyboardLanguage spanishLanguage = KeyboardLanguage(
  id: 'es',
  name: 'Spanish',
  nativeName: 'Español',
  locales: const ['es'],
  alphabet: 'abcdefghijklmnñopqrstuvwxyz',
  accents: spanishAccents,
  letters: spanishKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: spanishStrings,
);
