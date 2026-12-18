import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Unicode logical-order layout of Aksara Jawa
/// (SNI 9048:2021, as in Keyman's `basic_kbdjav`): the sandhangan and the
/// pangkon on the first row, then the nglegena consonants and swara vowels in
/// QWERTY-phonetic order. The aksara murda and mahaprana forms sit on their
/// base letters, and the rekan and the remaining sandhangan on the pangkon.
const Map<String, List<String>> javaneseAlternates = {
  'ꦤ': ['ꦟ'],
  'ꦏ': ['ꦑ'],
  'ꦠ': ['ꦡ'],
  'ꦱ': ['ꦯ', 'ꦰ'],
  'ꦥ': ['ꦦ'],
  'ꦚ': ['ꦘ'],
  'ꦒ': ['ꦓ'],
  'ꦧ': ['ꦨ'],
  'ꦕ': ['ꦖ'],
  'ꦢ': ['ꦣ'],
  'ꦝ': ['ꦞ'],
  'ꦛ': ['ꦜ'],
  'ꦗ': ['ꦙ'],
  'ꦫ': ['ꦬ'],
  '꧀': ['꦳', 'ꦴ', 'ꦷ', 'ꦹ', 'ꦽ', 'ꦻ'],
  'ꦄ': ['ꦄꦼ'],
  'ꦊ': ['ꦋ'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: javaneseAlternates[key] ?? const []),
];

/// The Javanese letters layout: the Aksara Jawa rows, left to right.
///
/// Javanese is written left to right and has no letter case, so there is no
/// Shift key. Its sandhangan are ordinary characters that follow the letter
/// they modify, so the layout types the script directly and needs no composing
/// stage. The comma and period keys type the pada lingsa and pada lungsi.
final LetterKeymap javaneseKeymap = LetterKeymap(
  name: 'Javanese',
  rows: [
    _keys(['ꦶ', 'ꦸ', 'ꦺ', 'ꦺꦴ', 'ꦼ', 'ꦂ', 'ꦁ', 'ꦃ', 'ꦿ', 'ꦾ', '꧀']),
    _keys(['ꦮ', 'ꦫ', 'ꦠ', 'ꦪ', 'ꦥ', 'ꦝ', 'ꦉ', 'ꦊ', 'ꦄ', 'ꦆ', 'ꦈ']),
    _keys(['ꦱ', 'ꦢ', 'ꦒ', 'ꦲ', 'ꦗ', 'ꦏ', 'ꦭ', 'ꦛ', 'ꦌ', 'ꦎ']),
    _keys(['ꦚ', 'ꦔ', 'ꦕ', 'ꦧ', 'ꦤ', 'ꦩ']),
  ],
  comma: const KeyBinding(
    action: KeyboardAction.character('꧈'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('꧋'), label: '꧋'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('꧉'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('꧊'), label: '꧊'),
      KeyAlternate(action: KeyboardAction.character('꧇'), label: '꧇'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
