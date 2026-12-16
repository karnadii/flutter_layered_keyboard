import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Korean letters layout: Hangul jamo in the standard two-set (두벌식)
/// positions of the US rows, as in FlorisBoard's Korean layout and AOSP's
/// Korean keyboard.
///
/// The keys type compatibility jamo; composing them into syllables is
/// the Hangul stage's job, not the layout's. Shift gives the double consonants
/// and double vowels (`ㅂ` → `ㅃ`, `ㅐ` → `ㅒ`), as on a physical Korean
/// keyboard. The keys carry no long-press alternates of their own: the top row
/// keeps the US digit hints, as Korean phone keyboards do.
final LetterKeymap koreanKeymap = LetterKeymap.fromStrings(
  name: 'Korean',
  rows: const ['ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ', 'ㅁㄴㅇㄹㅎㅗㅓㅏㅣ', 'ㅋㅌㅊㅍㅠㅜㅡ'],
  shifted: const {
    'ㅂ': 'ㅃ',
    'ㅈ': 'ㅉ',
    'ㄷ': 'ㄸ',
    'ㄱ': 'ㄲ',
    'ㅅ': 'ㅆ',
    'ㅐ': 'ㅒ',
    'ㅔ': 'ㅖ',
  },
);
