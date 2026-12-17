import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Thai Kedmanee layout, four rows because letters
/// share the number row with the digits on a Thai keyboard. The rest of the
/// consonant pairs, the tone marks and the vowel forms are a long press away.
const Map<String, List<String>> thaiAlternates = {
  'ุ': ['ู'],
  'ี': ['์'],
  'ั': ['็', 'ํ'],
  'ิ': ['ฺ'],
  'ร': ['ฤ'],
  'ล': ['ฦ', 'ฬ'],
  'ย': ['ญ'],
  'ข': ['ฃ'],
  'ค': ['ฅ', 'ฆ'],
  'ช': ['ฉ', 'ฌ'],
  'ถ': ['ฐ'],
  'ท': ['ฑ', 'ธ', 'ฒ'],
  'น': ['ณ'],
  'ด': ['ฎ', 'โ'],
  'ต': ['ฏ'],
  'ส': ['ศ', 'ษ'],
  'อ': ['ฮ'],
  'ว': ['ซ'],
  '้': ['๊'],
  '่': ['๋'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: thaiAlternates[key] ?? const []),
];

/// The Thai letters layout: the Kedmanee rows, left to right.
///
/// Thai is written left to right and has no letter case, so there is no Shift
/// key. Its vowel signs and tone marks are ordinary characters that follow the
/// consonant they modify, so the layout types the script directly and needs no
/// composing stage.
final LetterKeymap thaiKeymap = LetterKeymap(
  name: 'Thai',
  rows: [
    _keys(['ๅ', 'ภ', 'ถ', 'ุ', 'ึ', 'ค', 'ต', 'จ', 'ข', 'ช']),
    _keys(['ๆ', 'ไ', 'ำ', 'พ', 'ะ', 'ั', 'ี', 'ร', 'น', 'ย', 'บ', 'ล']),
    _keys(['ฟ', 'ห', 'ก', 'ด', 'เ', '้', '่', 'า', 'ส', 'ว', 'ง']),
    _keys(['ผ', 'ป', 'แ', 'อ', 'ิ', 'ื', 'ท', 'ม', 'ใ', 'ฝ']),
  ],
  comma: const KeyBinding(action: KeyboardAction.character(',')),
  period: const KeyBinding(action: KeyboardAction.character('.')),
  hasShiftKey: false,
  showDigitHints: false,
);
