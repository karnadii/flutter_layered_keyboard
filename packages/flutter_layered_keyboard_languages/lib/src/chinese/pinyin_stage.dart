import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Composes tone-marked pinyin for Chinese, typed on a Latin keymap.
///
/// A digit after a syllable marks its tone: `ni3` is `nǐ`, `hao3` is `hǎo`
/// and `lv4` is `lǜ` (`v` types `ü`). `5` (or `0`) leaves the syllable
/// unmarked, the neutral tone. The mark goes on the vowel pinyin puts it on:
/// `a` first, then `o`, then `e`, then the last vowel of the group, so `liu2`
/// is `liú` and `hui4` is `huì`.
///
/// Tone marks typed directly are kept (`nǐ` stays `nǐ`), and a later digit
/// replaces an earlier mark. An apostrophe separates syllables
/// (`xi'an1`), and a digit with no vowel before it is typed literally.
///
/// This stage composes pinyin only. Turning pinyin into hanzi needs a
/// dictionary and a candidate list, which is a host word stage with a
/// `SuggestionProvider`, not part of this package.
final class PinyinStage extends InputStage {
  /// Creates a pinyin composing stage.
  PinyinStage();

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is CharacterAction) {
      return _type(target, event.character ?? action.character);
    }
    if (action is BackspaceAction) return _backspace(target);
    _finishWord(target);
    return false;
  }

  /// Commits the pinyin being composed.
  @override
  void finish(TextTarget target) => _finishWord(target);

  @override
  void reset() {}

  @override
  void dispose() {}

  bool _type(TextTarget target, String char) {
    final value = target.value;
    final hasComposing = _hasComposingIn(value);
    if (hasComposing && !_atEndOf(value)) {
      target.finishComposing();
      target.setComposing(char);
      return true;
    }
    final word = hasComposing
        ? value.text.substring(value.composing.start, value.composing.end)
        : '';
    final tone = _toneDigits[char];
    if (tone != null) {
      final tail = _pinyinTail(word);
      if (_hasVowelGroup(tail)) {
        final marked = _applyTone(tail, tone);
        target.setComposing(
          '${word.substring(0, word.length - tail.length)}$marked',
        );
        return true;
      }
      target.setComposing('$word$char');
      return true;
    }
    if (_isPinyinLetter(char) && char.toLowerCase() == 'v') {
      target.setComposing('$word${_matchCase('ü', char)}');
      return true;
    }
    target.setComposing('$word$char');
    return true;
  }

  bool _backspace(TextTarget target) {
    final value = target.value;
    if (!_hasComposingIn(value)) return false;
    if (!_atEndOf(value)) {
      target.finishComposing();
      return false;
    }
    final composing = value.composing;
    final word = value.text.substring(composing.start, composing.end);
    target.setComposing(word.characters.skipLast(1).toString());
    return true;
  }

  static void _finishWord(TextTarget target) {
    if (_hasComposingIn(target.value)) target.finishComposing();
  }

  /// [tail] with [tone] (1 to 4, or 5 for none) marked on its last vowel
  /// group.
  static String _applyTone(String tail, int tone) {
    final chars = tail.characters.toList();
    final group = _lastVowelGroup(chars);
    if (group.isEmpty) return tail;
    final target = _toneTarget(chars, group);
    for (final index in group) {
      final (base, current) = _split(chars[index]);
      if (current != 0) chars[index] = _withCase(_toned(base, 0), chars[index]);
    }
    if (tone == 5) return chars.join();
    final (base, _) = _split(chars[target]);
    chars[target] = _withCase(_toned(base, tone), chars[target]);
    return chars.join();
  }

  /// The indexes of the last contiguous run of vowels in [chars].
  static List<int> _lastVowelGroup(List<String> chars) {
    var end = chars.length;
    while (end > 0 && !_isVowel(chars[end - 1])) {
      end--;
    }
    if (end == 0) return const [];
    var start = end;
    while (start > 0 && _isVowel(chars[start - 1])) {
      start--;
    }
    return [for (var i = start; i < end; i++) i];
  }

  /// Where the tone goes: the `a`, else the `o`, else the `e`, else the last
  /// vowel of the group (which puts `iu` on `u` and `ui` on `i`).
  static int _toneTarget(List<String> chars, List<int> group) {
    for (final letter in const ['a', 'o', 'e']) {
      for (final index in group) {
        if (_split(chars[index]).$1 == letter) return index;
      }
    }
    return group.last;
  }

  static bool _hasVowelGroup(String tail) =>
      _lastVowelGroup(tail.characters.toList()).isNotEmpty;

  /// The trailing run of pinyin letters in [word].
  static String _pinyinTail(String word) {
    var start = word.length;
    while (start > 0 && _isPinyinLetter(word[start - 1])) {
      start--;
    }
    return word.substring(start);
  }

  static bool _isPinyinLetter(String char) {
    final lower = char.toLowerCase();
    return RegExp('[a-z]').hasMatch(lower) || _reverse.containsKey(lower);
  }

  static bool _isVowel(String char) => _reverse.containsKey(char.toLowerCase());

  /// The base vowel and the tone of [char], tone 0 when unmarked.
  static (String, int) _split(String char) =>
      _reverse[char.toLowerCase()] ?? (char.toLowerCase(), 0);

  static String _toned(String base, int tone) {
    final row = _tones[base.toLowerCase()];
    if (row == null) return base;
    return row.characters.elementAt(tone);
  }

  static String _matchCase(String value, String original) =>
      original == original.toUpperCase() ? value.toUpperCase() : value;

  static String _withCase(String value, String original) {
    final isUpper =
        original == original.toUpperCase() &&
        original != original.toLowerCase();
    return isUpper ? value.toUpperCase() : value;
  }

  static bool _hasComposingIn(TextEditingValue value) {
    final composing = value.composing;
    return composing.isValid &&
        !composing.isCollapsed &&
        composing.start <= composing.end &&
        composing.end <= value.text.length;
  }

  static bool _atEndOf(TextEditingValue value) {
    final selection = value.selection;
    return selection.isValid &&
        selection.isCollapsed &&
        selection.extentOffset == value.composing.end;
  }

  static const Map<String, int> _toneDigits = {
    '1': 1,
    '2': 2,
    '3': 3,
    '4': 4,
    '5': 5,
    '0': 5,
  };

  /// Every vowel and its toned forms, index 0 being no tone and 1 to 4 the
  /// first to fourth tones.
  static const Map<String, String> _tones = {
    'a': 'aāáǎà',
    'o': 'oōóǒò',
    'e': 'eēéěè',
    'i': 'iīíǐì',
    'u': 'uūúǔù',
    'ü': 'üǖǘǚǜ',
  };

  static final Map<String, (String, int)> _reverse = {
    for (final entry in _tones.entries)
      for (final (tone, char) in entry.value.characters.indexed)
        char: (entry.key, tone),
  };
}
