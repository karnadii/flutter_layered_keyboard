import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'french_keymap.dart';
import 'french_strings.dart';

final Keymap _textKeymap = frenchKeymap.build();

/// The French language: AZERTY letters, French strings and Latin address
/// layouts derived from its letters.
final KeyboardLanguage frenchLanguage = KeyboardLanguage(
  id: 'fr',
  name: 'French',
  nativeName: 'Français',
  locales: const ['fr'],
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  accents: frenchAccents,
  letters: frenchKeymap,
  emailKeymap: EmailKeymap.from(_textKeymap),
  urlKeymap: UrlKeymap.from(_textKeymap),
  passwordKeymap: PasswordKeymap.from(_textKeymap),
  strings: frenchStrings,
);
