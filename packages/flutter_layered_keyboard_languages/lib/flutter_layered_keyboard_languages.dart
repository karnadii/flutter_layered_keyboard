/// Language definitions for `flutter_layered_keyboard`.
///
/// The package adds the letter layouts, localized keyboard strings and input
/// stages of Indonesian, Spanish, French, German, Portuguese, Arabic and
/// Korean to the core's engine:
///
/// ```dart
/// import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
/// import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
///
/// LayeredKeyboardInput(
///   languages: KeyboardLanguages.registry,
///   language: KeyboardLanguages.french,
///   child: child,
/// );
/// ```
///
/// `KeyboardLanguages.all` lists every language in picker order, and each
/// language is a static of its own for hosts that offer only some.
library;

export 'src/keyboard_languages.dart';
export 'src/korean/hangul_stage.dart';
