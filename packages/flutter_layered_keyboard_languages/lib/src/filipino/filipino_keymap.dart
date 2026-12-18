import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Filipino types on the US layout; these are the Spanish vowels it keeps in
/// loanwords, and `ñ` above all.
const Map<String, String> filipinoAccents = {
  'a': 'áàâ',
  'e': 'éèê',
  'i': 'íìî',
  'n': 'ñ',
  'o': 'óòô',
  'u': 'úùû',
};

/// The Filipino letters layout: US QWERTY with Spanish accents on a long
/// press.
final LetterKeymap filipinoKeymap = LetterKeymap.fromStrings(
  name: 'Filipino',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(filipinoAccents),
);
