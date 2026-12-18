import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'persian_keymap.dart';
import 'persian_strings.dart';

/// The Persian language: right-to-left Persian letters without Shift, and
/// Persian strings.
final KeyboardLanguage persianLanguage = KeyboardLanguage(
  id: 'fa',
  name: 'Persian',
  nativeName: 'فارسی',
  locales: const ['fa'],
  direction: TextDirection.rtl,
  alphabet: 'ابپتثجچحخدذرزژسشصضطظعغفقکگلمنوهیآأإئؤءةۀ',
  accents: persianAccents,
  letters: persianKeymap,
  strings: persianStrings,
);
