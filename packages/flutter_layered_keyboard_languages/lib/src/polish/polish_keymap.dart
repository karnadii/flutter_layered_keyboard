import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> polishAccents = {
  'a': 'ą',
  'c': 'ć',
  'e': 'ę',
  'l': 'ł',
  'n': 'ń',
  'o': 'ó',
  's': 'ś',
  'z': 'żź',
};

/// The Polish letters layout: US QWERTY with the Polish diacritics on a long
/// press.
final LetterKeymap polishKeymap = LetterKeymap.fromStrings(
  name: 'Polish',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(polishAccents),
);
