import '../models/key_binding.dart';
import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The Korean letters keymap: Hangul jamo in the standard two-set
/// (두벌식) positions of the US rows, as in FlorisBoard's Korean layout
/// and AOSP's Korean keyboard.
///
/// The keys type compatibility jamo; composing them into syllables is
/// the input composer's Hangul stage, not the keymap's. Shift gives
/// the double consonants and double vowels (`ㅂ` → `ㅃ`, `ㅐ` → `ㅒ`),
/// as on a physical Korean keyboard. The keys carry no long-press
/// alternates of their own: the top row keeps the US digit hints, as
/// Korean phone keyboards do.
abstract final class KoreanKeymap {
  /// Accented variants by letter, in long-press order. Hangul jamo
  /// have none; Shift's double forms are in [shifted] instead.
  static const Map<String, String> accents = {};

  /// The character Shift types for a jamo key.
  static const Map<String, String> shifted = {
    'ㅂ': 'ㅃ',
    'ㅈ': 'ㅉ',
    'ㄷ': 'ㄸ',
    'ㄱ': 'ㄲ',
    'ㅅ': 'ㅆ',
    'ㅐ': 'ㅒ',
    'ㅔ': 'ㅖ',
  };

  /// The letter rows of the Korean letters keymap.
  static final List<List<RowItem>> rows = buildLetterRows(
    topRow: 'ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ',
    homeRow: 'ㅁㄴㅇㄹㅎㅗㅓㅏㅣ',
    bottomRow: 'ㅋㅌㅊㅍㅠㅜㅡ',
    accents: accents,
    shifted: shifted,
  );

  /// The Korean letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymapFromRows(
    name: 'Korean',
    rows: rows,
  );
}
