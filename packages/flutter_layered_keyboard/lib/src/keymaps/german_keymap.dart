import '../models/key_binding.dart';
import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The German letters keymap: QWERTZ letter order, with `ü`, `ö`,
/// `ä` and `ß` as keys of their own and accented vowels on long press.
///
/// Punctuation keys keep their US positions in this first version;
/// German hardware moves several of them, which a native review
/// should settle.
abstract final class GermanKeymap {
  /// Accented variants by letter, in long-press order.
  static const Map<String, String> accents = {
    'a': 'äàáâ',
    'e': 'ëéèê',
    'i': 'ïíìî',
    'o': 'öòóô',
    'u': 'üùúû',
    'y': 'ýÿ',
  };

  /// The letter rows of the German letters keymap.
  static final List<List<RowItem>> rows = buildLetterRows(
    topRow: 'qwertzuiopü',
    homeRow: 'asdfghjklöä',
    bottomRow: 'yxcvbnmß',
    accents: accents,
  );

  /// The German letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymapFromRows(
    name: 'German (QWERTZ)',
    rows: rows,
  );
}
