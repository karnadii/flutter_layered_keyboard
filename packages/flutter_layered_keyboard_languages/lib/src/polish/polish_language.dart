import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'polish_keymap.dart';
import 'polish_strings.dart';

final Keymap _textKeymap = polishKeymap.build();

/// The Polish language: QWERTY with the Polish diacritics on a long press,
/// Polish strings and Latin address layouts derived from its letters.
final KeyboardLanguage polishLanguage = KeyboardLanguage(
  id: 'pl',
  name: 'Polish',
  nativeName: 'Polski',
  locales: const ['pl'],
  alphabet: 'aąbcćdeęfghijklłmnńoóprsśtuwyzźż',
  accents: polishAccents,
  letters: polishKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: polishStrings,
);
