import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A small Vietnamese Telex input stage.
///
/// Telex turns plain letters into marked ones as they are typed:
///
/// - `aa` becomes `â` (the second `a` circumflexes the first),
/// - `dd` becomes `đ` (the second `d` strokes the first), and
/// - `s` after a vowel in the word puts an acute accent on the last
///   vowel (`as` becomes `á`, `toans` becomes `toán`), instead of
///   typing an `s` of its own.
///
/// Anything else is left to the pipeline. The stage keeps no state of
/// its own: it reads the word already typed before the cursor, so an
/// edit from elsewhere can never leave it out of step.
final class TelexStage extends InputStage {
  /// Creates a Telex stage.
  const TelexStage();

  /// Telex composes script, not words: it runs in name, address and
  /// no-autocorrect fields too, and stays off in obscured ones.
  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    if (event.type != LayeredKeyboardEventType.keyTap) return false;
    final action = event.effectiveAction;
    if (action is! CharacterAction) return false;
    final typed = event.character ?? action.character;
    if (typed.runes.length != 1) return false;
    final replacement = _replacementFor(typed, target);
    if (replacement == null) return false;
    target.replaceRange(replacement.range, replacement.text);
    return true;
  }

  @override
  void reset() {}

  @override
  void dispose() {}

  /// What typing [typed] into [target] should replace, or null to let
  /// the letter type as itself.
  ({TextRange range, String text})? _replacementFor(
    String typed,
    TextTarget target,
  ) {
    final value = target.value;
    final selection = value.selection;
    if (!selection.isValid || !selection.isCollapsed) return null;
    final text = value.text;
    final cursor = selection.start.clamp(0, text.length);
    if (cursor == 0) return null;
    final before = text.substring(0, cursor);
    final graphemes = before.characters.toList();
    if (graphemes.isEmpty) return null;
    final last = graphemes.last;
    final lastStart = cursor - last.length;

    if (typed == 'a' || typed == 'A') {
      if (last == 'a') {
        return (range: TextRange(start: lastStart, end: cursor), text: 'â');
      }
      if (last == 'A') {
        return (range: TextRange(start: lastStart, end: cursor), text: 'Â');
      }
      return null;
    }
    if (typed == 'd' || typed == 'D') {
      if (last == 'd') {
        return (range: TextRange(start: lastStart, end: cursor), text: 'đ');
      }
      if (last == 'D') {
        return (range: TextRange(start: lastStart, end: cursor), text: 'Đ');
      }
      return null;
    }
    if (typed == 's' || typed == 'S') {
      var start = 0;
      for (var i = graphemes.length - 1; i >= 0; i--) {
        final grapheme = graphemes[i];
        if (!_letter.hasMatch(grapheme)) break;
        final acute = _acute[grapheme];
        if (acute != null) {
          var offset = 0;
          for (var j = 0; j < i; j++) {
            offset += graphemes[j].length;
          }
          start = offset;
          return (
            range: TextRange(start: start, end: start + grapheme.length),
            text: acute,
          );
        }
      }
      return null;
    }
    return null;
  }

  static final RegExp _letter = RegExp(r'^\p{L}$', unicode: true);

  /// The acute-accented form of each vowel Telex can mark, both cases.
  static const Map<String, String> _acute = {
    'a': 'á',
    'ă': 'ắ',
    'â': 'ấ',
    'e': 'é',
    'ê': 'ế',
    'i': 'í',
    'o': 'ó',
    'ô': 'ố',
    'ơ': 'ớ',
    'u': 'ú',
    'ư': 'ứ',
    'y': 'ý',
    'A': 'Á',
    'Ă': 'Ắ',
    'Â': 'Ấ',
    'E': 'É',
    'Ê': 'Ế',
    'I': 'Í',
    'O': 'Ó',
    'Ô': 'Ố',
    'Ơ': 'Ớ',
    'U': 'Ú',
    'Ư': 'Ứ',
    'Y': 'Ý',
  };
}

/// The Vietnamese language typed with a [TelexStage].
///
/// Registered in a `KeyboardLanguageRegistry`, it chooses the US letters
/// keymap and carries the stage `LayeredKeyboardInput` appends after its
/// composer's own stages.
final telexLanguage = KeyboardLanguage(
  id: 'vi',
  name: 'Vietnamese',
  nativeName: 'Tiếng Việt',
  alphabet: 'abcdefghijklmnopqrstuvwxyz',
  accents: {
    'a': 'âăáàảãạ',
    'd': 'đ',
    'e': 'êéèẻẽẹ',
    'o': 'ôơóòỏõọ',
    'u': 'ưứùủũụ',
    'y': 'ýỳỷỹỵ',
  },
  textKeymap: UsEnKeymap.standard,
  createInputStages: _createTelexInputStages,
);

List<InputStage> _createTelexInputStages() => [const TelexStage()];
