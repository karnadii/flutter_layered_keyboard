import 'package:flutter/foundation.dart';

import '../models/key_binding.dart';
import '../models/keyboard_layer.dart';
import '../models/keymap.dart';
import 'letter_keymap.dart';
import 'us_en_keymap.dart';

/// Builds a letters keymap for another language from the US English
/// rows.
///
/// Each row string gives the letters of one row, left to right. A
/// letter takes the place of the US letter at its position — keeping
/// that key's place in the row — and gains the accented variants
/// [accents] gives its character, in order. A row longer than the US
/// row appends plain keys after its last letter (Spanish `ñ`); a
/// shorter one drops the tail letters. Everything else — the shift
/// and backspace spans, gaps, punctuation keys, the bottom action row
/// and the symbols, symbolsAlt and numbers layers — is the US English
/// keymap's own.
///
/// On the top row the digit alternate the US key carries (the 1–0
/// hints) stays first, ahead of the accents, as on the US layout,
/// unless [topDigitHints] is false (Arabic, whose top row carries no
/// digits in AOSP, FlorisBoard or WMKeyboard). [shifted] gives the
/// character Shift types instead, as Korean's double jamo, and
/// [shiftKey] false drops the Shift key where there is no letter
/// case to shift (Arabic; Korean keeps it for the doubles).
///
/// Internal: the built-in language keymaps are its only callers. It now
/// delegates to [LetterKeymap], which hosts can use directly.
@internal
Keymap buildLetterKeymap({
  required String name,
  required String topRow,
  required String homeRow,
  required String bottomRow,
  required Map<String, String> accents,
  bool hasEmojiKey = false,
  bool topDigitHints = true,
  bool shiftKey = true,
  Map<String, String> shifted = const {},
}) => buildLetterKeymapFromRows(
  name: name,
  rows: buildLetterRows(
    topRow: topRow,
    homeRow: homeRow,
    bottomRow: bottomRow,
    accents: accents,
    hasEmojiKey: hasEmojiKey,
    topDigitHints: topDigitHints,
    shiftKey: shiftKey,
    shifted: shifted,
  ),
);

/// The rows [buildLetterKeymap] puts under a language keymap's layers, exposed
/// for hosts that rebuild a language's default layer (its letters
/// with a sensor of their own in the home row, say) without losing
/// the language.
///
/// Internal: it delegates to [LetterKeymap.buildRows].
@internal
List<List<RowItem>> buildLetterRows({
  required String topRow,
  required String homeRow,
  required String bottomRow,
  required Map<String, String> accents,
  bool hasEmojiKey = false,
  bool topDigitHints = true,
  bool shiftKey = true,
  Map<String, String> shifted = const {},
}) => LetterKeymap.fromStrings(
  name: 'letters',
  rows: [topRow, homeRow, bottomRow],
  alternates: _accentsAsAlternates(accents),
  shifted: shifted,
  hasShiftKey: shiftKey,
  showDigitHints: topDigitHints,
).buildRows(hasEmojiKey: hasEmojiKey);

/// A letters keymap of [rows] over the US English symbols layers.
///
/// Internal: the built-in language keymaps are its only callers.
@internal
Keymap buildLetterKeymapFromRows({
  required String name,
  required List<List<RowItem>> rows,
}) {
  final us = UsEnKeymap.standard;
  return Keymap(
    name: name,
    defaultLayerName: 'default',
    layouts: [UsEnKeymap.numbersLayout],
    layers: [
      KeyboardLayer.rows('default', rows),
      us.layer('symbols')!,
      us.layer('symbolsAlt')!,
      us.layer('numbers')!,
    ],
  );
}

/// [accents] as letter alternates: each variant string splits into its
/// grapheme clusters, as the old character-by-character rows did.
Map<String, List<String>> _accentsAsAlternates(Map<String, String> accents) => {
  for (final entry in accents.entries)
    entry.key: [
      for (final rune in entry.value.runes) String.fromCharCode(rune),
    ],
};
