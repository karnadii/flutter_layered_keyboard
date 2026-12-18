import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'hausa_keymap.dart';
import 'hausa_strings.dart';

final Keymap _textKeymap = hausaKeymap.build();

/// The Hausa language: US QWERTY with the hooked Boko letters, Hausa
/// strings and Latin address layouts derived from its letters.
final KeyboardLanguage hausaLanguage = KeyboardLanguage(
  id: 'ha',
  name: 'Hausa',
  nativeName: 'Hausa',
  locales: const ['ha'],
  alphabet: 'abcdefghijklmnopqrstuvwxyzɓɗƙƴ',
  accents: hausaAccents,
  letters: hausaKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: hausaStrings,
);
