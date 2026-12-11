import 'package:flutter/foundation.dart';

import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_layer.dart';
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
/// Internal: the built-in language keymaps are its only callers.
@internal
KeyboardKeymap buildLetterKeymap({
  required String name,
  required String topRow,
  required String homeRow,
  required String bottomRow,
  required Map<String, String> accents,
  bool emojiKey = true,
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
    emojiKey: emojiKey,
    topDigitHints: topDigitHints,
    shiftKey: shiftKey,
    shifted: shifted,
  ),
);

/// The rows [buildLetterKeymap] puts under a language keymap's layers, exposed
/// for hosts that rebuild a language's default layer (its letters
/// with a region of their own in the home row, say) without losing
/// the language.
@internal
List<List<RowItem>> buildLetterRows({
  required String topRow,
  required String homeRow,
  required String bottomRow,
  required Map<String, String> accents,
  bool emojiKey = true,
  bool topDigitHints = true,
  bool shiftKey = true,
  Map<String, String> shifted = const {},
}) {
  final templates = emojiKey
      ? UsEnKeymap.defaultRows
      : UsEnKeymap.rowsWithoutEmojiKey;
  return [
    _remapRow(
      templates[0],
      topRow.runes.toList(),
      accents,
      top: true,
      topDigitHints: topDigitHints,
      shiftKey: shiftKey,
      shifted: shifted,
    ),
    _remapRow(
      templates[1],
      homeRow.runes.toList(),
      accents,
      topDigitHints: topDigitHints,
      shiftKey: shiftKey,
      shifted: shifted,
    ),
    _remapRow(
      templates[2],
      bottomRow.runes.toList(),
      accents,
      topDigitHints: topDigitHints,
      shiftKey: shiftKey,
      shifted: shifted,
    ),
    templates[3],
  ];
}

/// A letters keymap of [rows] over the US English symbols layers.
///
/// Internal: the built-in language keymaps are its only callers.
@internal
KeyboardKeymap buildLetterKeymapFromRows({
  required String name,
  required List<List<RowItem>> rows,
}) {
  final usLayers = UsEnKeymap.defaultKeymap.layers;
  return KeyboardKeymap(
    name: name,
    defaultLayerName: 'default',
    layouts: {'numbers': UsEnKeymap.numbersLayout},
    layers: {
      'default': KeyboardLayer.rows('default', rows),
      'symbols': usLayers['symbols']!,
      'symbolsAlt': usLayers['symbolsAlt']!,
      'numbers': usLayers['numbers']!,
    },
  );
}

/// The row built from [template] by placing [letters] at its letter
/// positions.
List<RowItem> _remapRow(
  List<RowItem> template,
  List<int> letters,
  Map<String, String> accents, {
  bool top = false,
  required bool topDigitHints,
  required bool shiftKey,
  required Map<String, String> shifted,
}) {
  final out = <RowItem>[];
  var position = 0;
  var insertAt = out.length;
  for (final item in template) {
    // A language with no letter case (Arabic) has no Shift key to
    // press: AOSP, FlorisBoard and WMKeyboard all omit it there, and
    // the row's letters take the width instead.
    if (!shiftKey && _isShiftItem(item)) continue;
    final letter = _usLetterOf(item);
    if (letter == null) {
      out.add(item);
      continue;
    }
    if (position >= letters.length) continue;
    final char = String.fromCharCode(letters[position++]);
    out.add(
      _remapped(
        item as KeyBinding,
        char,
        accents,
        top: top,
        topDigitHints: topDigitHints,
        shifted: shifted,
      ),
    );
    insertAt = out.length;
  }
  // Letters past the template's tail (ñ, ß, Arabic's extra keys) join
  // the row after its last letter, before whatever followed it there
  // (the trailing gap, the comma key).
  final extra = [
    for (var i = position; i < letters.length; i++)
      _plainKey(String.fromCharCode(letters[i]), accents, shifted),
  ];
  out.insertAll(insertAt, extra);
  return out;
}

/// Whether [item] is the template's Shift key, plain or spanned.
bool _isShiftItem(RowItem item) => switch (item) {
  KeyBinding(action: ShiftAction()) => true,
  RowSpan(:final binding) => binding.action is ShiftAction,
  _ => false,
};

/// The US letter [item] types, or null when it is not a letter key of
/// the template rows (a gap, shift, backspace or punctuation key).
String? _usLetterOf(RowItem item) {
  if (item is! KeyBinding) return null;
  final action = item.action;
  if (action is! CharacterAction) return null;
  final value = action.value;
  if (value.length != 1) return null;
  final unit = value.codeUnitAt(0);
  return unit >= 0x61 && unit <= 0x7A ? value : null;
}

/// [template] re-lettered to [char], with the accents [accents] gives
/// it (and the digit hint, on the top row).
KeyBinding _remapped(
  KeyBinding template,
  String char,
  Map<String, String> accents, {
  required bool top,
  required bool topDigitHints,
  required Map<String, String> shifted,
}) {
  var result = template.copyWith(
    action: KeyboardAction.character(char),
    label: char,
    alternates: _alternatesFor(
      char,
      template,
      accents,
      top: top,
      includeDigitHints: topDigitHints,
    ),
  );
  final shiftedChar = shifted[char];
  if (shiftedChar != null) {
    result = result.copyWith(
      shiftedAction: KeyboardAction.character(shiftedChar),
    );
  }
  return result;
}

/// A plain letter key for a character past the template's tail.
KeyBinding _plainKey(
  String char,
  Map<String, String> accents,
  Map<String, String> shifted,
) {
  var result = KeyBinding(
    action: KeyboardAction.character(char),
    label: char,
    alternates: _accentAlternates(char, accents),
  );
  final shiftedChar = shifted[char];
  if (shiftedChar != null) {
    result = result.copyWith(
      shiftedAction: KeyboardAction.character(shiftedChar),
    );
  }
  return result;
}

/// The alternates of a re-lettered key: its digit hint on the top row
/// (unless the language has none, as Arabic does), then its accents.
/// The first alternate is also the key's corner hint, so a language
/// without digit hints shows its first accent there instead.
List<KeyAlternate> _alternatesFor(
  String char,
  KeyBinding template,
  Map<String, String> accents, {
  required bool top,
  required bool includeDigitHints,
}) {
  return [
    if (top && includeDigitHints)
      for (final alternate in template.alternates)
        if (_isDigitAlternate(alternate)) alternate,
    ..._accentAlternates(char, accents),
  ];
}

/// Whether [alternate] types an ASCII digit.
bool _isDigitAlternate(KeyAlternate alternate) {
  final action = alternate.action;
  if (action is! CharacterAction) return false;
  final unit = action.value.codeUnitAt(0);
  return unit >= 0x30 && unit <= 0x39;
}

/// The accented variants [accents] gives [char], as alternates.
List<KeyAlternate> _accentAlternates(String char, Map<String, String> accents) {
  final variants = accents[char];
  if (variants == null) return const [];
  return [
    for (final rune in variants.runes)
      KeyAlternate(
        action: KeyboardAction.character(String.fromCharCode(rune)),
        label: String.fromCharCode(rune),
      ),
  ];
}
