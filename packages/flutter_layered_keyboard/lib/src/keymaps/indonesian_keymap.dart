import '../models/keyboard_keymap.dart';
import 'letter_keymap_builder.dart';

/// The Indonesian letters keymap: a US QWERTY layout whose long-press
/// accents are the loanword vowels Indonesian actually uses.
///
/// Indonesian types on the US layout; the value here is the accent set
/// (é above all) and a registry entry of its own.
abstract final class IndonesianKeymap {
  /// Accented variants by letter, in long-press order.
  static const Map<String, String> accents = {
    'a': 'àá',
    'e': 'éè',
    'i': 'íì',
    'o': 'óò',
    'u': 'úù',
  };

  /// The Indonesian letters keymap.
  static final KeyboardKeymap defaultKeymap = buildLetterKeymap(
    name: 'Indonesian',
    topRow: 'qwertyuiop',
    homeRow: 'asdfghjkl',
    bottomRow: 'zxcvbnm',
    accents: accents,
  );
}
