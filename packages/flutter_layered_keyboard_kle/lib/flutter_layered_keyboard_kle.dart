/// Import keyboard-layout-editor.com (KLE) layouts into
/// `flutter_layered_keyboard`.
///
/// Parse a layout with `KleLayout.parse`, place its keys with
/// `KleLayout.toLayout`, and bind them with `KleLayout.toLayer`:
///
/// ```dart
/// import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
/// import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
///
/// final kle = KleLayout.parse(source);
/// final keymap = Keymap(
///   name: 'imported',
///   layers: [kle.toLayer('base', layoutId: 'kle')],
///   layouts: [kle.toLayout()],
/// );
/// ```
///
/// Or keep the authored form with `KleDocument.parse`, resolve it when
/// needed, and write it back with `toSource`:
///
/// ```dart
/// final document = KleDocument.parse(source);
/// final kle = document.resolve();
/// final exported = document.toSource();
/// ```
library;

export 'src/kle_document.dart';
export 'src/kle_format_exception.dart';
export 'src/kle_key.dart';
export 'src/kle_layout.dart';
export 'src/kle_physical_keys.dart';
export 'src/kle_properties.dart';
