import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'lao_keymap.dart';
import 'lao_strings.dart';

/// The Lao language: a Lao letters layout and Lao strings.
///
/// Lao types directly (vowel signs and tone marks are characters of their
/// own), so the language brings no input stage.
final KeyboardLanguage laoLanguage = KeyboardLanguage(
  id: 'lo',
  name: 'Lao',
  nativeName: 'ລາວ',
  locales: const ['lo'],
  alphabet: 'ກຂຄງຈສຊຍດຕຖທນບປຜຝພຟມຢຣລວຫອຮ',
  letters: laoKeymap,
  strings: laoStrings,
);
