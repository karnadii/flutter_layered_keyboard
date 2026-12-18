import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'marathi_keymap.dart';
import 'marathi_strings.dart';

/// The Marathi language: a Devanagari letters layout and Marathi strings.
///
/// Devanagari types directly (matras and virama are characters of their own),
/// so the language brings no input stage.
final KeyboardLanguage marathiLanguage = KeyboardLanguage(
  id: 'mr',
  name: 'Marathi',
  nativeName: 'मराठी',
  locales: const ['mr'],
  alphabet: 'अआइईउऊऋॠएऐओऔऍॲऑकखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसहळ',
  letters: marathiKeymap,
  strings: marathiStrings,
);
