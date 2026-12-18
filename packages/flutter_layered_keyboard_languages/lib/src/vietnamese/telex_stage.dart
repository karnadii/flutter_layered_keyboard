import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Composes Vietnamese text typed in Telex.
///
/// Telex types Vietnamese letters with ASCII keys:
///
/// - `aa`, `ee` and `oo` become `â`, `ê` and `ô`; `aw`, `ow` and `uw` become
///   `ă`, `ơ` and `ư` (and `uow` becomes `ươ`); `dd` becomes `đ`. A standalone
///   `w` is `ư`, so `tw` is `tư` and `w` alone is `ư`.
/// - `s`, `f`, `r`, `x` and `j` add the acute, grave, hook above, tilde and
///   dot below tones; `z` removes a tone.
///
/// A modifier applies to the syllable being typed, so `hoa` + `s` is `hóa`
/// but `hoan` + `s` is `hoán`: the tone sits on the marked vowel when there is
/// one, otherwise on the last vowel before a final consonant and on the
/// second-to-last vowel without one. The `u` of `qu` and the `i` of `gi`
/// before another vowel count as part of the onset, so `quy` + `s` is `quý`
/// and `gia` + `f` is `già`.
///
/// A mark can be typed late: `tana` is `tân`, `khongo` is `không`, `dangd`
/// is `đang`, and `muoiw` is `mươi`.
///
/// Pressing the same modifier again undoes its mark and types the key: `as`
/// is `á` but `ass` is `as`, and `aw` is `ă` but `aww` is `aw`. `z` only
/// removes the tone.
///
/// The stage keeps the word in the target's composing range, so it works in
/// front of the default composing stage or on its own.
final class TelexStage extends InputStage {
  /// Creates a Telex composing stage.
  TelexStage();

  /// Where a standalone `w` put its `ư`, while it is still there: undoing
  /// that mark restores the `w` instead of a `u`.
  int? _standaloneW;

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is CharacterAction) {
      return _type(target, event.character ?? action.character);
    }
    if (action is BackspaceAction) return _backspace(target);
    // Any other action ends the word and goes on to the pipeline.
    _finishWord(target);
    return false;
  }

  /// Commits the word being composed.
  @override
  void finish(TextTarget target) => _finishWord(target);

  @override
  void reset() {
    _standaloneW = null;
  }

  @override
  void dispose() => reset();

  bool _type(TextTarget target, String char) {
    final value = target.value;
    final composing = value.composing;
    final hasComposing = _hasComposingIn(value);
    if (!hasComposing) reset();
    if (hasComposing && !_atEndOf(value)) {
      target.finishComposing();
      reset();
      if (!_isLetter(char)) return false;
      target.setComposing(_transform('', char) ?? char);
      return true;
    }
    if (!_isLetter(char)) {
      // Punctuation and digits end the word and type after it.
      _finishWord(target);
      return false;
    }
    final word = hasComposing
        ? value.text.substring(composing.start, composing.end)
        : '';
    final transformed = _transform(word, char);
    target.setComposing(
      _repositionTone(transformed ?? _appendLiteral(word, char)),
    );
    return true;
  }

  bool _backspace(TextTarget target) {
    final value = target.value;
    if (!_hasComposingIn(value)) return false;
    if (!_atEndOf(value)) {
      target.finishComposing();
      reset();
      return false;
    }
    final composing = value.composing;
    final word = value.text.substring(composing.start, composing.end);
    final shortened = word.characters.skipLast(1).toString();
    final standaloneW = _standaloneW;
    if (standaloneW != null && standaloneW >= shortened.characters.length) {
      _standaloneW = null;
    }
    target.setComposing(_repositionTone(shortened));
    return true;
  }

  void _finishWord(TextTarget target) {
    if (_hasComposingIn(target.value)) target.finishComposing();
    reset();
  }

  /// The Telex meaning of [char] in [word], or null when it has none and
  /// must be typed literally.
  String? _transform(String word, String char) {
    return switch (char.toLowerCase()) {
      's' => _applyTone(word, 1, char),
      'f' => _applyTone(word, 2, char),
      'r' => _applyTone(word, 3, char),
      'x' => _applyTone(word, 4, char),
      'j' => _applyTone(word, 5, char),
      'z' => _removeTone(word),
      'a' || 'e' || 'o' || 'w' => _applyQuality(word, char),
      'd' => _applyD(word, char),
      _ => null,
    };
  }

  /// [word] with [char] typed literally: an `o` after `ư` becomes `ơ`, since
  /// `ưo` is not a Vietnamese pair (`trwong` is `trương`).
  static String _appendLiteral(String word, String char) {
    if (char.toLowerCase() == 'o' && word.isNotEmpty) {
      final (base, _) = _split(word.characters.last);
      if (base == 'ư') return '$word${_withCase('ơ', char)}';
    }
    return '$word$char';
  }

  /// Applies tone [tone] to the last syllable of [word].
  ///
  /// Any tone already on the syllable is replaced; when it is the same tone,
  /// it is removed and [key] is typed instead (the second key toggles it off).
  static String? _applyTone(String word, int tone, String key) {
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    final syllable = chars.sublist(start);
    final vowels = _vowelIndexes(syllable);
    if (vowels.isEmpty) return null;
    final index = start + _toneIndex(syllable, vowels);
    final already = vowels.any((i) => _split(syllable[i]).$2 == tone);
    for (final i in vowels) {
      final (base, current) = _split(chars[start + i]);
      if (current != 0) {
        chars[start + i] = _withCase(_tonedForm(base, 0), chars[start + i]);
      }
    }
    if (already) {
      chars.add(key);
      return chars.join();
    }
    final (base, _) = _split(chars[index]);
    chars[index] = _withCase(_tonedForm(base, tone), chars[index]);
    return chars.join();
  }

  /// Removes the tone of the last syllable of [word], or null if it has none.
  static String? _removeTone(String word) {
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    var changed = false;
    for (var i = start; i < chars.length; i++) {
      final (base, tone) = _split(chars[i]);
      if (tone == 0) continue;
      chars[i] = _withCase(_tonedForm(base, 0), chars[i]);
      changed = true;
    }
    return changed ? chars.join() : null;
  }

  /// Moves a syllable's tone to its canonical vowel, after the letters
  /// changed under it.
  static String _repositionTone(String word) {
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    final syllable = chars.sublist(start);
    final vowels = _vowelIndexes(syllable);
    if (vowels.isEmpty) return word;
    final toned = [
      for (final i in vowels)
        if (_split(syllable[i]).$2 != 0) i,
    ];
    if (toned.isEmpty) return word;
    final tone = _split(syllable[toned.first]).$2;
    for (final i in toned) {
      final (base, _) = _split(chars[start + i]);
      chars[start + i] = _withCase(_tonedForm(base, 0), chars[start + i]);
    }
    final index = start + _toneIndex(syllable, vowels);
    final (base, _) = _split(chars[index]);
    chars[index] = _withCase(_tonedForm(base, tone), chars[index]);
    return chars.join();
  }

  /// Applies the quality mark [key] (`a`, `e`, `o` or `w`) to [word],
  /// keeping any tone.
  ///
  /// A key whose mark is already there undoes it and types itself instead.
  String? _applyQuality(String word, String key) {
    final letter = key.toLowerCase();
    if (letter == 'w') return _applyW(word, key);
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    final syllable = chars.sublist(start);
    final vowels = _vowelIndexes(syllable);
    int? index;
    for (final i in vowels) {
      if (_plain(_split(syllable[i]).$1) == letter) index = i;
    }
    if (index == null) return null;
    final position = start + index;
    final (base, tone) = _split(chars[position]);
    if (base != letter) {
      // The mark is already there: undo it and type the key.
      chars[position] = _withCase(_tonedForm(letter, tone), chars[position]);
      _restoreStandaloneW(chars);
      chars.add(_withCase(letter, key));
      return chars.join();
    }
    final marked = switch (letter) {
      'a' => 'â',
      'e' => 'ê',
      'o' => 'ô',
      _ => null,
    };
    if (marked == null) return null;
    chars[position] = _withCase(_tonedForm(marked, tone), chars[position]);
    return chars.join();
  }

  /// Applies the horn or breve of `w`, or undoes it and types the key when it
  /// is already there.
  String? _applyW(String word, String key) {
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    final syllable = chars.sublist(start);
    final vowels = _vowelIndexes(syllable);
    // The u of qu is a glide, not a markable vowel.
    final markable = [
      for (final i in vowels)
        if (!_isQuGlide(syllable, i)) i,
    ];
    if (markable.any((i) => _isWMarked(chars[start + i]))) {
      _restoreStandaloneW(chars);
      for (final i in markable) {
        final index = start + i;
        final (base, tone) = _split(chars[index]);
        if (!_isWMarked(chars[index])) continue;
        final unmarked = switch (base) {
          'ă' => 'a',
          'ơ' => 'o',
          'ư' => 'u',
          _ => base,
        };
        chars[index] = _withCase(_tonedForm(unmarked, tone), chars[index]);
      }
      chars.add(_withCase('w', key));
      return chars.join();
    }
    if (markable.isEmpty) {
      // No vowel to horn: w itself is ư.
      chars.add(_withCase('ư', key));
      _standaloneW = chars.length - 1;
      return chars.join();
    }
    // A u right before another vowel takes the horn, and a following o
    // becomes ơ: `muoi` + w is `mươi` and `mua` + w is `mưa`.
    for (var i = markable.length - 1; i >= 0; i--) {
      if (i + 1 >= markable.length) continue;
      final index = markable[i];
      if (markable[i + 1] != index + 1) continue;
      final (base, _) = _split(syllable[index]);
      if (base != 'u') continue;
      final position = start + index;
      final (_, tone) = _split(chars[position]);
      chars[position] = _withCase(_tonedForm('ư', tone), chars[position]);
      final next = start + markable[i + 1];
      final (nextBase, nextTone) = _split(chars[next]);
      if (nextBase == 'o') {
        chars[next] = _withCase(_tonedForm('ơ', nextTone), chars[next]);
      }
      return chars.join();
    }
    final last = start + markable.last;
    final (base, tone) = _split(chars[last]);
    final marked = switch (base) {
      'a' => 'ă',
      'o' => 'ơ',
      'u' => 'ư',
      _ => null,
    };
    if (marked == null) return null;
    chars[last] = _withCase(_tonedForm(marked, tone), chars[last]);
    return chars.join();
  }

  /// Puts back the `w` that a standalone `w` replaced with `ư`, if it is
  /// still there.
  void _restoreStandaloneW(List<String> chars) {
    final index = _standaloneW;
    _standaloneW = null;
    if (index == null || index >= chars.length) return;
    final (base, tone) = _split(chars[index]);
    if (base != 'ư') return;
    chars[index] = _withCase(_tonedForm('w', tone), chars[index]);
  }

  /// Marks the `d` that starts the last syllable as `đ`, or undoes it and
  /// types [key] when it already is.
  static String? _applyD(String word, String key) {
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    if (start >= chars.length) return null;
    final current = chars[start];
    final lower = current.toLowerCase();
    if (lower == 'd') {
      chars[start] = current == 'D' ? 'Đ' : 'đ';
      return chars.join();
    }
    if (lower == 'đ') {
      chars[start] = _withCase('d', current);
      chars.add(key);
      return chars.join();
    }
    return null;
  }

  /// Where the tone of a syllable goes, among its [vowels] indexes.
  static int _toneIndex(List<String> syllable, List<int> vowels) {
    var candidates = vowels;
    // The `u` of `qu` is a glide, not the syllable's vowel.
    if (syllable.length > 1 &&
        syllable[0].toLowerCase() == 'q' &&
        _split(syllable[1]).$1 == 'u') {
      candidates = [
        for (final index in candidates)
          if (index != 1) index,
      ];
    }
    // The `i` of `gi` before another vowel is a glide too.
    if (syllable.length > 1 &&
        syllable[0].toLowerCase() == 'g' &&
        _split(syllable[1]).$1 == 'i' &&
        candidates.length > 1 &&
        _split(syllable[candidates.first]).$1 == 'i') {
      candidates = candidates.sublist(1);
    }
    if (candidates.isEmpty) return vowels.last;
    final marked = [
      for (final index in candidates)
        if (_isMarked(syllable[index])) index,
    ];
    if (marked.isNotEmpty) return marked.last;
    final last = candidates.last;
    if (last < syllable.length - 1) return last;
    if (candidates.length >= 2) return candidates[candidates.length - 2];
    return last;
  }

  static List<int> _vowelIndexes(List<String> syllable) => [
    for (var i = 0; i < syllable.length; i++)
      if (_isVowel(syllable[i])) i,
  ];

  /// Whether the vowel at [index] is the `u` of `qu`.
  static bool _isQuGlide(List<String> syllable, int index) =>
      index == 1 &&
      syllable.length > 1 &&
      syllable[0].toLowerCase() == 'q' &&
      _split(syllable[1]).$1 == 'u';

  /// Start of the trailing run of letters, the syllable being typed.
  static int _lastSyllableStart(List<String> chars) {
    var index = chars.length;
    while (index > 0 && _isLetter(chars[index - 1])) {
      index--;
    }
    return index;
  }

  static bool _isLetter(String char) =>
      char.toLowerCase() != char.toUpperCase();

  static bool _isVowel(String char) => _reverse.containsKey(char.toLowerCase());

  static bool _isMarked(String char) =>
      const {'ă', 'â', 'ê', 'ô', 'ơ', 'ư'}.contains(_split(char).$1);

  static bool _isWMarked(String char) =>
      const {'ă', 'ơ', 'ư'}.contains(_split(char).$1);

  /// The plain vowel of a marked [base]: `ê` is `e`, `ơ` is `o`, `ư` is `u`.
  static String _plain(String base) => switch (base) {
    'ă' || 'â' => 'a',
    'ê' => 'e',
    'ô' || 'ơ' => 'o',
    'ư' => 'u',
    _ => base,
  };

  static (String, int) _split(String char) =>
      _reverse[char.toLowerCase()] ?? (char.toLowerCase(), 0);

  static String _tonedForm(String base, int tone) {
    final row = _toned[base.toLowerCase()];
    if (row == null) return base;
    return row.characters.elementAt(tone);
  }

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

  /// Every vowel and its toned forms, index 0 being no tone and 1 to 5 the
  /// acute, grave, hook above, tilde and dot below.
  static const Map<String, String> _toned = {
    'a': 'aáàảãạ',
    'ă': 'ăắằẳẵặ',
    'â': 'âấầẩẫậ',
    'e': 'eéèẻẽẹ',
    'ê': 'êếềểễệ',
    'i': 'iíìỉĩị',
    'o': 'oóòỏõọ',
    'ô': 'ôốồổỗộ',
    'ơ': 'ơớờởỡợ',
    'u': 'uúùủũụ',
    'ư': 'ưứừửữự',
    'y': 'yýỳỷỹỵ',
  };

  static final Map<String, (String, int)> _reverse = {
    for (final entry in _toned.entries)
      for (final (tone, char) in entry.value.characters.indexed)
        char: (entry.key, tone),
  };
}
