import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'khmer_keymap.dart';
import 'khmer_strings.dart';

/// The Khmer language: a Khmer letters layout and Khmer strings.
///
/// Khmer types directly (vowel signs, diacritics and the coeng are characters
/// of their own), so the language brings no input stage.
final KeyboardLanguage khmerLanguage = KeyboardLanguage(
  id: 'km',
  name: 'Khmer',
  nativeName: 'ភាសាខ្មែរ',
  locales: const ['km'],
  alphabet: 'កខគឃងចឆជឈញដឋឌឍណតថទធនបផពភមយរលវសហឡអ',
  letters: khmerKeymap,
  strings: khmerStrings,
);
