import 'package:flutter/widgets.dart';

import '../input/text_target.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'input_stage.dart';

/// Composes Hangul jamo into syllables in the target's composing range.
///
/// The Korean built-in language carries one as its input stage, and a
/// host can add one to an `InputComposer`'s stages itself. It works
/// from the composing text itself, so it needs no dictionary: jamo
/// from the Korean keymap compose by the Unicode syllable rules
/// (initial + medial + final, compound medials and finals, and the
/// final moving to the next syllable before a vowel), and Backspace
/// decomposes the syllable being composed one step at a time.
///
/// Everything else delegates to the default composing behavior: a
/// Latin word already composing keeps extending, and any other action
/// commits the composed text and lets the pipeline go on.
final class HangulStage extends InputStage {
  /// Creates a stage with nothing being composed.
  HangulStage();

  TextRange? _active;
  TextEditingValue? _expected;

  @override
  bool get isScriptComposition => true;

  @override
  void reset() {
    _active = null;
    _expected = null;
  }

  @override
  void dispose() => reset();

  /// Clears an open Hangul composing range on [target], keeping its text.
  @override
  void finish(TextTarget target) {
    final value = target.value;
    final composing = value.composing;
    if (_hasComposingIn(value) &&
        _isHangul(value.text.substring(composing.start, composing.end))) {
      target.finishComposing();
    }
    reset();
  }

  /// Runs [event] through Hangul composition on [target].
  ///
  /// Returns true when the event is done: a jamo was composed, or a
  /// Backspace decomposed the syllable. A non-jamo event commits any
  /// composed text and returns false, so the pipeline types it after.
  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final value = target.value;
    if (_expected != null && value != _expected) reset();
    final composing = value.composing;
    final hasComposing = _hasComposingIn(value);
    final atEnd =
        hasComposing &&
        value.selection.isValid &&
        value.selection.isCollapsed &&
        value.selection.extentOffset == composing.end;
    final hangulComposing =
        hasComposing &&
        _isHangul(value.text.substring(composing.start, composing.end));
    final action = event.effectiveAction;

    if (action is CharacterAction) {
      final char = event.character ?? action.character;
      if (_isJamo(char)) {
        return _typeJamo(
          target,
          char,
          hasComposing: hasComposing,
          atEnd: atEnd,
        );
      }
      if (hangulComposing) {
        reset();
        target.finishComposing();
        return false;
      }
      return _extendComposing(event, target);
    }
    if (action is MacroAction) {
      if (hangulComposing) {
        reset();
        target.finishComposing();
        return false;
      }
      return _extendComposing(event, target);
    }
    if (action is BackspaceAction) {
      if (hangulComposing) {
        if (!atEnd) {
          reset();
          target.finishComposing();
          return false;
        }
        _backspace(target);
        return true;
      }
      return _extendComposing(event, target);
    }
    if (hasComposing) {
      reset();
      target.finishComposing();
    }
    return false;
  }

  bool _typeJamo(
    TextTarget target,
    String char, {
    required bool hasComposing,
    required bool atEnd,
  }) {
    final value = target.value;
    final composing = value.composing;
    if (hasComposing && atEnd) {
      final text = value.text.substring(composing.start, composing.end);
      final activeStart = _activeStartIn(composing, text);
      final prefix = text.substring(0, activeStart - composing.start);
      final active = text.substring(activeStart - composing.start);
      final (commit, next) = _composeStep(active, char);
      target.setComposing('$prefix$commit$next');
      _active = TextRange(
        start: composing.start + prefix.length + commit.length,
        end: composing.start + prefix.length + commit.length + next.length,
      );
      _expected = target.value;
      return true;
    }
    if (hasComposing) target.finishComposing();
    target.setComposing(char);
    final after = target.value;
    _active = _hasComposingIn(after)
        ? TextRange(start: after.composing.start, end: after.composing.end)
        : null;
    _expected = after;
    return true;
  }

  void _backspace(TextTarget target) {
    final value = target.value;
    final composing = value.composing;
    final text = value.text.substring(composing.start, composing.end);
    final activeStart = _activeStartIn(composing, text);
    final prefix = text.substring(0, activeStart - composing.start);
    final active = text.substring(activeStart - composing.start);
    final next = _decomposeStep(active);
    if (next.isNotEmpty) {
      target.setComposing('$prefix$next');
      _active = TextRange(
        start: composing.start + prefix.length,
        end: composing.start + prefix.length + next.length,
      );
      _expected = target.value;
      return;
    }
    // The syllable is gone. What was already committed before it in
    // the composing range stays as plain text, so the next Backspace
    // deletes the previous syllable whole.
    if (prefix.isEmpty) {
      target.setComposing('');
    } else {
      target.setComposing(prefix);
      target.finishComposing();
    }
    reset();
  }

  /// The default composing behavior, for words that are not Hangul:
  /// extend the composing range, shorten it on Backspace, and commit
  /// it for anything else. Copied from the pipeline's default stage so
  /// this stage can take its place.
  bool _extendComposing(LayeredKeyboardEvent event, TextTarget target) {
    final value = target.value;
    final composing = value.composing;
    if (!_hasComposingIn(value)) return false;
    final selection = value.selection;
    final atEnd =
        selection.isValid &&
        selection.isCollapsed &&
        selection.extentOffset == composing.end;
    final action = event.effectiveAction;
    final word = value.text.substring(composing.start, composing.end);
    if (action is CharacterAction || action is MacroAction) {
      if (!atEnd) {
        reset();
        target.finishComposing();
        return false;
      }
      final typed = action is CharacterAction
          ? (event.character ?? action.character)
          : (action as MacroAction).value;
      target.setComposing('$word$typed');
      reset();
      return true;
    }
    if (action is BackspaceAction) {
      if (!atEnd) {
        reset();
        target.finishComposing();
        return false;
      }
      target.setComposing(word.characters.skipLast(1).toString());
      reset();
      return true;
    }
    reset();
    target.finishComposing();
    return false;
  }

  /// The offset where the syllable being composed starts: where this
  /// stage left it, or the last character of the composing text when
  /// the composing range came from elsewhere.
  int _activeStartIn(TextRange composing, String text) {
    final active = _active;
    if (active != null &&
        active.start >= composing.start &&
        active.end == composing.end) {
      return active.start;
    }
    if (text.isEmpty) return composing.start;
    return composing.end - text.characters.last.length;
  }

  /// What typing [jamo] after the syllable-in-progress [active] leaves
  /// behind: text committed before the new syllable, and the new
  /// syllable itself (still composing).
  (String, String) _composeStep(String active, String jamo) {
    if (active.runes.length != 1) return (active, jamo);
    final initial = _initialIndex[active];
    if (initial != null) {
      final vowel = _vowelIndex[jamo];
      if (vowel != null) return ('', _syllable(initial, vowel, 0));
      return (active, jamo);
    }
    if (_vowelIndex.containsKey(active)) return (active, jamo);
    final decomposed = _decomposeSyllable(active);
    if (decomposed == null) return (active, jamo);
    final (initialIndex, vowelIndex, finalIndex) = decomposed;
    final vowel = _vowelIndex[jamo];
    if (vowel != null) {
      if (finalIndex == 0) {
        final compound = _compoundMedial[(vowelIndex, vowel)];
        if (compound != null) {
          return ('', _syllable(initialIndex, compound, 0));
        }
        return (active, jamo);
      }
      final (firstFinal, nextInitial) = _splitFinal(finalIndex);
      return (
        _syllable(initialIndex, vowelIndex, firstFinal),
        _syllable(nextInitial, vowel, 0),
      );
    }
    final nextFinal = _finalIndex[jamo];
    if (finalIndex == 0) {
      if (nextFinal != null) {
        return ('', _syllable(initialIndex, vowelIndex, nextFinal));
      }
      return (active, jamo);
    }
    if (nextFinal != null) {
      final compound = _compoundFinal[(finalIndex, nextFinal)];
      if (compound != null) {
        return ('', _syllable(initialIndex, vowelIndex, compound));
      }
    }
    return (active, jamo);
  }

  /// One Backspace step back from the syllable-in-progress [active]:
  /// a compound final sheds its second jamo, a final sheds, a
  /// compound medial sheds its second vowel, and a lone initial or
  /// vowel disappears.
  String _decomposeStep(String active) {
    if (active.runes.length != 1) return '';
    final decomposed = _decomposeSyllable(active);
    if (decomposed == null) return '';
    final (initialIndex, vowelIndex, finalIndex) = decomposed;
    if (finalIndex != 0) {
      final (firstFinal, _) = _splitFinal(finalIndex);
      return _syllable(initialIndex, vowelIndex, firstFinal);
    }
    final firstVowel = _compoundMedialReverse[vowelIndex];
    if (firstVowel != null) {
      return _syllable(initialIndex, firstVowel, 0);
    }
    return _initialChars[initialIndex];
  }

  static String _syllable(int initial, int vowel, int finalIndex) =>
      String.fromCharCode(0xAC00 + (initial * 21 + vowel) * 28 + finalIndex);

  static (int, int, int)? _decomposeSyllable(String char) {
    if (char.runes.length != 1) return null;
    final code = char.codeUnitAt(0) - 0xAC00;
    if (code < 0 || code > 0xD7A3 - 0xAC00) return null;
    return (code ~/ (21 * 28), (code ~/ 28) % 21, code % 28);
  }

  /// Splits a final: the part that stays with this syllable, and the
  /// initial the rest becomes in the next one.
  static (int, int) _splitFinal(int finalIndex) {
    final compound = _compoundFinalSplit[finalIndex];
    if (compound != null) return compound;
    return (0, _initialIndex[_finalChars[finalIndex]]!);
  }

  static bool _hasComposingIn(TextEditingValue value) {
    final composing = value.composing;
    return composing.isValid &&
        !composing.isCollapsed &&
        composing.start <= composing.end &&
        composing.end <= value.text.length;
  }

  static bool _isJamo(String char) =>
      char.runes.length == 1 &&
      (_initialIndex.containsKey(char) || _vowelIndex.containsKey(char));

  static bool _isHangul(String text) {
    if (text.isEmpty) return false;
    final last = text.characters.last;
    return _decomposeSyllable(last) != null || _isJamo(last);
  }

  static const List<String> _initialChars = [
    'ㄱ',
    'ㄲ',
    'ㄴ',
    'ㄷ',
    'ㄸ',
    'ㄹ',
    'ㅁ',
    'ㅂ',
    'ㅃ',
    'ㅅ',
    'ㅆ',
    'ㅇ',
    'ㅈ',
    'ㅉ',
    'ㅊ',
    'ㅋ',
    'ㅌ',
    'ㅍ',
    'ㅎ',
  ];

  static const List<String> _vowelChars = [
    'ㅏ',
    'ㅐ',
    'ㅑ',
    'ㅒ',
    'ㅓ',
    'ㅔ',
    'ㅕ',
    'ㅖ',
    'ㅗ',
    'ㅘ',
    'ㅙ',
    'ㅚ',
    'ㅛ',
    'ㅜ',
    'ㅝ',
    'ㅞ',
    'ㅟ',
    'ㅠ',
    'ㅡ',
    'ㅢ',
    'ㅣ',
  ];

  /// Final jamo by syllable final index; index 0 is no final.
  static const List<String> _finalChars = [
    '',
    'ㄱ',
    'ㄲ',
    'ㄳ',
    'ㄴ',
    'ㄵ',
    'ㄶ',
    'ㄷ',
    'ㄹ',
    'ㄺ',
    'ㄻ',
    'ㄼ',
    'ㄽ',
    'ㄾ',
    'ㄿ',
    'ㅀ',
    'ㅁ',
    'ㅂ',
    'ㅄ',
    'ㅅ',
    'ㅆ',
    'ㅇ',
    'ㅈ',
    'ㅊ',
    'ㅋ',
    'ㅌ',
    'ㅍ',
    'ㅎ',
  ];

  static final Map<String, int> _initialIndex = {
    for (var i = 0; i < _initialChars.length; i++) _initialChars[i]: i,
  };

  static final Map<String, int> _vowelIndex = {
    for (var i = 0; i < _vowelChars.length; i++) _vowelChars[i]: i,
  };

  static final Map<String, int> _finalIndex = {
    for (var i = 1; i < _finalChars.length; i++) _finalChars[i]: i,
  };

  /// Two vowels typed in a row that form one medial, by (first,
  /// second) medial indexes.
  static const Map<(int, int), int> _compoundMedial = {
    (8, 0): 9,
    (8, 1): 10,
    (8, 20): 11,
    (13, 4): 14,
    (13, 5): 15,
    (13, 20): 16,
    (18, 20): 19,
  };

  /// The first vowel of each compound medial, by its index.
  static const Map<int, int> _compoundMedialReverse = {
    9: 8,
    10: 8,
    11: 8,
    14: 13,
    15: 13,
    16: 13,
    19: 18,
  };

  /// Two finals typed in a row that form one compound final, by
  /// (first, second) final indexes.
  static const Map<(int, int), int> _compoundFinal = {
    (1, 19): 3,
    (4, 22): 5,
    (4, 27): 6,
    (8, 1): 9,
    (8, 16): 10,
    (8, 17): 11,
    (8, 19): 12,
    (8, 25): 13,
    (8, 26): 14,
    (8, 27): 15,
    (17, 19): 18,
  };

  /// A compound final split before a vowel: the final that stays,
  /// and the initial the rest becomes, by compound final index.
  static const Map<int, (int, int)> _compoundFinalSplit = {
    3: (1, 9),
    5: (4, 12),
    6: (4, 18),
    9: (8, 0),
    10: (8, 6),
    11: (8, 7),
    12: (8, 9),
    13: (8, 16),
    14: (8, 17),
    15: (8, 18),
    18: (17, 9),
  };
}
