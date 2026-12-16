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
/// right to left, with hamza forms on a long press.
///
/// The rows are in visual order (the layout tree itself stays left-to-right,
/// as everywhere in this package). The bottom action row and the symbols
/// layers are the US English layout's own, and digits on the symbols layer are
/// Western, as on common Arabic keyboards. The `لا` ligature key of hardware
/// layouts is not a separate key here; ل and ا sit in their usual places.
///
/// Arabic has no letter case, so there is no Shift key either, and the top row
/// carries no Western digit hints: AOSP, FlorisBoard and WMKeyboard Arabic
/// keyboards do the same.
final LetterKeymap arabicKeymap = LetterKeymap.fromStrings(
  name: 'Arabic',
  rows: const ['ضصثقفغعهخحج', 'شسيبلاتنمكط', 'ذءؤرىةوزظد'],
  alternates: letterAlternates(arabicAccents),
  hasShiftKey: false,
  showDigitHints: false,
);
