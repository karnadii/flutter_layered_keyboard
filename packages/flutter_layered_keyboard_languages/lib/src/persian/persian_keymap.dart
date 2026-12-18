import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> persianAccents = {
  'ا': 'آأإء',
  'ه': 'ۀة',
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
    // Common diacritics, as explicit entries: a lone combining mark is one
    // grapheme cluster and must not be split with a letter.
    'ص': const ['\u064B'],
    'ذ': const ['\u0651'],
    'ض': const ['\u064E'],
    'ث': const ['\u064F'],
    'ش': const ['\u0650'],
  },
  comma: const KeyBinding(
    action: KeyboardAction.character('،'),
    alternates: [
      // The half-space (ZWNJ) joins a prefix or suffix to the word; its label
      // is visible because the character itself is not.
      KeyAlternate(label: 'نیم', action: KeyboardAction.character('\u200c')),
      KeyAlternate(action: KeyboardAction.character('؟'), label: '؟'),
      KeyAlternate(action: KeyboardAction.character('؛'), label: '؛'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('«'), label: '«'),
      KeyAlternate(action: KeyboardAction.character('»'), label: '»'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('.'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('؟'), label: '؟'),
      KeyAlternate(action: KeyboardAction.character('،'), label: '،'),
      KeyAlternate(action: KeyboardAction.character('؛'), label: '؛'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
      KeyAlternate(action: KeyboardAction.character('«'), label: '«'),
      KeyAlternate(action: KeyboardAction.character('»'), label: '»'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
