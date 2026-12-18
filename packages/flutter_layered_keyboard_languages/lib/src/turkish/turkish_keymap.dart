import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> turkishAccents = {
  'a': 'â',
  'c': 'ç',
  'g': 'ğ',
  'i': 'î',
  'ı': 'î',
  'o': 'ö',
  's': 'ş',
  'u': 'üû',
};

/// Letters whose uppercase is not the default one.
///
/// Turkish casing is not locale-free: `i` uppercases to `İ`, and dotless `ı`
/// to `I`.
const Map<String, String> turkishShifted = {'i': 'İ', 'ı': 'I'};

/// The Turkish letters layout: the Turkish QWERTY rows with `ğ`, `ü`, `ş`,
/// `ı`, `ö` and `ç`, circumflexed vowels on a long press and Turkish casing.
final LetterKeymap turkishKeymap = LetterKeymap.fromStrings(
  name: 'Turkish',
  rows: const ['qwertyuıopğü', 'asdfghjklşi', 'zxcvbnmöç'],
  alternates: letterAlternates(turkishAccents),
  shifted: turkishShifted,
);
