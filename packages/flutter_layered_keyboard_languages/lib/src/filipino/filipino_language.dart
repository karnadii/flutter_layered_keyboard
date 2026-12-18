import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'filipino_keymap.dart';
import 'filipino_strings.dart';

final Keymap _textKeymap = filipinoKeymap.build();

/// The Filipino language: US QWERTY with `ñ`, Filipino strings and Latin
/// address layouts derived from its letters.
///
/// It answers to `fil`, the ISO 639-2 code, and `tl`, the older Tagalog tag
/// devices still send.
final KeyboardLanguage filipinoLanguage = KeyboardLanguage(
  id: 'fil',
  name: 'Filipino',
  nativeName: 'Filipino',
  locales: const ['fil', 'tl'],
  alphabet: 'abcdefghijklmnñopqrstuvwxyz',
  accents: filipinoAccents,
  letters: filipinoKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: filipinoStrings,
);
