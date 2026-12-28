import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A test-only input stage over the public [InputStage] contract.
///
/// It composes the current word, corrects it from [dictionary] when a space
/// commits it, and reverts that correction on an immediate Backspace.
final class DictionaryInputStage extends InputStage {
  /// Composes with a tiny dictionary of common misspellings.
  DictionaryInputStage({
    this.dictionary = const {
      'teh': 'the',
      'recieve': 'receive',
      'wrold': 'world',
    },
  });

  /// Wrong words and their corrections.
  final Map<String, String> dictionary;

  String _word = '';
  ({String original, int start, int end})? _correction;

  /// How often [handle] was called.
  int handled = 0;

  /// How often [reset] was called.
  int resets = 0;

  /// The word being composed.
  String get word => _word;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    handled++;
    if (event.type != LayeredKeyboardEventType.keyTap) return false;
    switch (event.effectiveAction) {
      case CharacterAction(character: final value):
        _correction = null;
        _word += event.character ?? value;
        target.setComposing(_word);
        return true;
      case SpaceAction():
        if (_word.isEmpty) return false;
        final composing = target.value.composing;
        final start = composing.isValid
            ? composing.start
            : target.value.selection.start;
        final corrected = dictionary[_word] ?? _word;
        target.commitText(corrected);
        if (corrected != _word) {
          _correction = (
            original: _word,
            start: start,
            end: start + corrected.length,
          );
        }
        _word = '';
        // Let the pipeline type the space and run the punctuation stage.
        return false;
      case BackspaceAction():
        final correction = _correction;
        if (correction == null) return false;
        _correction = null;
        _word = '';
        final expected = TextRange(
          start: correction.start,
          end: correction.end + 1,
        );
        final value = target.value;
        final committed =
            '${dictionary[correction.original] ?? correction.original} ';
        if (expected.end <= value.text.length &&
            value.text.substring(expected.start, expected.end) == committed) {
          target.replaceRange(expected, correction.original);
          return true;
        }
        return false;
      default:
        return false;
    }
  }

  @override
  void reset() {
    resets++;
    _word = '';
    _correction = null;
  }

  @override
  void dispose() {}
}
