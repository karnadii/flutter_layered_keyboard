import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Bengali InScript layout: matras on the first two
/// rows and the commonest consonants on the last. The rest of the script's
/// letters, the independent vowels, the nukta forms and the common conjuncts
/// are a long press away.
const Map<String, List<String>> bengaliAlternates = {
  'ৌ': ['ঔ'],
  'ৈ': ['ঐ'],
  'া': ['আ', 'অ'],
  'ী': ['ঈ'],
  'ূ': ['ঊ'],
  'ো': ['ও'],
  'ে': ['এ'],
  '্': ['্র', 'র্', 'জ্ঞ', 'ত্র', 'ক্ষ', 'শ্র', '\u09BC'],
  'ি': ['ই'],
  'ু': ['উ', 'ঋ', 'ৃ'],
  'ং': ['ঁ', 'ঃ'],
  'ব': ['ভ'],
  'গ': ['ঘ', 'ঙ'],
  'দ': ['ধ'],
  'জ': ['ঝ', 'ঞ'],
  'ড': ['ঢ', 'ড়', 'ঢ়'],
  'প': ['ফ'],
  'ক': ['খ'],
  'ত': ['থ', 'ৎ'],
  'চ': ['ছ'],
  'ট': ['ঠ'],
  'ন': ['ণ'],
  'স': ['শ', 'ষ'],
  'য': ['য়'],
};

/// One row of keys with their alternates, each key spelled out so that
/// multi-character graphemes like `য়` stay whole.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: bengaliAlternates[key] ?? const []),
];

/// The Bengali letters layout: the Bangla InScript rows, left to right.
///
/// Bengali is written left to right, and its matras are ordinary characters
/// that follow the consonant they modify, so the layout types the script
/// directly and needs no composing stage. The period key types the danda `।`.
final LetterKeymap bengaliKeymap = LetterKeymap(
  name: 'Bengali',
  rows: [
    _keys(['ৌ', 'ৈ', 'া', 'ী', 'ূ', 'ব', 'হ', 'গ', 'দ', 'জ', 'ড']),
    _keys(['ো', 'ে', '্', 'ি', 'ু', 'প', 'র', 'ক', 'ত', 'চ', 'ট']),
    _keys(['ং', 'ম', 'ন', 'য', 'ল', 'স']),
  ],
  comma: const KeyBinding(
    action: KeyboardAction.character(','),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('।'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('॥'), label: '॥'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
