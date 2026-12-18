import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Italian types on the QWERTY layout; each vowel keeps its grave accent
/// first, the one Italian orthography uses most, followed by the acute and
/// the marks of loanwords.
const Map<String, String> italianAccents = {
  'a': 'àáâä',
  'e': 'èéêë',
  'i': 'ìíîï',
  'o': 'òóôö',
  'u': 'ùúûü',
};

/// The Italian letters layout: QWERTY with accented vowels on a long press.
final LetterKeymap italianKeymap = LetterKeymap.fromStrings(
  name: 'Italian',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(italianAccents),
);
