import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Hanacaraka order with the pangangge (vowel signs
/// and final consonants) and the adeg-adeg on the first row, as in Keyman's
/// `aksarabali_panlex` layout. The swara vowels, the remaining pangangge and
/// the wayah and swalalita forms of the consonants are a long press away.
const Map<String, List<String>> balineseAlternates = {
  'ᬳ': ['ᬅ', 'ᬆ'],
  'ᬶ': ['ᬷ', 'ᬇ', 'ᬈ'],
  'ᬸ': ['ᬹ', 'ᬉ', 'ᬊ'],
  'ᬾ': ['ᬿ', 'ᬏ', 'ᬐ'],
  'ᭀ': ['ᭁ', 'ᬑ', 'ᬒ'],
  'ᭂ': ['ᭃ'],
  'ᬂ': ['ᬀ', 'ᬁ'],
  '᭄': ['ᬵ', '᬴', 'ᬋ', 'ᬌ', 'ᬍ', 'ᬎ'],
  'ᬓ': ['ᬔ'],
  'ᬕ': ['ᬖ'],
  'ᬘ': ['ᬙ'],
  'ᬚ': ['ᬛ'],
  'ᬝ': ['ᬞ', 'ᬟ', 'ᬠ', 'ᬡ'],
  'ᬢ': ['ᬣ'],
  'ᬤ': ['ᬥ'],
  'ᬧ': ['ᬨ'],
  'ᬩ': ['ᬪ'],
  'ᬲ': ['ᬰ', 'ᬱ'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: balineseAlternates[key] ?? const []),
];

/// The Balinese letters layout: the Aksara Bali rows, left to right.
///
/// Balinese is written left to right and has no letter case, so there is no
/// Shift key. Its pangangge are ordinary characters that follow the letter
/// they modify, so the layout types the script directly and needs no composing
/// stage. The comma and period keys type the carik siki and carik kalih.
final LetterKeymap balineseKeymap = LetterKeymap(
  name: 'Balinese',
  rows: [
    _keys(['ᬶ', 'ᬸ', 'ᬾ', 'ᭀ', 'ᭂ', 'ᬂ', 'ᬃ', 'ᬄ', '᭄', 'ᬳ']),
    _keys(['ᬦ', 'ᬘ', 'ᬭ', 'ᬓ', 'ᬤ', 'ᬢ', 'ᬲ', 'ᬯ', 'ᬮ', 'ᬫ', 'ᬕ']),
    _keys(['ᬩ', 'ᬝ', 'ᬗ', 'ᬧ', 'ᬚ', 'ᬬ', 'ᬜ']),
  ],
  comma: const KeyBinding(
    action: KeyboardAction.character('᭞'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('᭟'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('᭚'), label: '᭚'),
      KeyAlternate(action: KeyboardAction.character('᭛'), label: '᭛'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
