import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The Spanish letters keymap: QWERTY with `ñ` at the end of the home
/// row and accented vowels on long press.
abstract final class SpanishKeymap {
  /// Accented variants by letter, in long-press order.
  static const Map<String, String> accents = {
    'a': 'áàäâ',
    'e': 'éèëê',
    'i': 'íìïî',
    'o': 'óòöô',
    'u': 'úùüû',
    'y': 'ýÿ',
  };

  /// The Spanish letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymap(
    name: 'Spanish',
    topRow: 'qwertyuiop',
    homeRow: 'asdfghjklñ',
    bottomRow: 'zxcvbnm',
    accents: accents,
  );
}
