import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'greek_keymap.dart';
import 'greek_strings.dart';

/// The Greek language: the standard Greek rows with tonos and diaeresis on a
/// long press, and Greek strings.
final KeyboardLanguage greekLanguage = KeyboardLanguage(
  id: 'el',
  name: 'Greek',
  nativeName: 'Ελληνικά',
  locales: const ['el'],
  alphabet: 'αβγδεζηθικλμνξοπρστυφχψως',
  accents: greekAccents,
  letters: greekKeymap,
  strings: greekStrings,
);
