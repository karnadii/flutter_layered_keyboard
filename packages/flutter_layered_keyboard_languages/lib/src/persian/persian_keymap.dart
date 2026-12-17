import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> persianAccents = {
  'ا': 'آأإء',
  'ه': 'ة',
  'و': 'ؤ',
  'ی': 'ئ',
};

/// The Persian letters layout: the ISIRI 9147 rows, left to right, with
/// Persian `ی` and `ک`, `ژ` in the bottom row and hamza forms on a long press.
///
/// The rows are in visual order, like Arabic's. Persian has no letter case, so
/// there is no Shift key, and the top row carries no Western digit hints.
final LetterKeymap persianKeymap = LetterKeymap.fromStrings(
  name: 'Persian',
  rows: const ['ضصثقفغعهخحجچ', 'شسیبلاتنمکگ', 'ظطزرذدپوژ'],
  alternates: {
    ...letterAlternates(persianAccents),
    // The half-space (ZWNJ) joins a prefix or suffix to the word.
    'ی': const ['ئ', '\u200c'],
  },
  hasShiftKey: false,
  showDigitHints: false,
);
