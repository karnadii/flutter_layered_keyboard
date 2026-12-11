import '../models/key_binding.dart';
import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The Arabic letters keymap: Arabic letters in their keyboard order,
/// read right to left, with hamza forms on long press.
///
/// The rows are in visual order (the layout tree itself stays
/// left-to-right, as everywhere in this package). The bottom action
/// row and the symbols layers are the US English keymap's own, and
/// digits on the symbols layer are Western, as on common Arabic
/// keyboards. The `لا` ligature key of hardware layouts is not a
/// separate key here; ل and ا sit in their usual places.
abstract final class ArabicKeymap {
  /// Accented variants by letter, in long-press order.
  static const Map<String, String> accents = {
    'ا': 'أإآ',
    'و': 'ؤ',
    'ي': 'ئى',
    'ى': 'ئ',
    'ه': 'ة',
  };

  /// The letter rows of the Arabic letters keymap.
  static final List<List<RowItem>> rows = buildLetterRows(
    topRow: 'ضصثقفغعهخحج',
    homeRow: 'شسيبلاتنمكط',
    bottomRow: 'ذءؤرىةوزظد',
    accents: accents,
    // No Western digit alternates or hints on the top row: AOSP,
    // FlorisBoard and WMKeyboard Arabic carry none there.
    topDigitHints: false,
    // Arabic has no letter case, so it has no Shift key either, as
    // in those same keyboards; the bottom row's letters take the
    // width instead.
    shiftKey: false,
  );

  /// The Arabic letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymapFromRows(
    name: 'Arabic',
    rows: rows,
  );
}
