import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> portugueseAccents = {
  'a': 'àáâãä',
  'c': 'ç',
  'e': 'éèêë',
  'i': 'íìîï',
  'o': 'óòôõö',
  'u': 'úùûü',
};

/// The Portuguese letters layout: QWERTY with `ç` at the end of the home row
/// and accented vowels (including `ã` and `õ`) on a long press.
final LetterKeymap portugueseKeymap = LetterKeymap.fromStrings(
  name: 'Portuguese',
  rows: const ['qwertyuiop', 'asdfghjklç', 'zxcvbnm'],
  alternates: letterAlternates(portugueseAccents),
);
