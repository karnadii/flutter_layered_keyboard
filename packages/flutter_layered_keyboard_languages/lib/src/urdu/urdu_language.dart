import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'urdu_keymap.dart';
import 'urdu_strings.dart';

/// The Urdu language: right-to-left Urdu letters without Shift, and Urdu
/// strings.
final KeyboardLanguage urduLanguage = KeyboardLanguage(
  id: 'ur',
  name: 'Urdu',
  nativeName: 'اردو',
  locales: const ['ur'],
  direction: TextDirection.rtl,
  alphabet: 'ابپتٹثجچحخدڈذرڑزژسشصضطظعغفقکگلمنںوہھیےآءؤئۂۃۓ',
  accents: urduAccents,
  letters: urduKeymap,
  strings: urduStrings,
);
