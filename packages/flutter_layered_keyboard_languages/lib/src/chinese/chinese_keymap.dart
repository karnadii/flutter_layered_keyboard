import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Chinese pinyin layout: US QWERTY, composed into tone-marked pinyin by
/// the language's pinyin stage.
///
/// The digits are tone keys, so the top row carries no digit hints, and
/// pinyin has no case, so there is no Shift key.
final LetterKeymap chineseKeymap = LetterKeymap.fromStrings(
  name: 'Chinese (Pinyin)',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: const {
    'v': ['ü'],
  },
  hasShiftKey: false,
  showDigitHints: false,
);
