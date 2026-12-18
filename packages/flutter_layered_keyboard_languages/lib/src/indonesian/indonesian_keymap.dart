import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Indonesian types on the US layout; these are the loanword vowels it
/// actually uses, `é` above all.
const Map<String, String> indonesianAccents = {
  'a': 'àá',
  'e': 'éèê',
  'i': 'íì',
  'o': 'óò',
  'u': 'úù',
};

/// The Indonesian letters layout: US QWERTY with loanword accents on a long
/// press.
final LetterKeymap indonesianKeymap = LetterKeymap.fromStrings(
  name: 'Indonesian',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(indonesianAccents),
);
