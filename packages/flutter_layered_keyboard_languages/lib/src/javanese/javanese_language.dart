import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'javanese_keymap.dart';
import 'javanese_strings.dart';

/// The Javanese language: an Aksara Jawa letters layout and Javanese strings.
///
/// Javanese types directly (sandhangan are characters of their own), so the
/// language brings no input stage.
final KeyboardLanguage javaneseLanguage = KeyboardLanguage(
  id: 'jv-Java',
  name: 'Javanese (Aksara Jawa)',
  nativeName: 'ꦲꦏ꧀ꦱꦫ ꦗꦮ',
  locales: const ['jv-Java'],
  alphabet: 'ꦲꦤꦕꦫꦏꦢꦠꦱꦮꦭꦥꦝꦗꦪꦚꦩꦒꦧꦛꦔꦄꦆꦈꦌꦎꦉꦊ',
  letters: javaneseKeymap,
  strings: javaneseStrings,
);
