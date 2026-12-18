import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Malay types on the US layout; these are the loanword vowels it uses.
const Map<String, String> malayAccents = {
  'a': 'àá',
  'e': 'éèê',
  'i': 'íì',
  'o': 'óò',
  'u': 'úù',
};

/// The Malay letters layout: US QWERTY with loanword accents on a long press.
final LetterKeymap malayKeymap = LetterKeymap.fromStrings(
  name: 'Malay',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(malayAccents),
);
