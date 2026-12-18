import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'tamil_keymap.dart';
import 'tamil_strings.dart';

/// The Tamil language: a Tamil letters layout and Tamil strings.
///
/// Tamil types directly (vowel signs and the virama are characters of their
/// own), so the language brings no input stage.
final KeyboardLanguage tamilLanguage = KeyboardLanguage(
  id: 'ta',
  name: 'Tamil',
  nativeName: 'தமிழ்',
  locales: const ['ta'],
  alphabet: 'அஆஇஈஉஊஎஏஐஒஓஔகஙசஞடணதநபமயரலவழளறனஜஷஸஹஃ',
  letters: tamilKeymap,
  strings: tamilStrings,
);
