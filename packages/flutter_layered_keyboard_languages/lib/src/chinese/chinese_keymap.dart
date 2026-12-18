import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Chinese pinyin layout: US QWERTY, composed into tone-marked pinyin by
/// the language's pinyin stage.
///
/// The digits are tone keys, so the top row shows digit hints for them: a
/// long press on a letter types its digit. The tone-marked vowels are also a
/// long press away, so a syllable can be typed directly as well. Pinyin has no
/// case, so there is no Shift key.
final LetterKeymap chineseKeymap = LetterKeymap.fromStrings(
  name: 'Chinese (Pinyin)',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: const {
    'a': ['ā', 'á', 'ǎ', 'à'],
    'e': ['ē', 'é', 'ě', 'è'],
    'i': ['ī', 'í', 'ǐ', 'ì'],
    'o': ['ō', 'ó', 'ǒ', 'ò'],
    'u': ['ū', 'ú', 'ǔ', 'ù', 'ü'],
    'v': ['ü', 'ǖ', 'ǘ', 'ǚ', 'ǜ'],
  },
  comma: const KeyBinding(
    action: KeyboardAction.character('，'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('、'), label: '、'),
      KeyAlternate(action: KeyboardAction.character('；'), label: '；'),
      KeyAlternate(action: KeyboardAction.character('：'), label: '：'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('。'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('？'), label: '？'),
      KeyAlternate(action: KeyboardAction.character('！'), label: '！'),
      KeyAlternate(action: KeyboardAction.character('……'), label: '……'),
      KeyAlternate(action: KeyboardAction.character('《'), label: '《'),
      KeyAlternate(action: KeyboardAction.character('》'), label: '》'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: true,
);
