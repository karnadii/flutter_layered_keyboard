import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The French letters keymap: AZERTY letter order with accented
/// vowels and `ç` on long press.
///
/// Punctuation keys keep their US positions in this first version;
/// French hardware moves several of them (the comma key above all),
/// which a native review should settle.
abstract final class FrenchKeymap {
  /// Accented variants by letter, in long-press order.
  static const Map<String, String> accents = {
    'a': 'àâä',
    'c': 'ç',
    'e': 'éèêë',
    'i': 'îï',
    'o': 'ôö',
    'u': 'ùûü',
    'y': 'ÿ',
  };

  /// The French letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymap(
    name: 'French (AZERTY)',
    topRow: 'azertyuiop',
    homeRow: 'qsdfghjklm',
    bottomRow: 'wxcvbn',
    accents: accents,
  );
}
