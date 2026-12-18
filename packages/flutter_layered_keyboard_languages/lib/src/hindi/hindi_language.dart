import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'hindi_keymap.dart';
import 'hindi_strings.dart';

/// The Hindi language: a Devanagari letters layout and Hindi strings.
///
/// Devanagari types directly (matras and virama are characters of their own),
/// so the language brings no input stage.
final KeyboardLanguage hindiLanguage = KeyboardLanguage(
  id: 'hi',
  name: 'Hindi',
  nativeName: 'हिन्दी',
  locales: const ['hi'],
  alphabet: 'अआइईउऊऋएऐओऔकखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसह',
  letters: hindiKeymap,
  strings: hindiStrings,
);
