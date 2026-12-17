import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Composes Vietnamese text typed in Telex.
///
/// Telex types Vietnamese letters with ASCII keys:
///
/// - `aa`, `ee` and `oo` become `â`, `ê` and `ô`; `aw`, `ow` and `uw` become
///   `ă`, `ơ` and `ư` (and `uow` becomes `ươ`); `dd` becomes `đ`.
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
/// A tone key pressed twice removes the tone and is consumed: `as` is `á`,
/// `ass` is `a`. When a modifier has nothing to change it is typed as an
/// ordinary letter, so English words still type as themselves.
///
/// The stage keeps the word in the target's composing range, so it works in
/// front of the default composing stage or on its own.
final class TelexStage extends InputStage {
  /// Creates a Telex composing stage.
  TelexStage();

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
  void reset() {}

  @override
  void dispose() {}

  bool _type(TextTarget target, String char) {
    final value = target.value;
    final composing = value.composing;
    final hasComposing = _hasComposingIn(value);
    if (hasComposing && !_atEndOf(value)) {
      target.finishComposing();
      target.setComposing(char);
      return true;
    }
    final word = hasComposing
        ? value.text.substring(composing.start, composing.end)
        : '';
    final transformed = _transform(word, char);
    target.setComposing(_repositionTone(transformed ?? '$word$char'));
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
    target.setComposing(
      _repositionTone(word.characters.skipLast(1).toString()),
    );
    return true;
  }

  static void _finishWord(TextTarget target) {
    if (_hasComposingIn(target.value)) target.finishComposing();
  }

  /// The Telex meaning of [char] in [word], or null when it has none and
  /// must be typed literally.
  static String? _transform(String word, String char) {
    return switch (char.toLowerCase()) {
      's' => _applyTone(word, 1),
      'f' => _applyTone(word, 2),
      'r' => _applyTone(word, 3),
      'x' => _applyTone(word, 4),
      'j' => _applyTone(word, 5),
      'z' => _removeTone(word),
      'a' || 'e' || 'o' || 'w' => _applyQuality(word, char.toLowerCase()),
      'd' => _applyD(word),
      _ => null,
    };
  }

  /// Applies tone [tone] to the last syllable of [word].
  ///
  /// Any tone already on the syllable is replaced; when it is the same tone,
  /// it is removed instead (the second key toggles it off).
  static String? _applyTone(String word, int tone) {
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
    if (already) return chars.join();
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

  /// Applies the Telex quality mark [letter] (`a`, `e`, `o` or `w`) to
  /// [word], keeping any tone.
  static String? _applyQuality(String word, String letter) {
    final chars = word.characters.toList();
    final start = _lastSyllableStart(chars);
    final syllable = chars.sublist(start);
    final vowels = _vowelIndexes(syllable);
    if (vowels.isEmpty) return null;
    final lastIndex = start + vowels.last;
    final (base, tone) = _split(chars[lastIndex]);
    if (letter == 'w') {
      final marked = switch (base) {
        'a' => 'ă',
        'o' => 'ơ',
        'u' => 'ư',
        _ => null,
      };
      if (marked == null) return null;
      // `uo` + `w` marks both vowels, as in `ươ`.
      if (base == 'o' && vowels.length >= 2) {
        final previousIndex = start + vowels[vowels.length - 2];
        final (previousBase, previousTone) = _split(chars[previousIndex]);
        if (previousBase == 'u') {
          chars[previousIndex] = _withCase(
            _tonedForm('ư', previousTone),
            chars[previousIndex],
          );
          chars[lastIndex] = _withCase(_tonedForm('ơ', tone), chars[lastIndex]);
          return chars.join();
        }
      }
      chars[lastIndex] = _withCase(_tonedForm(marked, tone), chars[lastIndex]);
      return chars.join();
    }
    // The doubled letter must end the syllable: `ba` + `a` is `bâ`, but
    // `ban` + `a` just types another `a`.
    if (vowels.last != syllable.length - 1 || base != letter) return null;
    final marked = switch (letter) {
      'a' => 'â',
      'e' => 'ê',
      'o' => 'ô',
      _ => null,
    };
    if (marked == null) return null;
    chars[lastIndex] = _withCase(_tonedForm(marked, tone), chars[lastIndex]);
    return chars.join();
  }

  /// Turns a trailing `d` of [word] into `đ`.
  static String? _applyD(String word) {
    final chars = word.characters.toList();
    if (chars.isEmpty) return null;
    final last = chars.last;
    if (last.toLowerCase() != 'd') return null;
    chars[chars.length - 1] = last == 'D' ? 'Đ' : 'đ';
    return chars.join();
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
    if (syllable.isNotEmpty &&
        syllable[0].toLowerCase() == 'g' &&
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
