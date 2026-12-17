import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The Hebrew letters layout: the standard Hebrew rows, right to left.
///
/// The rows are in visual order, like Arabic's. Hebrew has no letter case, so
/// there is no Shift key, and the top row carries no Western digit hints.
final LetterKeymap hebrewKeymap = LetterKeymap.fromStrings(
  name: 'Hebrew',
  rows: const ['קראטוןםפ', 'שדגכעיחלךף', 'זסבהנמצתץ'],
  hasShiftKey: false,
  showDigitHints: false,
);
