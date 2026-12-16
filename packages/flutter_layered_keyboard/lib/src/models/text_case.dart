import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

/// [text] in capitals when it is a single grapheme cluster.
///
/// The keyboard's one casing rule, shared by the events it emits and every
/// label it shows: a letter is a grapheme cluster, so a decomposed accent
/// stays with its base (`e` + acute becomes `E` + acute), while longer text,
/// such as `.com` or an emoticon, keeps its own casing.
///
/// Explicit shifted text never goes through it: a key's own shifted label and
/// action are shown and typed verbatim.
@internal
String upperCaseSingleGrapheme(String text) =>
    text.characters.length == 1 ? text.toUpperCase() : text;
