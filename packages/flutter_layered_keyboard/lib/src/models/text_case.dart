import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

/// [text] in capitals when it is a single grapheme cluster.
///
/// The keyboard's one casing rule, shared by the events it emits and every
/// label it shows: a letter is a grapheme cluster, so a decomposed accent
/// stays with its base (`e` + acute becomes `E` + acute), while longer text,
/// such as `.com` or an emoticon, keeps its own casing.
///
/// A letter becomes one letter on every platform: `ß` becomes `ẞ`, where a
/// browser would write `SS`, and a letter without a capital of its own, such as
/// `ΐ`, stays as it is.
///
/// Explicit shifted text never goes through it: a key's own shifted label and
/// action are shown and typed verbatim.
@internal
String upperCaseSingleGrapheme(String text) {
  if (text.characters.length != 1) return text;
  if (text == 'ß') return 'ẞ';
  final upper = text.toUpperCase();
  return upper.runes.length > text.runes.length ? text : upper;
}
