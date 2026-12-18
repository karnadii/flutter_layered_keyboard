import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the NiDA Khmer layout: the vowel signs and the coeng
/// on the first two rows, the commonest consonants on the last. The rest of
/// the consonants, the independent vowels and the diacritics are a long press
/// away, grouped with the sign they belong to.
const Map<String, List<String>> khmerAlternates = {
  'ិ': ['ី', 'ឹ', 'ឺ', 'ឥ', 'ឦ'],
  'ុ': ['ូ', 'ួ', 'ើ', 'ឿ', 'ៀ', 'ឧ', 'ឩ', 'ឪ', 'ឫ', 'ឬ', 'ឭ', 'ឮ'],
  'េ': ['ែ', 'ៃ', 'ោ', 'ៅ', 'ឯ', 'ឰ', 'ឱ', 'ឲ', 'ឳ'],
  'ំ': ['ះ', 'ៈ'],
  '្': ['៉', '៊', '់', '៌', '៍', '៎', '៏', '័'],
  'យ': ['ញ'],
  'ដ': ['ឋ', 'ឌ', 'ឍ', 'ណ'],
  'ថ': ['ធ'],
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
    _keys(['ា', 'ិ', 'ុ', 'េ', 'ំ', '្', 'ក', 'ខ', 'គ', 'ឃ', 'ង']),
    _keys(['ច', 'ឆ', 'ជ', 'ឈ', 'ដ', 'ត', 'ថ', 'ទ', 'ន', 'ប', 'ផ']),
    _keys(['ព', 'ភ', 'ម', 'យ', 'រ', 'ល', 'វ', 'ស', 'ហ', 'ឡ', 'អ']),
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
