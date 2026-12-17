import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'hebrew_keymap.dart';
import 'hebrew_strings.dart';

/// The Hebrew language: right-to-left Hebrew letters without Shift, and
/// Hebrew strings.
final KeyboardLanguage hebrewLanguage = KeyboardLanguage(
  id: 'he',
  name: 'Hebrew',
  nativeName: 'עברית',
  locales: const ['he'],
  direction: TextDirection.rtl,
  alphabet: 'אבגדהוזחטיכלמנסעפצקרשתךםןףץ',
  letters: hebrewKeymap,
  strings: hebrewStrings,
);
