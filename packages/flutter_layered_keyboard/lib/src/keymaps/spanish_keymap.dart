import '../models/key_binding.dart';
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

  /// The letter rows of the Spanish letters keymap.
  static final List<List<RowItem>> rows = buildLetterRows(
    topRow: 'qwertyuiop',
    homeRow: 'asdfghjklñ',
    bottomRow: 'zxcvbnm',
    accents: accents,
  );

  /// The Spanish letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymapFromRows(
    name: 'Spanish',
    rows: rows,
  );
}
