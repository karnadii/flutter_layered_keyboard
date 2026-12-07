import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../input/text_target.dart';
import '../input/text_target_edits.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'composer_rules.dart';
import 'macro_expansion.dart';

/// The input composer pipeline between a keyboard and a [TextTarget].
///
/// One key event runs through four stages:
///
/// 1. **Macro expansion**: a [MacroSequenceAction] becomes its steps, so the
///    rest of the pipeline sees one action at a time.
/// 2. **Word**: an active composing range is extended by typing and shortened
///    by Backspace, which is what a word composer or an input method needs.
/// 3. **Punctuation**: two spaces after a word become a period and a space.
/// 4. **Auto-capitalization**: [shiftFor] says whether Shift should be on.
///
/// The composer edits through [TextTarget], so a field's formatters and
/// callbacks run, and it batches its edits so the field hears once per key.
/// Obscured and non-prose fields, as described by [TextTargetHints], never get
/// the double-space period.
///
/// A host that builds suggestions or its own word composer can drive one
/// directly with the target of the focused field:
///
/// ```dart
/// final target = LayeredKeyboardInput.textTargetOf(context)?.value;
/// final composer = InputComposer(enableDoubleSpacePeriod: true);
/// composer.handle(event, target!);
/// ```
///
/// Dead keys, transliteration and CJK input are not implemented; they belong
/// in the word stage when they come.
class InputComposer {
  /// Creates a composer.
  ///
  /// [enableDoubleSpacePeriod] turns two spaces after a word into a period
  /// and a space. [useSpacesForTab] and [tabSize] decide what Tab inserts.
  /// [clock] replaces [DateTime.now] for the double-space timing, for tests.
  InputComposer({
    this.enableDoubleSpacePeriod = false,
    this.useSpacesForTab = false,
    int tabSize = 4,
    DateTime Function()? clock,
  }) : tabSize = tabSize.clamp(1, 8),
       _clock = clock ?? DateTime.now;

  /// Whether two spaces after a word become a period and a space.
  ///
  /// Obscured and non-prose fields never get the period, whatever this says.
  final bool enableDoubleSpacePeriod;

  /// Whether Tab inserts spaces rather than a tab character.
  final bool useSpacesForTab;

  /// How many spaces Tab inserts when [useSpacesForTab] is true.
  final int tabSize;

  final DateTime Function() _clock;

  static const Duration _doubleSpaceWindow = Duration(milliseconds: 300);
  static final RegExp _wordCharRegExp = RegExp(r'[\p{L}\p{N}_]', unicode: true);
  static final RegExp _spaceOrPunctuationRegExp = RegExp(r'[\s.!?]');

  DateTime? _lastSpaceTapTime;
  int? _lastSpaceCursorOffset;
  Object? _lastSpaceStateKey;
  String? _lastSpaceTextSnapshot;

  TextTarget? _watchedTarget;
  StreamSubscription<TextEditingValue>? _watch;

  /// Runs [event] through the pipeline on [target].
  ///
  /// Every edit of the event, including each step of a macro, is batched into
  /// one update of the field.
  ///
  /// [stateKey] identifies the field behind [target] for the punctuation
  /// stage. It defaults to the text, so a caller that keeps using one field
  /// across calls should pass that field or its target.
  ///
  /// [enableDoubleSpacePeriod] overrides the setting of the composer for this
  /// event.
  void handle(
    LayeredKeyboardEvent event,
    TextTarget target, {
    Object? stateKey,
    bool? enableDoubleSpacePeriod,
  }) {
    if (!_typesSomething(event)) return;
    _watchTarget(target);
    final allowPeriod =
        (enableDoubleSpacePeriod ?? this.enableDoubleSpacePeriod) &&
        _allowsDoubleSpacePeriod(target.hints);
    target.batch(() {
      for (final step in expandMacroSequence(event)) {
        _handleStep(step, target, stateKey: stateKey, allowPeriod: allowPeriod);
      }
    });
  }

  /// The Shift state the keyboard should show after [event], or null to leave
  /// it alone.
  ///
  /// [before] and [after] are the field values around the event. Tapping
  /// Shift, Caps Lock or a modifier returns null, and Caps Lock suppresses
  /// automatic capitalization. Moving the cursor only ever returns false, to
  /// release an automatic capital.
  bool? shiftFor(
    LayeredKeyboardEvent event, {
    required TextEditingValue before,
    required TextEditingValue after,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    if (!_typesSomething(event)) return null;
    final action = event.effectiveAction;
    if (action is ShiftAction ||
        action is CapsLockAction ||
        action is ModifierAction) {
      return null;
    }
    if (isCursorMovementAction(action)) {
      final wasCapital =
          shouldCapitalizeAt(before, textCapitalization) &&
          !shouldCapitalizeAt(after, textCapitalization);
      return wasCapital ? false : null;
    }
    if (textCapitalization == TextCapitalization.none || event.isCapsLocked) {
      return null;
    }
    return shouldCapitalizeAt(after, textCapitalization);
  }

  /// Forgets the pending double-space, as when another field gets focus or
  /// the cursor moves.
  void reset() => _resetPunctuation();

  void _handleStep(
    LayeredKeyboardEvent event,
    TextTarget target, {
    Object? stateKey,
    required bool allowPeriod,
  }) {
    final action = event.effectiveAction;
    if (_isNonEditingAction(action) ||
        isCursorMovementAction(action) ||
        action is SelectAllAction) {
      _resetPunctuation();
      return;
    }
    if (_composeWord(event, target)) return;
    if (_punctuate(
      event,
      target,
      stateKey: stateKey,
      allowPeriod: allowPeriod,
    )) {
      return;
    }
    _edit(event, target);
  }

  // Word stage.

  /// Extends or shrinks the composing range, when the cursor is at its end.
  ///
  /// Returns whether the event was consumed.
  bool _composeWord(LayeredKeyboardEvent event, TextTarget target) {
    final value = target.value;
    final composing = value.composing;
    if (!composing.isValid || composing.isCollapsed) return false;
    final selection = value.selection;
    final isAtEnd =
        selection.isValid &&
        selection.isCollapsed &&
        selection.extentOffset == composing.end;
    final action = event.effectiveAction;
    if (action is CharacterAction || action is MacroAction) {
      if (!isAtEnd) {
        target.finishComposing();
        return false;
      }
      final typed = action is CharacterAction
          ? (event.character ?? action.value)
          : (action as MacroAction).value;
      final word = value.text.substring(composing.start, composing.end);
      target.setComposing('$word$typed');
      return true;
    }
    if (action is BackspaceAction) {
      if (!isAtEnd) {
        target.finishComposing();
        return false;
      }
      final word = value.text.substring(composing.start, composing.end);
      target.setComposing(word.characters.skipLast(1).toString());
      return true;
    }
    // A separator or another action ends the word, then edits as usual.
    target.finishComposing();
    return false;
  }

  // Punctuation stage.

  bool _punctuate(
    LayeredKeyboardEvent event,
    TextTarget target, {
    Object? stateKey,
    required bool allowPeriod,
  }) {
    if (event.effectiveAction is! SpaceAction) {
      _resetPunctuation();
      return false;
    }
    final value = target.value;
    final text = value.text;
    final selection = value.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, text.length)
        : text.length;
    final end = selection.isValid
        ? selection.end.clamp(0, text.length)
        : text.length;
    final hasSelection = end > start;
    final key = stateKey ?? text;
    if (_lastSpaceStateKey != null && !_sameStateKey(_lastSpaceStateKey, key)) {
      _resetPunctuation();
    }

    final before = text.substring(0, start);
    final after = text.substring(end);
    final resultText = '$before $after';
    final now = _clock();
    final canDoubleTap =
        allowPeriod && event.type == LayeredKeyboardEventType.keyTap;
    final followsPlainWord =
        before.length >= 2 &&
        before.endsWith(' ') &&
        !_spaceOrPunctuationRegExp.hasMatch(before[before.length - 2]);

    if (canDoubleTap &&
        !hasSelection &&
        _lastSpaceTapTime != null &&
        now.difference(_lastSpaceTapTime!) < _doubleSpaceWindow &&
        start == _lastSpaceCursorOffset &&
        _lastSpaceTextSnapshot == text &&
        followsPlainWord) {
      _resetPunctuation();
      target.replaceRange(TextRange(start: start - 1, end: start), '. ');
      return true;
    }

    if (canDoubleTap) {
      _lastSpaceTapTime = now;
      _lastSpaceCursorOffset = start + 1;
      _lastSpaceStateKey = stateKey ?? resultText;
      _lastSpaceTextSnapshot = resultText;
    } else {
      _resetPunctuation();
    }
    return false;
  }

  void _resetPunctuation() {
    _lastSpaceTapTime = null;
    _lastSpaceCursorOffset = null;
    _lastSpaceStateKey = null;
    _lastSpaceTextSnapshot = null;
  }

  static bool _sameStateKey(Object? a, Object? b) => identical(a, b) || a == b;

  /// Whether two spaces may end a sentence with a period.
  ///
  /// Obscured and non-prose fields must not gain a `. ` from a habit that only
  /// makes sense in running text.
  static bool _allowsDoubleSpacePeriod(TextTargetHints hints) {
    if (hints.isObscured || !hints.isAutocorrectEnabled) return false;
    final index = hints.inputType.index;
    return index != TextInputType.emailAddress.index &&
        index != TextInputType.url.index &&
        index != TextInputType.webSearch.index &&
        index != TextInputType.number.index &&
        index != TextInputType.phone.index &&
        index != TextInputType.datetime.index &&
        index != TextInputType.twitter.index &&
        index != TextInputType.visiblePassword.index;
  }

  // Edit stage.

  void _edit(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    final value = target.value;
    final span = editingSpan(value);
    switch (action) {
      case CharacterAction():
        target.replaceRange(span, event.character ?? action.value);
      case MacroAction():
        target.replaceRange(span, action.value);
      case MacroSequenceAction():
        // Expanded before the stages run.
        break;
      case TabAction():
        target.replaceRange(span, useSpacesForTab ? ' ' * tabSize : '\t');
      case ClearAction():
        target.replaceRange(TextRange(start: 0, end: value.text.length), '');
      case BackspaceAction():
        final hasSelection = span.end > span.start;
        target.deleteSurrounding(hasSelection ? 0 : 1, 0);
      case DeleteWordAction():
        _deleteWord(target);
      case EnterAction():
        target.replaceRange(span, '\n');
      case SpaceAction():
        target.replaceRange(span, ' ');
      case SelectAllAction():
      case UndoAction():
      case RedoAction():
      case DismissKeyboardAction():
      case ArrowLeftAction():
      case ArrowRightAction():
      case ArrowUpAction():
      case ArrowDownAction():
      case HomeAction():
      case EndAction():
      case PageUpAction():
      case PageDownAction():
      case ShiftAction():
      case CapsLockAction():
      case ModifierAction():
      case LayerToAction():
      case LayerMomentaryAction():
      case LayerToggleAction():
      case LayerStickyAction():
      case TransparentAction():
      case HoldTapAction():
      case NoopAction():
      case SpacerAction():
      case CustomAction():
        break;
    }
  }

  void _deleteWord(TextTarget target) {
    final value = target.value;
    final text = value.text;
    final selection = value.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, text.length)
        : text.length;
    final end = selection.isValid
        ? selection.end.clamp(0, text.length)
        : text.length;
    if (end > start) {
      target.replaceRange(TextRange(start: start, end: end), '');
      return;
    }
    if (start == 0) return;

    final chars = text.substring(0, start).characters.toList();
    var i = chars.length;
    while (i > 0 && chars[i - 1].trim().isEmpty) {
      i--;
    }
    if (i == 0) {
      target.replaceRange(TextRange(start: 0, end: start), '');
      return;
    }

    final isTargetingWordChars = _wordCharRegExp.hasMatch(chars[i - 1]);
    while (i > 0) {
      final grapheme = chars[i - 1];
      if (grapheme.trim().isEmpty) break;
      if (_wordCharRegExp.hasMatch(grapheme) != isTargetingWordChars) break;
      i--;
    }

    var wordStart = chars.sublist(0, i).join().length;
    if (wordStart > 0 && text[wordStart - 1] == ' ') {
      wordStart--;
    }
    target.replaceRange(TextRange(start: wordStart, end: start), '');
  }

  // Shared with the callers.

  void _watchTarget(TextTarget target) {
    if (identical(_watchedTarget, target)) return;
    _watch?.cancel();
    _resetPunctuation();
    _watchedTarget = target;
    _watch = target.externalChanges.listen(
      (_) => _resetPunctuation(),
      onDone: () {
        if (!identical(_watchedTarget, target)) return;
        _resetPunctuation();
        _watchedTarget = null;
        _watch = null;
      },
    );
  }

  static bool _typesSomething(LayeredKeyboardEvent event) =>
      event.type == LayeredKeyboardEventType.keyTap ||
      event.type == LayeredKeyboardEventType.keyRepeat;

  static bool _isNonEditingAction(KeyboardAction action) =>
      action is ShiftAction ||
      action is CapsLockAction ||
      action is ModifierAction ||
      action is LayerToAction ||
      action is LayerMomentaryAction ||
      action is LayerToggleAction ||
      action is LayerStickyAction ||
      action is TransparentAction ||
      action is HoldTapAction ||
      action is NoopAction ||
      action is SpacerAction ||
      action is CustomAction ||
      action is UndoAction ||
      action is RedoAction ||
      action is DismissKeyboardAction;
}
