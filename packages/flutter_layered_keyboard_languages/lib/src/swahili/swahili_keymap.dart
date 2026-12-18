import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Swahili types on the US layout; these are the vowel marks it uses in
/// names and loanwords.
const Map<String, String> swahiliAccents = {
  'a': 'àá',
  'e': 'éè',
  'i': 'íì',
  'o': 'óò',
  'u': 'úù',
};

/// The Swahili letters layout: US QWERTY with accented vowels on a long
/// press.
final LetterKeymap swahiliKeymap = LetterKeymap.fromStrings(
  name: 'Swahili',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(swahiliAccents),
);
