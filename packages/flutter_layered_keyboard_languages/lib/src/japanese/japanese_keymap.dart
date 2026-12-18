import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Japanese romaji layout: US QWERTY, composed into kana by the
/// language's romaji stage.
///
/// The punctuation keys type Japanese punctuation, with the ASCII marks and
/// the kana marks a long press away. Romaji has no case, so there is no Shift
/// key.
final LetterKeymap japaneseKeymap = LetterKeymap.fromStrings(
  name: 'Japanese (Romaji)',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  comma: const KeyBinding(
    action: KeyboardAction.character('、'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('「'), label: '「'),
      KeyAlternate(action: KeyboardAction.character('」'), label: '」'),
      KeyAlternate(action: KeyboardAction.character('・'), label: '・'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('。'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('ー'), label: 'ー'),
      KeyAlternate(action: KeyboardAction.character('？'), label: '？'),
      KeyAlternate(action: KeyboardAction.character('！'), label: '！'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
);
