import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Composes a dead key with the next typed character.
///
/// A dead key is a key that types nothing on its own: it waits for the next
/// character and, when the two have a precomposed form, types that instead.
/// `´` then `e` types `é`; `´` then `x` keeps the `´` and types `x` after it.
///
/// The stage is data driven. `combinations` maps each dead key to the
/// characters it composes with, and the keys of that map are the dead keys
/// themselves. A dead key that does not compose commits `standalone`'s text
/// for it (its own text by default) when Space is typed, and stays as typed
/// when any other character follows.
///
/// ```dart
/// final stage = DeadKeyStage(
///   combinations: const {
///     '´': {'a': 'á', 'e': 'é', 'o': 'ó'},
///     '`': {'a': 'à', 'e': 'è'},
///   },
/// );
/// ```
///
/// An uppercase base falls back to its lowercase entry, uppercased, so a
/// table only lists lowercase pairs unless a language's casing differs
/// (Turkish `i` to `İ`, for example, which a table lists exactly).
///
/// The dead key stays in the composing range while it waits, so Backspace
/// cancels it and the target's IME sees the range as usual. Like other
/// script composers it is off in password fields and in fields for addresses
/// and numbers, where a dead key types itself.
final class DeadKeyStage extends InputStage {
  /// Creates a dead-key stage from a composition table.
  ///
  /// Every first-level key of [combinations] is a dead key; its value maps
  /// the characters it composes with to their precomposed forms.
  /// [standalone] overrides what a dead key commits when Space is typed after
  /// it, by dead key; a dead key without an entry commits itself.
  DeadKeyStage({
    required Map<String, Map<String, String>> combinations,
    Map<String, String> standalone = const {},
  }) : _combinations = {
         for (final entry in combinations.entries)
           entry.key: Map.unmodifiable(entry.value),
       },
       _standalone = Map.unmodifiable(standalone);

  final Map<String, Map<String, String>> _combinations;
  final Map<String, String> _standalone;

  String? _pending;
  TextEditingValue? _expected;

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    if (_expected != null && target.value != _expected) reset();
    final action = event.effectiveAction;
    final pending = _pending;
    if (pending == null) {
      if (action is! CharacterAction) return false;
      final character = event.character ?? action.character;
      if (!_combinations.containsKey(character)) return false;
      return _start(target, character);
    }
    if (action is CharacterAction) {
      final character = event.character ?? action.character;
      final composed = _compose(pending, character);
      if (composed != null) {
        // Close the range: the composed text is done, not still being
        // composed, and a field without word work must not be left with an
        // open range.
        target.setComposing(composed);
        target.finishComposing();
        reset();
        return true;
      }
      if (character == pending) {
        // The same dead key twice types its standalone mark instead of
        // waiting forever for a base character.
        target.commitText(_standalone[pending] ?? pending);
        reset();
        return true;
      }
      if (_combinations.containsKey(character)) {
        // A different dead key replaces the first instead of composing with
        // it.
        target.setComposing(character);
        _pending = character;
        _expected = target.value;
        return true;
      }
      // No pair: the dead key stays as typed, and the character is typed
      // after it by the rest of the pipeline.
      target.finishComposing();
      reset();
      return false;
    }
    if (action is BackspaceAction) {
      target.setComposing('');
      reset();
      return true;
    }
    if (action is SpaceAction) {
      target.setComposing(_standalone[pending] ?? pending);
      target.finishComposing();
      reset();
      return true;
    }
    // Any other action commits the dead key and goes on to the pipeline.
    target.finishComposing();
    reset();
    return false;
  }

  /// Starts waiting on [dead], keeping any composing word before it.
  bool _start(TextTarget target, String dead) {
    final value = target.value;
    // A composing word before the dead key is committed first, so the dead
    // key starts a range of its own, at the cursor wherever it is in it.
    if (_hasComposingIn(value)) target.finishComposing();
    target.setComposing(dead);
    _pending = dead;
    _expected = target.value;
    return true;
  }

  String? _compose(String dead, String base) {
    final table = _combinations[dead]!;
    final exact = table[base];
    if (exact != null) return exact;
    final lower = base.toLowerCase();
    if (lower == base) return null;
    return table[lower]?.toUpperCase();
  }

  /// Commits a waiting dead key, keeping its text, and forgets the pending
  /// state.
  @override
  void finish(TextTarget target) {
    if (_pending != null &&
        _expected == target.value &&
        _hasComposingIn(target.value)) {
      target.finishComposing();
    }
    reset();
  }

  @override
  void reset() {
    _pending = null;
    _expected = null;
  }

  @override
  void dispose() => reset();

  static bool _hasComposingIn(TextEditingValue value) {
    final composing = value.composing;
    return composing.isValid &&
        !composing.isCollapsed &&
        composing.start <= composing.end &&
        composing.end <= value.text.length;
  }
}
