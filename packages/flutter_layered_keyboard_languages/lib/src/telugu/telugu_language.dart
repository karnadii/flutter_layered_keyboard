import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'telugu_keymap.dart';
import 'telugu_strings.dart';

/// The Telugu language: a Telugu letters layout and Telugu strings.
///
/// Telugu types directly (vowel signs and the virama are characters of their
/// own), so the language brings no input stage.
final KeyboardLanguage teluguLanguage = KeyboardLanguage(
  id: 'te',
  name: 'Telugu',
  nativeName: 'తెలుగు',
  locales: const ['te'],
  alphabet: 'అఆఇఈఉఊఋౠఎఏఐఒఓఔకఖగఘఙచఛజఝఞటఠడఢణతథదధనపఫబభమయరఱలవళశషసహ',
  letters: teluguKeymap,
  strings: teluguStrings,
);
