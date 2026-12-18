import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Myanmar3 layout, in the logical order Myanmar is
/// typed: consonants first, then the medials and vowel signs that follow
/// them. The rest of the consonants, the independent vowels and the rare
/// signs are a long press away, grouped with the letter they belong to.
const Map<String, List<String>> burmeseAlternates = {
  'ဂ': ['ဃ'],
  'စ': ['ဇ', 'ဈ', 'ဉ'],
  'တ': ['ဋ', 'ဌ', 'ဍ', 'ဎ'],
  'န': ['ဏ'],
  'ထ': ['ဒ', 'ဓ'],
  'ဘ': ['ဗ'],
  'ရ': ['ယ'],
  'လ': ['ဠ'],
  'သ': ['ဟ'],
  'အ': ['ဝ'],
  'ိ': ['ဣ', 'ဤ'],
  'ီ': ['ု', 'ူ', 'ဥ', 'ဦ'],
  'ေ': ['ဲ', 'ဧ'],
  'ါ': ['ာ', 'ဩ', 'ဪ'],
  '္': ['ံ'],
  'း': ['၌', '၍', '၎', '၏'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: burmeseAlternates[key] ?? const []),
];

/// The Burmese letters layout: the Myanmar3 rows, left to right.
///
/// Burmese is written left to right and has no letter case, so there is no
/// Shift key. Its medials, vowel signs and the asat are ordinary characters
/// that follow the consonant they modify, so the layout types the script
/// directly and needs no composing stage. The period key types the Burmese
/// section sign `။`.
final LetterKeymap burmeseKeymap = LetterKeymap(
  name: 'Burmese',
  rows: [
    _keys(['ဆ', 'တ', 'န', 'မ', 'အ', 'ပ', 'က', 'င', 'သ', 'စ']),
    _keys(['ေ', 'ျ', 'ိ', '်', 'ါ', '့', 'ြ', '္', 'ီ', 'း']),
    _keys(['ဖ', 'ထ', 'ခ', 'လ', 'ဘ', 'ည', 'ရ', 'ှ', 'ွ', 'ဂ']),
  ],
  comma: const KeyBinding(
    action: KeyboardAction.character('၊'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('။'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
