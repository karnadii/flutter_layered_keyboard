import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Gurmukhi InScript order: matras on the first two
/// rows, and the vowel carriers, the bindi and tippi with the commonest
/// consonants on the last. Everything else the script needs is a long press
/// away: the aspirated and nasal consonants, the independent vowels on their
/// matras, the nukta forms and the sacred `ੴ`.
///
/// The nukta forms are the decomposed sequences (`ਸ` + `\u0A3C`): Gurmukhi's
/// precomposed nukta letters are composition exclusions, so these sequences
/// are already their NFC forms.
const Map<String, List<String>> punjabiAlternates = {
  'ੌ': ['ਔ'],
  'ੈ': ['ਐ'],
  'ਾ': ['ਆ'],
  'ੀ': ['ਈ'],
  'ੂ': ['ਊ'],
  'ਬ': ['ਭ'],
  'ਗ': ['ਘ', 'ਙ', 'ਗ\u0A3C'],
  'ਦ': ['ਧ'],
  'ਜ': ['ਝ', 'ਞ', 'ਜ\u0A3C'],
  'ਡ': ['ਢ'],
  'ੋ': ['ਓ'],
  'ੇ': ['ਏ'],
  '੍': ['\u0A3C', 'ਃ'],
  'ਿ': ['ਇ'],
  'ੁ': ['ਉ'],
  'ਪ': ['ਫ', 'ਫ\u0A3C'],
  'ਕ': ['ਖ', 'ਖ\u0A3C'],
  'ਤ': ['ਥ'],
  'ਚ': ['ਛ'],
  'ਟ': ['ਠ'],
  'ੰ': ['ੱ'],
  'ਂ': ['ਃ'],
  'ਲ': ['ਲ\u0A3C'],
  'ਸ': ['ਸ\u0A3C'],
  'ੳ': ['ੴ'],
};

/// One row of single-character keys with their alternates.
///
/// The rows are built key by key rather than with [LetterKeymap.fromStrings]:
/// a row starting with matras would otherwise cluster the combining marks
/// together into one grapheme.
List<LetterKey> _keys(List<String> row) => [
  for (final key in row)
    LetterKey(key, alternates: punjabiAlternates[key] ?? const []),
];

/// The Punjabi letters layout: the Gurmukhi InScript rows, left to right.
///
/// Gurmukhi is written left to right, and its matras are ordinary characters
/// that follow the consonant they modify, so the layout types the script
/// directly and needs no composing stage. The period key types the danda `।`.
final LetterKeymap punjabiKeymap = LetterKeymap(
  name: 'Punjabi',
  rows: [
    _keys(const ['ੌ', 'ੈ', 'ਾ', 'ੀ', 'ੂ', 'ਬ', 'ਹ', 'ਗ', 'ਦ', 'ਜ', 'ਡ', 'ੜ']),
    _keys(const ['ੋ', 'ੇ', '੍', 'ਿ', 'ੁ', 'ਪ', 'ਰ', 'ਕ', 'ਤ', 'ਚ', 'ਟ', 'ਣ']),
    _keys(const ['ੰ', 'ਂ', 'ਮ', 'ਨ', 'ਵ', 'ਲ', 'ਸ', 'ਯ', 'ੳ', 'ਅ', 'ੲ']),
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
