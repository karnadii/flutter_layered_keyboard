import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> germanAccents = {
  'a': 'äàáâ',
  'e': 'ëéèê',
  'i': 'ïíìî',
  'o': 'öòóô',
  'u': 'üùúû',
  'y': 'ýÿ',
};

/// The German letters layout: QWERTZ letter order, with `ü`, `ö`, `ä` and `ß`
/// as keys of their own and accented vowels on a long press.
///
/// Punctuation keys keep their US positions in this first version; German
/// hardware moves several of them, which a native review should settle.
final LetterKeymap germanKeymap = LetterKeymap.fromStrings(
  name: 'German (QWERTZ)',
  rows: const ['qwertzuiopü', 'asdfghjklöä', 'yxcvbnmß'],
  alternates: letterAlternates(germanAccents),
);
