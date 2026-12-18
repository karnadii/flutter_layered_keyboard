import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Tamil InScript layout, keeping each consonant on
/// one key. The independent vowels, the rare `ங` and the grantha letters are a
/// long press away.
const Map<String, List<String>> tamilAlternates = {
  'ௌ': ['ஔ'],
  'ை': ['ஐ'],
  'ா': ['ஆ'],
  'ீ': ['ஈ'],
  'ூ': ['ஊ'],
  'ோ': ['ஓ', 'ஒ', 'ொ'],
  'ே': ['ஏ'],
  '்': ['அ'],
  'ி': ['இ'],
  'ு': ['உ'],
  'ெ': ['எ'],
  'ஹ': ['ங'],
  'க': ['ங'],
  'ஸ': ['ஷ', 'ஶ', 'ஸ்ரீ', 'க்ஷ'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: tamilAlternates[key] ?? const []),
];

/// The Tamil letters layout: the InScript rows, left to right.
///
/// Tamil is written left to right, and its vowel signs are ordinary characters
/// that follow the consonant they modify, so the layout types the script
/// directly and needs no composing stage.
final LetterKeymap tamilKeymap = LetterKeymap(
  name: 'Tamil',
  rows: [
    _keys(['ௌ', 'ை', 'ா', 'ீ', 'ூ', 'ப', 'ஹ', 'க', 'த', 'ஜ', 'ட', 'ஞ']),
    _keys(['ோ', 'ே', '்', 'ி', 'ு', 'ண', 'ர', 'ன', 'ற', 'ச', 'ள']),
    _keys(['ெ', 'ம', 'ந', 'வ', 'ல', 'ழ', 'ஸ', 'ய', 'ஃ']),
  ],
  hasShiftKey: false,
  showDigitHints: false,
);
