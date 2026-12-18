import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'arabic_keymap.dart';
import 'arabic_strings.dart';

/// The Arabic language: right-to-left Arabic letters without Shift, Arabic
/// strings and the US symbols layers of its letters.
final KeyboardLanguage arabicLanguage = KeyboardLanguage(
  id: 'ar',
  name: 'Arabic',
  nativeName: 'العربية',
  locales: const ['ar'],
  direction: TextDirection.rtl,
  alphabet: 'ابتثجحخدذرزسشصضطظعغفقكلمنهويةؤئءآأإى',
  accents: arabicAccents,
  letters: arabicKeymap,
  strings: arabicStrings,
);
