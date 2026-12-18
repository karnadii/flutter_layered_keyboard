import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'malay_keymap.dart';
import 'malay_strings.dart';

final Keymap _textKeymap = malayKeymap.build();

/// The Malay language: US QWERTY with loanword accents, Malay strings and
/// Latin address layouts derived from its letters.
final KeyboardLanguage malayLanguage = KeyboardLanguage(
  id: 'ms',
  name: 'Malay',
  nativeName: 'Bahasa Melayu',
  locales: const ['ms'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  accents: malayAccents,
  letters: malayKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: malayStrings,
);
