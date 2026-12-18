import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'italian_keymap.dart';
import 'italian_strings.dart';

final Keymap _textKeymap = italianKeymap.build();

/// The Italian language: QWERTY with accented vowels, Italian strings and
/// Latin address layouts derived from its letters.
final KeyboardLanguage italianLanguage = KeyboardLanguage(
  id: 'it',
  name: 'Italian',
  nativeName: 'Italiano',
  locales: const ['it'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  accents: italianAccents,
  letters: italianKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: italianStrings,
);
