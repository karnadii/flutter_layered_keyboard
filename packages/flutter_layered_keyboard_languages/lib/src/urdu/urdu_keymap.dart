import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Urdu's extra letters share keys with their closest relatives: the standard
/// layout reaches them with Shift, and a long press here.
const Map<String, String> urduAccents = {
  'ط': 'ظ',
  'ص': 'ض',
  'ھ': 'ذ',
  'د': 'ڈ',
  'ٹ': 'ث',
  'ت': 'ۃ',
  'ج': 'چ',
  'ح': 'خ',
  'م': 'ژ',
  'و': 'ز',
  'ر': 'ڑ',
  'ن': 'ں',
  'ل': 'ۂ',
  'ہ': 'ء',
  'ا': 'آ',
  'ک': 'گ',
  'ی': 'ي',
  'ے': 'ۓ',
  'ف': '\u200c',
  'ش': 'ؤ',
  'غ': 'ئ',
};

/// The Urdu letters layout: the standard Urdu rows, right to left, with the
/// extra letters on a long press and a half-space on ف.
///
/// The rows are in visual order, like Arabic's. Urdu has no letter case, so
/// there is no Shift key, and the top row carries no Western digit hints.
final LetterKeymap urduKeymap = LetterKeymap.fromStrings(
  name: 'Urdu',
  rows: const ['طصھدٹپتبجح', 'مورنلہاکی', 'قفےسشغع'],
  alternates: letterAlternates(urduAccents),
  hasShiftKey: false,
  showDigitHints: false,
);
