import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Hebrew letters layout: the standard Hebrew rows, right to left.
///
/// The rows are in visual order, like Arabic's. Hebrew has no letter case, so
/// there is no Shift key, and the top row carries no Western digit hints. The
/// geresh forms of `ג`, `ז` and `צ` are a long press away.
final LetterKeymap hebrewKeymap = LetterKeymap.fromStrings(
  name: 'Hebrew',
  rows: const ['קראטוןםפ', 'שדגכעיחלךף', 'זסבהנמצתץ'],
  alternates: const {
    'ג': ['ג׳'],
    'ז': ['ז׳'],
    'צ': ['צ׳'],
  },
  comma: const KeyBinding(
    action: KeyboardAction.character(','),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('׳'), label: '׳'),
      KeyAlternate(action: KeyboardAction.character('״'), label: '״'),
      KeyAlternate(action: KeyboardAction.character('₪'), label: '₪'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('.'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('׳'), label: '׳'),
      KeyAlternate(action: KeyboardAction.character('״'), label: '״'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
