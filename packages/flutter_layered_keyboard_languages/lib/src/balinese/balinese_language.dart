import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'balinese_keymap.dart';
import 'balinese_strings.dart';

/// The Balinese language: an Aksara Bali letters layout and Balinese strings.
///
/// Balinese types directly (pangangge are characters of their own), so the
/// language brings no input stage.
final KeyboardLanguage balineseLanguage = KeyboardLanguage(
  id: 'ban-Bali',
  name: 'Balinese (Aksara Bali)',
  nativeName: 'ᬅᬓ᭄ᬱᬭ ᬩᬮᬶ',
  locales: const ['ban-Bali'],
  alphabet: 'ᬳᬦᬘᬭᬓᬤᬢᬲᬯᬮᬫᬕᬩᬝᬗᬧᬚᬬᬜᬅᬇᬉᬏᬑ',
  letters: balineseKeymap,
  strings: balineseStrings,
);
