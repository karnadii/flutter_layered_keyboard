import '../models/key_binding.dart';
import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The Portuguese letters keymap: QWERTY with `ç` at the end of the
/// home row and accented vowels (including `ã` and `õ`) on long press.
abstract final class PortugueseKeymap {
  /// Accented variants by letter, in long-press order.
  static const Map<String, String> accents = {
    'a': 'àáâãä',
    'c': 'ç',
    'e': 'éèêë',
    'i': 'íìîï',
    'o': 'óòôõö',
    'u': 'úùûü',
  };

  /// The letter rows of the Portuguese letters keymap.
  static final List<List<RowItem>> rows = buildLetterRows(
    topRow: 'qwertyuiop',
    homeRow: 'asdfghjklç',
    bottomRow: 'zxcvbnm',
    accents: accents,
  );

  /// The Portuguese letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymapFromRows(
    name: 'Portuguese',
    rows: rows,
  );
}
