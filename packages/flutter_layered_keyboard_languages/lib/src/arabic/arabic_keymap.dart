import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> arabicAccents = {
  'ا': 'أإآ',
  'و': 'ؤ',
  'ي': 'ئى',
  'ى': 'ئ',
  'ه': 'ة',
};

/// The Arabic letters layout: Arabic letters in their keyboard order, read
/// right to left, with hamza forms and the tashkeel marks on a long press.
///
/// The rows are in visual order (the layout tree itself stays left-to-right,
/// as everywhere in this package). The bottom action row and the symbols
/// layers are the US English layout's own, and digits on the symbols layer are
/// Western, as on common Arabic keyboards. The `لا` ligature key of hardware
/// layouts is not a separate key here; ل and ا sit in their usual places, and
/// the lam-alef forms are a long press on ل.
///
/// Arabic has no letter case, so there is no Shift key either, and the top row
/// carries no Western digit hints: AOSP, FlorisBoard and WMKeyboard Arabic
/// keyboards do the same.
final LetterKeymap arabicKeymap = LetterKeymap.fromStrings(
  name: 'Arabic',
  rows: const ['ضصثقفغعهخحجد', 'شسيبلاتنمكط', 'ذئءؤرىةوزظ'],
  alternates: {
    ...letterAlternates(arabicAccents),
    // The tashkeel marks, on the letters Arabic 101 puts them on. They are
    // explicit entries: a lone combining mark is one grapheme cluster of its
    // own, never a letter to split.
    'ض': const ['\u064E'],
    'ص': const ['\u064B'],
    'ث': const ['\u064F'],
    'ق': const ['\u064C'],
    'ش': const ['\u0650'],
    'س': const ['\u064D'],
    'ء': const ['\u0652'],
    'ذ': const ['\u0651'],
    'ل': const ['لا', 'لأ', 'لإ', 'لآ'],
  },
  comma: const KeyBinding(
    action: KeyboardAction.character('،'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('؟'), label: '؟'),
      KeyAlternate(action: KeyboardAction.character('؛'), label: '؛'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
      KeyAlternate(action: KeyboardAction.character('ـ'), label: 'ـ'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('.'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('؟'), label: '؟'),
      KeyAlternate(action: KeyboardAction.character('،'), label: '،'),
      KeyAlternate(action: KeyboardAction.character('؛'), label: '؛'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
      KeyAlternate(action: KeyboardAction.character('ـ'), label: 'ـ'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
