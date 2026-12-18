import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Urdu's extra letters share keys with their closest relatives: the standard
/// layout reaches them with Shift, and a long press here.
const Map<String, String> urduAccents = {
  'د': 'ڈذ',
  'ت': 'ثۃ',
  'ر': 'ڑزژ',
  'ہ': 'ۂء',
  'و': 'ؤ',
  'ی': 'ئ',
  'ن': 'ں',
  'ک': 'گ',
  'ج': 'چ',
  'ح': 'خ',
  'ط': 'ظ',
  'ص': 'ض',
  'ے': 'ۓ',
  'ا': 'آ',
};

/// The Urdu letters layout: the standard Urdu rows, right to left, with the
/// extra letters on a long press.
///
/// The rows are in visual order, like Arabic's. Urdu has no letter case, so
/// there is no Shift key, and the top row carries no Western digit hints.
final LetterKeymap urduKeymap = LetterKeymap.fromStrings(
  name: 'Urdu',
  rows: const ['طصھدٹپتبجح', 'مورنلہاکی', 'قفےسشغع'],
  alternates: {
    ...letterAlternates(urduAccents),
    // Diacritics are explicit entries: each is a lone combining mark, one
    // grapheme cluster of its own.
    'ھ': const ['\u0670', '\u064B'],
  },
  comma: const KeyBinding(
    action: KeyboardAction.character('،'),
    alternates: [
      // The half-space (ZWNJ) joins a prefix or suffix to the word; its label
      // is visible because the character itself is not.
      KeyAlternate(label: 'ZWNJ', action: KeyboardAction.character('\u200c')),
      KeyAlternate(action: KeyboardAction.character('؟'), label: '؟'),
      KeyAlternate(action: KeyboardAction.character('؛'), label: '؛'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('۔'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('؟'), label: '؟'),
      KeyAlternate(action: KeyboardAction.character('،'), label: '،'),
      KeyAlternate(action: KeyboardAction.character('؛'), label: '؛'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
