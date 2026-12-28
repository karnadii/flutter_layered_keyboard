import 'package:flutter/widgets.dart';

import 'suggestion.dart';
import 'word_characters.dart';

/// Follows the word the user is typing, to say when it is finished.
///
/// The keyboard reads the field once after the keys of a frame, so this works
/// from field values rather than from single keys. A word counts only when
/// keys typed it: one that was in the field already, was pasted, or that the
/// cursor merely visits is not the user's typing.
class TypedWordTracker {
  int? _start;
  String _word = '';
  String _textBefore = '';

  /// Reads [value] after keys that typed text, and returns the word they
  /// finished, if any.
  SuggestionCommit? typed(TextEditingValue value, {Locale? locale}) {
    final range = SuggestionQuery.wordRange(value);
    final isSameWord = !range.isCollapsed && range.start == _start;
    final finished = isSameWord ? null : _finish(value, locale);
    if (range.isCollapsed) {
      forget();
    } else {
      _follow(value, range);
    }
    return finished;
  }

  /// Reads [value] after a change that was not typing, such as Backspace, a
  /// cursor move or an edit by the app.
  ///
  /// The word goes on while the cursor stays in it, and is given up
  /// otherwise.
  void moved(TextEditingValue value) {
    if (_start == null) return;
    final range = SuggestionQuery.wordRange(value);
    if (range.isCollapsed || range.start != _start) {
      forget();
    } else {
      _follow(value, range);
    }
  }

  /// Ends the word now, as Enter does, and returns it if there is one.
  ///
  /// [value] is the field's value before or after the key, so a field that
  /// was already cleared still gives the word it had.
  SuggestionCommit? end(TextEditingValue value, {Locale? locale}) {
    final finished = _finish(value, locale);
    forget();
    return finished;
  }

  /// Gives up the word, as when the field changes.
  void forget() {
    _start = null;
    _word = '';
    _textBefore = '';
  }

  void _follow(TextEditingValue value, TextRange range) {
    _start = range.start;
    _word = value.text.substring(range.start, range.end);
    _textBefore = SuggestionQuery.textBefore(value.text, range.start);
  }

  static final RegExp _run = RegExp('$wordCharacterPattern+', unicode: true);
  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);

  /// The followed word as [value] has it now.
  ///
  /// Letters typed since the last read extend it. A stage or the field may
  /// have corrected it, which the commit then says. Null for a number, which
  /// is no word to learn and may be a code.
  SuggestionCommit? _finish(TextEditingValue value, Locale? locale) {
    final start = _start;
    if (start == null) return null;
    final text = value.text;
    final isInPlace =
        start < text.length &&
        SuggestionQuery.textBefore(text, start) == _textBefore;
    final inField = isInPlace
        ? _run.matchAsPrefix(text, start)?.group(0)
        : null;
    final word = inField ?? _word;
    if (!_letter.hasMatch(word)) return null;
    return SuggestionCommit(
      word: word,
      typedWord: word.startsWith(_word) ? null : _word,
      textBefore: _textBefore,
      locale: locale,
    );
  }
}
