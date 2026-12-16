import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A small French stand-in for tests that only need a second language:
/// AZERTY letters, French strings and the `fr` locale.
final KeyboardLanguage frenchTestLanguage = KeyboardLanguage(
  id: 'fr',
  name: 'French',
  nativeName: 'Français',
  locales: const ['fr'],
  letters: LetterKeymap.fromStrings(
    name: 'French (AZERTY)',
    rows: const ['azertyuiop', 'qsdfghjklm', "wxcvbn'"],
  ),
  strings: const KeyboardStrings(
    clipboard: 'Presse-papiers',
    cancel: 'Annuler',
  ),
);

/// A small Spanish stand-in: QWERTY with `ñ`, Spanish strings and the `es`
/// locale.
final KeyboardLanguage spanishTestLanguage = KeyboardLanguage(
  id: 'es',
  name: 'Spanish',
  nativeName: 'Español',
  locales: const ['es'],
  letters: LetterKeymap.fromStrings(
    name: 'Spanish',
    rows: const ['qwertyuiop', 'asdfghjklñ', 'zxcvbnm'],
  ),
  strings: const KeyboardStrings(clipboard: 'Portapapeles'),
);

/// The languages the registry tests offer, US English first.
final List<KeyboardLanguage> testLanguages = [
  KeyboardLanguage.usEnglish,
  frenchTestLanguage,
  spanishTestLanguage,
];
