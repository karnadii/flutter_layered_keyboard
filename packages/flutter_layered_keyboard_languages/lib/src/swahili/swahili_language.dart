import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'swahili_keymap.dart';
import 'swahili_strings.dart';

final Keymap _textKeymap = swahiliKeymap.build();

/// The Swahili language: US QWERTY with accented vowels, Swahili strings
/// and Latin address layouts derived from its letters.
final KeyboardLanguage swahiliLanguage = KeyboardLanguage(
  id: 'sw',
  name: 'Swahili',
  nativeName: 'Kiswahili',
  locales: const ['sw'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  accents: swahiliAccents,
  letters: swahiliKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: swahiliStrings,
);
