import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A tiny word composer written only against the public [TextTarget] members.
///
/// It composes the current word, corrects it from [dictionary] when a space
/// commits it, and reverts the correction on an immediate Backspace. It forgets
/// its word when the field changes elsewhere, through
/// [TextTarget.externalChanges], and when the target is disposed.
class WordComposer {
  /// Composes into [target], correcting with [dictionary].
  WordComposer(
    this.target, {
    this.dictionary = const {
      'teh': 'the',
      'recieve': 'receive',
      'wrold': 'world',
    },
  }) {
    _outside = target.externalChanges.listen((_) => _forget(), onDone: _forget);
  }

  /// The field this composes into.
  final TextTarget target;

  /// Wrong words and their corrections.
  final Map<String, String> dictionary;

  late final StreamSubscription<TextEditingValue> _outside;
  String _word = '';
  ({String original, int start, int end})? _correction;

  /// The word being composed.
  String get word => _word;

  /// Types [event]: letters compose, Space commits and Backspace reverts.
  void type(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap) return;
    switch (event.effectiveAction) {
      case CharacterAction(:final value):
        _correction = null;
        _word += event.character ?? value;
        target.setComposing(_word);
      case SpaceAction():
        _commit();
      case BackspaceAction():
        _backspace();
      default:
        _forget();
    }
  }

  void _commit() {
    if (_word.isEmpty) {
      target.commitText(' ');
      return;
    }
    final composing = target.value.composing;
    final start = composing.isValid
        ? composing.start
        : target.value.selection.start;
    final corrected = dictionary[_word] ?? _word;
    target.commitText('$corrected ');
    if (corrected != _word) {
      _correction = (
        original: _word,
        start: start,
        end: start + corrected.length,
      );
    }
    _word = '';
  }

  void _backspace() {
    final correction = _correction;
    if (correction != null) {
      final value = target.value;
      final expected = TextRange(
        start: correction.start,
        end: correction.end + 1,
      );
      final isStillThere =
          expected.end <= value.text.length &&
          value.text.substring(expected.start, expected.end) ==
              '${dictionary[correction.original] ?? correction.original} ';
      _correction = null;
      _word = '';
      if (isStillThere) {
        target.replaceRange(expected, correction.original);
        return;
      }
    }
    final composing = target.value.composing;
    if (_word.isNotEmpty && composing.isValid && !composing.isCollapsed) {
      _word = _word.characters.skipLast(1).toString();
      target.setComposing(_word);
      return;
    }
    _word = '';
    target.deleteSurrounding(1, 0);
  }

  void _forget() {
    _word = '';
    _correction = null;
  }

  /// Stops listening to the target.
  Future<void> dispose() => _outside.cancel();
}
