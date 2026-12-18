import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'sundanese_keymap.dart';
import 'sundanese_strings.dart';

/// The Sundanese language: an Aksara Sunda letters layout and Sundanese
/// strings.
///
/// Sundanese types directly (rarangkén are characters of their own), so the
/// language brings no input stage.
final KeyboardLanguage sundaneseLanguage = KeyboardLanguage(
  id: 'su-Sund',
  name: 'Sundanese (Aksara Sunda)',
  nativeName: 'ᮃᮊ᮪ᮞᮛ ᮞᮥᮔ᮪ᮓ',
  locales: const ['su-Sund'],
  alphabet: 'ᮃᮄᮅᮆᮇᮈᮉᮊᮌᮍᮎᮏᮑᮒᮓᮔᮕᮘᮙᮚᮛᮜᮝᮞᮠᮖᮋᮗᮟᮐ',
  letters: sundaneseKeymap,
  strings: sundaneseStrings,
);
