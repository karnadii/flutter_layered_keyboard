import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'punjabi_keymap.dart';
import 'punjabi_strings.dart';

/// The Punjabi language: a Gurmukhi letters layout and Punjabi strings.
///
/// Gurmukhi types directly (matras and the virama are characters of their
/// own), so the language brings no input stage.
final KeyboardLanguage punjabiLanguage = KeyboardLanguage(
  id: 'pa',
  name: 'Punjabi',
  nativeName: 'ਪੰਜਾਬੀ',
  locales: const ['pa'],
  alphabet: 'ੳਅੲਆਇਈਉਊਏਐਓਔਸਹਕਖਗਘਙਚਛਜਝਞਟਠਡਢਣਤਥਦਧਨਪਫਬਭਮਯਰਲਵੜ',
  letters: punjabiKeymap,
  strings: punjabiStrings,
);
