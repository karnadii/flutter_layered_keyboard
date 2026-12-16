import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'portuguese_keymap.dart';
import 'portuguese_strings.dart';

final Keymap _textKeymap = portugueseKeymap.build();

/// The Portuguese language: QWERTY with `ç`, Portuguese strings and Latin
/// address layouts derived from its letters.
final KeyboardLanguage portugueseLanguage = KeyboardLanguage(
  id: 'pt',
  name: 'Portuguese',
  nativeName: 'Português',
  locales: const ['pt'],
  alphabet: 'abcdefghijklmnopqrstuvwxyzç',
  accents: portugueseAccents,
  letters: portugueseKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: portugueseStrings,
);
