import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'german_keymap.dart';
import 'german_strings.dart';

final Keymap _textKeymap = germanKeymap.build();

/// The German language: QWERTZ letters with `ü`, `ö`, `ä` and `ß`, German
/// strings and Latin address layouts derived from its letters.
final KeyboardLanguage germanLanguage = KeyboardLanguage(
  id: 'de',
  name: 'German',
  nativeName: 'Deutsch',
  locales: const ['de'],
  alphabet: 'abcdefghijklmnopqrstuvwxyzäöüß',
  accents: germanAccents,
  letters: germanKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: germanStrings,
);
