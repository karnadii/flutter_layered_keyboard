import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'bengali_keymap.dart';
import 'bengali_strings.dart';

/// The Bengali language: a Bengali letters layout and Bengali strings.
///
/// Bengali types directly (matras and virama are characters of their own), so
/// the language brings no input stage.
final KeyboardLanguage bengaliLanguage = KeyboardLanguage(
  id: 'bn',
  name: 'Bengali',
  nativeName: 'বাংলা',
  locales: const ['bn'],
  alphabet: 'অআইঈউঊঋএঐওঔকখগঘঙচছজঝঞটঠডঢণতথদধনপফবভমযরলশষসহড়ঢ়য়ৎ',
  letters: bengaliKeymap,
  strings: bengaliStrings,
);
