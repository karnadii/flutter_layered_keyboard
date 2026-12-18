import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'indonesian_keymap.dart';
import 'indonesian_strings.dart';

final Keymap _textKeymap = indonesianKeymap.build();

/// The Indonesian language: US QWERTY with loanword accents, Indonesian
/// strings and Latin address layouts derived from its letters.
final KeyboardLanguage indonesianLanguage = KeyboardLanguage(
  id: 'id',
  name: 'Indonesian',
  nativeName: 'Bahasa Indonesia',
  locales: const ['id', 'in'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  accents: indonesianAccents,
  letters: indonesianKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: indonesianStrings,
);
