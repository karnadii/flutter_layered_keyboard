import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_layer.dart';
import '../models/keymap.dart';
import 'us_en_keymap.dart';

/// One key of a [LetterKeymap] row.
///
/// A key types [character] and offers [alternates] on a long press. Shift
/// types [shifted] when it is set, and otherwise uppercases a single
/// character as every character key does.
@immutable
final class LetterKey {
  /// Creates a letter key typing [character].
  ///
  /// [alternates] are offered in display order, and may be multi-codepoint
  /// grapheme clusters as [character] itself may be.
  const LetterKey(this.character, {this.shifted, this.alternates = const []});

  /// The text the key types on a tap.
  ///
  /// It may be a multi-codepoint grapheme cluster, such as Arabic `لا` or an
  /// Indic cluster.
  final String character;

  /// The text the key types while Shift is on, or null to uppercase
  /// [character] by default.
  ///
  /// It covers the cases uppercasing does not: Turkish `i` -> `İ`, German
  /// `ß` -> `ẞ`, or Korean double jamo.
  final String? shifted;

  /// The long-press alternates, in display order.
  ///
  /// Each entry may be a multi-codepoint grapheme cluster.
  final List<String> alternates;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LetterKey &&
          other.character == character &&
          other.shifted == shifted &&
          listEquals(other.alternates, alternates);

  @override
  int get hashCode =>
      Object.hash(character, shifted, Object.hashAll(alternates));

  @override
  String toString() => 'LetterKey($character, shifted: $shifted)';
}

/// A letters layout described by letter keys, which builds a full [Keymap]
/// with the US English symbols layers.
///
/// The rows are letters only, in visual order: the bottom action row (the
/// symbols key, punctuation, spacebar and Enter) is built here, as are the
/// Shift and Backspace keys. [build] makes the keymap, and [buildRows] the rows
/// alone, for hosts that put their own layers under them.
///
/// ```dart
/// final french = LetterKeymap.fromStrings(
///   name: 'French (AZERTY)',
///   rows: const ['azertyuiop', 'qsdfghjklm', "wxcvbn'"],
///   alternates: const {
///     'e': ['é', 'è', 'ê', 'ë'],
///     'a': ['à', 'â', 'ä'],
///   },
/// );
/// final keymap = french.build();
/// ```
@immutable
final class LetterKeymap {
  /// Creates a letters layout from letter rows.
  ///
  /// [rows] may have any number of rows. The last letter row carries Shift
  /// (when [hasShiftKey] is on) and Backspace; rows between the first and the
  /// last are inset by half a key on both sides when they are narrower than
  /// the widest row, as the US home row is.
  ///
  /// [showDigitHints] puts the US digit alternates on the top row, as the US
  /// layout has them. [comma] and [period] replace the punctuation keys of the
  /// bottom action row, and [symbols] and [symbolsAlt] the US symbols layers
  /// of the built keymap.
  const LetterKeymap({
    required this.name,
    required this.rows,
    this.hasShiftKey = true,
    this.showDigitHints = true,
    this.comma,
    this.period,
    this.symbols,
    this.symbolsAlt,
  });

  /// Creates a letters layout from row strings, split by grapheme cluster.
  ///
  /// Each character of a row string is one [LetterKey], split with
  /// `String.characters` so combining marks stay with their base letter.
  /// [alternates] and [shifted] are looked up by that character; a character
  /// they do not name gets no alternates and no explicit shifted text.
  factory LetterKeymap.fromStrings({
    required String name,
    required List<String> rows,
    Map<String, List<String>> alternates = const {},
    Map<String, String> shifted = const {},
    bool hasShiftKey = true,
    bool showDigitHints = true,
    KeyBinding? comma,
    KeyBinding? period,
    KeyboardLayer? symbols,
    KeyboardLayer? symbolsAlt,
  }) {
    return LetterKeymap(
      name: name,
      rows: [
        for (final row in rows)
          [
            for (final character in row.characters)
              LetterKey(
                character,
                shifted: shifted[character],
                alternates: alternates[character] ?? const [],
              ),
          ],
      ],
      hasShiftKey: hasShiftKey,
      showDigitHints: showDigitHints,
      comma: comma,
      period: period,
      symbols: symbols,
      symbolsAlt: symbolsAlt,
    );
  }

  /// The name of the built keymap.
  final String name;

  /// The letter rows, top to bottom, in visual order.
  final List<List<LetterKey>> rows;

  /// Whether the last letter row starts with a Shift key.
  ///
  /// Turn it off where there is no letter case to shift, as Arabic does.
  final bool hasShiftKey;

  /// Whether the top row shows the US digit alternates and corner hints.
  final bool showDigitHints;

  /// The key before the spacebar of the bottom action row, or null for the US
  /// comma key.
  final KeyBinding? comma;

  /// The key after the spacebar of the bottom action row, or null for the US
  /// period key.
  final KeyBinding? period;

  /// The layer shown by the symbols key, or null for the US English one.
  final KeyboardLayer? symbols;

  /// The layer shown by the symbols alternate key, or null for the US English
  /// one.
  final KeyboardLayer? symbolsAlt;

  /// The rows of the letters layer, with the optional number row on top and
  /// the bottom action row at the end.
  ///
  /// [hasEmojiKey] puts an emoji key beside the spacebar, as
  /// [UsEnKeymap.build] does. [hasNumberRow] puts the US digit row above the
  /// letters; the top letter row keeps its digit hints, as the US layout keeps
  /// them with a number row.
  List<List<RowItem>> buildRows({
    bool hasEmojiKey = false,
    bool hasNumberRow = false,
  }) {
    final widestRowLength = rows.fold(
      0,
      (widest, row) => row.length > widest ? row.length : widest,
    );
    return [
      if (hasNumberRow) UsEnKeymap.numberRow,
      for (var index = 0; index < rows.length; index++)
        _row(index, widestRowLength),
      _actionRow(hasEmojiKey: hasEmojiKey),
    ];
  }

  List<RowItem> _row(int index, int widestRowLength) {
    final isFirst = index == 0;
    final isLast = index == rows.length - 1;
    final needsInset =
        !isFirst && !isLast && rows[index].length < widestRowLength;
    return [
      if (isLast) ...[
        if (hasShiftKey) const RowSpan(KeyBinding.shift(), 1.5),
      ] else if (needsInset)
        const RowGap(flex: 0.5),
      for (var column = 0; column < rows[index].length; column++)
        _binding(
          rows[index][column],
          digitHint: isFirst && showDigitHints ? _digitFor(column) : null,
        ),
      if (isLast)
        const RowSpan(KeyBinding.backspace(), 1.5)
      else if (needsInset)
        const RowGap(flex: 0.5),
    ];
  }

  /// The US digit alternate of a top-row column, or null past the tenth key.
  static String? _digitFor(int column) =>
      column < 10 ? '${(column + 1) % 10}' : null;

  static KeyBinding _binding(LetterKey key, {String? digitHint}) {
    final shifted = key.shifted;
    return KeyBinding(
      action: KeyboardAction.character(key.character),
      label: key.character,
      shiftedLabel: shifted,
      shiftedAction: shifted == null ? null : KeyboardAction.character(shifted),
      alternates: [
        if (digitHint != null)
          KeyAlternate(
            action: KeyboardAction.character(digitHint),
            label: digitHint,
          ),
        for (final alternate in key.alternates)
          KeyAlternate(
            action: KeyboardAction.character(alternate),
            label: alternate,
          ),
      ],
    );
  }

  List<RowItem> _actionRow({required bool hasEmojiKey}) {
    return [
      UsEnKeymap.symbolsKey,
      comma ?? UsEnKeymap.commaKey,
      if (hasEmojiKey) UsEnKeymap.emojiKey,
      RowSpan(const KeyBinding.space(), hasEmojiKey ? 4 : 5),
      period ?? UsEnKeymap.periodKey,
      const RowSpan(KeyBinding.enter(), 1.5),
    ];
  }

  /// Builds the keymap: the letters layer over the symbols, symbols alternate
  /// and numbers layers.
  ///
  /// The symbols layers are [symbols] and [symbolsAlt] when given, and the US
  /// English ones otherwise. The numbers layer is always the US English one.
  Keymap build({bool hasEmojiKey = false, bool hasNumberRow = false}) {
    final us = UsEnKeymap.standard;
    return Keymap(
      name: name,
      defaultLayerName: 'default',
      layouts: [UsEnKeymap.numbersLayout],
      layers: [
        KeyboardLayer.rows(
          'default',
          buildRows(hasEmojiKey: hasEmojiKey, hasNumberRow: hasNumberRow),
        ),
        symbols ?? us.layer('symbols')!,
        symbolsAlt ?? us.layer('symbolsAlt')!,
        us.layer('numbers')!,
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LetterKeymap &&
          other.name == name &&
          _rowsEqual(other.rows, rows) &&
          other.hasShiftKey == hasShiftKey &&
          other.showDigitHints == showDigitHints &&
          other.comma == comma &&
          other.period == period &&
          other.symbols == symbols &&
          other.symbolsAlt == symbolsAlt;

  static bool _rowsEqual(List<List<LetterKey>> a, List<List<LetterKey>> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!listEquals(a[index], b[index])) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAll([for (final row in rows) Object.hashAll(row)]),
    hasShiftKey,
    showDigitHints,
    comma,
    period,
    symbols,
    symbolsAlt,
  );

  @override
  String toString() => 'LetterKeymap($name, ${rows.length} rows)';
}
