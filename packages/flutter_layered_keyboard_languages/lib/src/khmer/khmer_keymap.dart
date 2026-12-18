import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the standard NiDA Khmer layout (matching AOSP /
/// OpenBoard). The shifted NiDA consonants, vowels, independent vowels and
/// diacritics sit on their standard NiDA keys as long-press alternates.
const Map<String, List<String>> khmerAlternates = {
  'ឆ': ['ឈ'],
  'ឹ': ['ឺ'],
  'េ': ['ែ'],
  'រ': ['ឬ', 'ឫ'],
  'ត': ['ទ'],
  'យ': ['ួ'],
  'ុ': ['ូ'],
  'ិ': ['ី', 'ឥ', 'ឦ'],
  'ោ': ['ៅ'],
  'ផ': ['ភ'],
  'ៀ': ['ឿ'],
  'ឪ': ['ឰ', 'ឧ', 'ឱ', 'ឲ', 'ឳ', 'ឩ', 'ឨ'],
  'ា': ['ាំ'],
  'ស': ['ៃ'],
  'ដ': ['ឌ'],
  'ថ': ['ធ'],
  'ង': ['អ'],
  'ហ': ['ះ', 'ៈ'],
  '្': ['ញ', '៌', '៍', '៎', '៏', '័'],
  'ក': ['គ'],
  'ល': ['ឡ'],
  'ើ': ['ោះ'],
  '់': ['៉'],
  'ឮ': ['ឯ', 'ឭ'],
  'ឋ': ['ឍ'],
  'ខ': ['ឃ'],
  'ច': ['ជ'],
  'វ': ['េះ'],
  'ប': ['ព'],
  'ន': ['ណ'],
  'ម': ['ំ'],
  'ុំ': ['ុះ'],
  '។': ['៕'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: khmerAlternates[key] ?? const []),
];

/// The Khmer letters layout: the NiDA rows, left to right.
///
/// Khmer is written left to right and has no letter case, so there is no Shift
/// key. Its vowel signs and diacritics are ordinary characters that follow the
/// consonant they modify, so the layout types the script directly and needs no
/// composing stage. The coeng is a key of its own, and the period key types the
/// Khmer khan `។`.
final LetterKeymap khmerKeymap = LetterKeymap(
  name: 'Khmer',
  rows: [
    _keys(['ឆ', 'ឹ', 'េ', 'រ', 'ត', 'យ', 'ុ', 'ិ', 'ោ', 'ផ', 'ៀ', 'ឪ']),
    _keys(['ា', 'ស', 'ដ', 'ថ', 'ង', 'ហ', '្', 'ក', 'ល', 'ើ', '់', 'ឮ']),
    _keys(['ឋ', 'ខ', 'ច', 'វ', 'ប', 'ន', 'ម', 'ុំ', '។', '៊']),
  ],
  comma: const KeyBinding(
    action: KeyboardAction.character(','),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('ៗ'), label: 'ៗ'),
      KeyAlternate(action: KeyboardAction.character('៛'), label: '៛'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('។'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('៕'), label: '៕'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
