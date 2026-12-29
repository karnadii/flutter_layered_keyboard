import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../clipboard/clipboard_actions.dart';
import '../clipboard/clipboard_history.dart';
import '../input/text_target.dart';
import '../input/text_target_edits.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'composer_rules.dart';
import 'input_stage.dart';
import 'keyboard_clock.dart';
import 'macro_expansion.dart';
import 'multi_tap_stage.dart';

export 'keyboard_clock.dart';

/// The input composer pipeline between a keyboard and a [TextTarget].
///
/// One key event runs through these stages:
///
/// 1. **Macro expansion**: a [MacroSequenceAction] becomes its steps, so the
///    rest of the pipeline sees one action at a time.
/// 2. **Multi-tap**: a [MultiTapAction] key types its next character, cycling
///    through its list while the same key is pressed again within
///    [multiTapTimeout]. A letter held there settles first when any other
///    key comes, and the settled letter continues at the stages below, once.
///    This stage is always on, in front of the given stages, because
///    multi-tap keys need it.
/// 3. **Stages**: the [stages] this composer was given, then any stages a
///    language brought (`KeyboardLanguage.createInputStages`, appended by
///    `LayeredKeyboardInput` and by `attachTarget`). The first stage that
///    consumes the event wins. When the composer was given no stages, a
///    default stage runs after the language's, extending an active
///    composing range by typing and shortening it by Backspace.
/// 4. **Punctuation**: two spaces after a word become a period and a space.
/// 5. **Auto-capitalization**: [shiftFor] says whether Shift should be on.
///
/// The composer edits through [TextTarget], so a field's formatters and
/// callbacks run, and it batches its edits so the field hears once per key.
/// Obscured fields get no stage work and no double-space period. Fields for
/// names, addresses and web searches, and fields with autocorrect off, still
/// run the stages that compose a script; fields for e-mail addresses, URLs and
/// numbers don't. Multi-tap runs before that rule, so a keypad can type letters
/// there too; its letter is composing text while pending, and plain replaced
/// text where the field hides its text.
///
/// [applyEventToTarget] is the entry point: it runs a whole activation
/// on a target — text edits, cursor movement, select all, cut, copy,
/// paste and undo/redo callbacks included — and returns the Shift hint,
/// from [shiftFor]. [applyToValue] does the same for a bare value:
///
/// ```dart
/// final composer = InputComposer(enableDoubleSpacePeriod: true);
/// final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
///
/// void type(LayeredKeyboardEvent event, TextTarget target) {
///   final shift = composer.applyEventToTarget(
///     target,
///     event,
///     textCapitalization: TextCapitalization.sentences,
///   );
///   if (shift != null) keyboard.setShift(shift, isAutomatic: true);
/// }
/// ```
///
/// [handle] is the low-level stage hook underneath: it only edits text
/// on a target, with cursor movement, select all, undo/redo and the
/// field's action left to the caller. Reach for it only when building a
/// pipeline of your own on top of the stages.
///
/// Dead keys, Telex, romaji, pinyin and Hangul are [InputStage]s of
/// `flutter_layered_keyboard_languages`. Turning them into Chinese characters
/// or kanji needs a dictionary, which neither package has.
final class InputComposer {
  /// Creates a composer.
  ///
  /// [enableDoubleSpacePeriod] turns two spaces after a word into a period
  /// and a space. [useSpacesForTab] and [tabSize] decide what Tab inserts.
  /// [stages] run in order after multi-tap and before the double-space
  /// period; the first that consumes an event wins. Given any, they replace
  /// the default composing stage, which otherwise runs after a language's
  /// stages. [multiTapTimeout] is
  /// how long a multi-tap key may be pressed again to cycle its letter.
  /// [clock] replaces [DateTime.now] for the double-space timing, for tests.
  /// [clipboardHistory] also keeps what is cut or copied into a target,
  /// unless the typing is private.
  InputComposer({
    this.enableDoubleSpacePeriod = false,
    this.useSpacesForTab = false,
    int tabSize = 4,
    List<InputStage> stages = const [],
    this.multiTapTimeout = defaultMultiTapTimeout,
    this.clipboardHistory,
    KeyboardClock? clock,
  }) : tabSize = tabSize.clamp(1, 8),
       _stages = [...stages],
       _clock = clock ?? DateTime.now;

  /// How long a letter of a multi-tap key stays open for the same key again.
  static const Duration defaultMultiTapTimeout = Duration(seconds: 1);

  /// How long a press of the same multi-tap key may follow the previous one
  /// and replace its letter instead of starting a new one.
  final Duration multiTapTimeout;

  /// Whether two spaces after a word become a period and a space.
  ///
  /// Obscured and non-prose fields never get the period, whatever this says.
  final bool enableDoubleSpacePeriod;

  /// Whether Tab inserts spaces rather than a tab character.
  final bool useSpacesForTab;

  /// How many spaces Tab inserts when [useSpacesForTab] is true.
  final int tabSize;

  /// Where texts cut or copied with the keyboard are also kept, for a
  /// clipboard panel. Null keeps them only on the system clipboard.
  final ClipboardHistory? clipboardHistory;

  final List<InputStage> _stages;
  final List<InputStage> _languageStages = [];
  final KeyboardClock _clock;

  /// The stages this composer runs: the host's own first, then the stages
  /// the active language brought, if any.
  ///
  /// While the host gave none, the default composing stage runs after
  /// them.
  List<InputStage> get stages =>
      List.unmodifiable([..._stages, ..._languageStages]);

  /// Replaces the stages the active language brought with [stages],
  /// finishing and disposing the ones they replace.
  ///
  /// [target] is finished on before the swap; without it the last target this
  /// composer typed into is used, when there is one. Stages the host gave the
  /// composer are left alone. Passing the same stages again is a no-op, so
  /// re-selecting the active language keeps its composition running.
  @internal
  void replaceLanguageStages(List<InputStage> stages, {TextTarget? target}) {
    if (_sameStages(_languageStages, stages)) return;
    final finishTarget = target ?? _lastTarget;
    if (finishTarget != null) {
      for (final stage in _languageStages) {
        stage.finish(finishTarget);
      }
      if (identical(_lastTarget, finishTarget)) {
        _lastTargetProcessed = finishTarget.value;
      }
    }
    for (final stage in _languageStages) {
      stage.dispose();
    }
    _languageStages
      ..clear()
      ..addAll(stages);
  }

  /// Removes the stages the active language brought without finishing them.
  ///
  /// For teardown, when the target they would commit to is going away: each
  /// stage is reset and disposed instead of editing it. Stages the host gave
  /// the composer are left alone.
  @internal
  void discardLanguageStages() {
    if (_languageStages.isEmpty) return;
    for (final stage in _languageStages) {
      stage.reset();
      stage.dispose();
    }
    _languageStages.clear();
  }

  static bool _sameStages(List<InputStage> a, List<InputStage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void _resetStages() {
    for (final stage in _stages) {
      stage.reset();
    }
    for (final stage in _languageStages) {
      stage.reset();
    }
  }

  bool _runStages(
    LayeredKeyboardEvent event,
    TextTarget target, {
    bool allowWordWork = true,
  }) {
    for (final stage in _stages) {
      if (!allowWordWork && !stage.isScriptComposition) continue;
      if (stage.handle(event, target)) return true;
    }
    for (final stage in _languageStages) {
      if (!allowWordWork && !stage.isScriptComposition) continue;
      if (stage.handle(event, target)) return true;
    }
    // The default stage stands in for the host's own stages, so a language
    // that brings stages keeps it behind them: Hangul composes its jamo
    // first, and other letters still extend the composing word.
    return allowWordWork &&
        _stages.isEmpty &&
        _defaultStage.handle(event, target);
  }

  /// Runs the stages that may act on [target].
  ///
  /// Script stages also run in fields that only forbid word work, such as
  /// names, addresses and fields with autocorrect off. Obscured fields run
  /// none of them.
  bool _runStagesForTarget(LayeredKeyboardEvent event, TextTarget target) {
    final hints = target.hints;
    final allowWordWork = allowsWordWork(hints);
    if (!allowWordWork && !allowsScriptComposition(hints)) return false;
    return _runStages(event, target, allowWordWork: allowWordWork);
  }

  static const InputStage _defaultStage = _ComposingStage();

  // One target for every value-only call, so the composer keeps its pending
  // state between them.
  final _ValueTextTarget _valueTarget = _ValueTextTarget();

  // What the last value-only call left, to spot edits from outside between
  // them.
  TextEditingValue? _lastProcessed;

  // The target the last [applyEventToTarget] typed into, so a paste that
  // finishes late lands only while this is still the target it was asked for.
  TextTarget? _lastTarget;

  // What the last [applyEventToTarget] left in [_lastTarget], to spot edits
  // from outside between calls, before the watched stream reports them.
  TextEditingValue? _lastTargetProcessed;

  late final MultiTapStage _multiTapStage = MultiTapStage(
    timeout: multiTapTimeout,
    onTimeout: _onMultiTapTimeout,
  );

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
  /// This is the low-level stage hook: every edit of the event, including
  /// each step of a macro, is batched into one update of the field, but
  /// only text edits happen here — cursor movement, select all, undo and
  /// redo and the field's action are the caller's job. For the whole
  /// activation use [applyEventToTarget].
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
    if (!typesSomething(event)) return;
    _watchTarget(target);
    final allowPeriod =
        (enableDoubleSpacePeriod ?? this.enableDoubleSpacePeriod) &&
        allowsWordWork(target.hints);
    target.batch(() {
      for (final step in expandMacroSequence(event)) {
        _handleStep(step, target, stateKey: stateKey, allowPeriod: allowPeriod);
      }
    });
  }

  /// Whether the next character typed into [value] should be a capital.
  static bool shouldCapitalize(
    TextEditingValue value, {
    required TextCapitalization textCapitalization,
  }) => shouldCapitalizeAt(value, textCapitalization);

  /// Applies [event] to [target] in full, and returns the Shift hint from
  /// [shiftFor].
  ///
  /// Text edits go through [handle]. Cut, copy and paste run against
  /// [target] here: cut and copy never work in an obscured target, and what
  /// they take is kept in [clipboardHistory] (or the [clipboardHistory]
  /// given here) unless [isPrivate]. Paste reads the system clipboard and
  /// lands in [target] when the read finishes, unless [target] is no longer
  /// the last target this composer typed into, or [isStillAttached] says it
  /// went away by then. Undo and redo forget the pending word and call
  /// [TextTarget.undo] and [TextTarget.redo], or [onUndo] and [onRedo] when
  /// given. Cursor movement and select all write the new selection with
  /// [TextTarget.applyValue].
  ///
  /// [textCapitalization] only shapes the returned Shift hint.
  bool? applyEventToTarget(
    TextTarget target,
    LayeredKeyboardEvent event, {
    TextCapitalization textCapitalization = TextCapitalization.none,
    ClipboardHistory? clipboardHistory,
    bool isPrivate = false,
    bool Function()? isStillAttached,
    VoidCallback? onUndo,
    VoidCallback? onRedo,
  }) {
    // A value this composer did not leave in this target means the field
    // changed elsewhere, so the pending word and punctuation end now, as
    // the watched external changes would say a moment later.
    if (identical(_lastTarget, target) &&
        _lastTargetProcessed != null &&
        target.value != _lastTargetProcessed) {
      reset();
    }
    _lastTarget = target;
    final before = target.value;
    if (event.effectiveAction is MacroSequenceAction) {
      target.batch(() {
        for (final step in expandMacroSequence(event)) {
          _applyToTargetStep(
            target,
            step,
            clipboardHistory: clipboardHistory,
            isPrivate: isPrivate,
            isStillAttached: isStillAttached,
            onUndo: onUndo,
            onRedo: onRedo,
          );
        }
      });
    } else {
      _applyToTargetStep(
        target,
        event,
        clipboardHistory: clipboardHistory,
        isPrivate: isPrivate,
        isStillAttached: isStillAttached,
        onUndo: onUndo,
        onRedo: onRedo,
      );
    }
    _lastTargetProcessed = target.value;
    return shiftFor(
      event,
      before: before,
      after: target.value,
      textCapitalization: textCapitalization,
    );
  }

  /// One step of [applyEventToTarget]: a single action, macros expanded.
  void _applyToTargetStep(
    TextTarget target,
    LayeredKeyboardEvent event, {
    ClipboardHistory? clipboardHistory,
    bool isPrivate = false,
    bool Function()? isStillAttached,
    VoidCallback? onUndo,
    VoidCallback? onRedo,
  }) {
    final action = event.effectiveAction;
    if (typesSomething(event) &&
        (action is UndoAction || action is RedoAction)) {
      reset();
      final callback = action is UndoAction ? onUndo : onRedo;
      if (callback != null) {
        callback();
      } else if (action is UndoAction) {
        target.undo();
      } else {
        target.redo();
      }
      return;
    }
    if (typesSomething(event) &&
        (action is CutAction ||
            action is CopyAction ||
            action is PasteAction)) {
      // The word being composed is finished first, so the selection it leaves
      // is the one the action sees, and a paste lands after it.
      finish(target);
      if (action is PasteAction) {
        unawaited(_pasteIntoTarget(target, isStillAttached: isStillAttached));
      } else {
        final text = target.hints.isObscured
            ? null
            : selectedClipboardText(target.value);
        if (text != null) {
          setSystemClipboardText(text);
          if (!isPrivate) {
            (clipboardHistory ?? this.clipboardHistory)?.add(text);
          }
          if (action is CutAction) {
            final value = target.value;
            final selection = value.selection;
            final length = value.text.length;
            target.replaceRange(
              TextRange(
                start: selection.start.clamp(0, length),
                end: selection.end.clamp(0, length),
              ),
              '',
            );
          }
        }
      }
      return;
    }
    if (typesSomething(event) && isCursorMovementAction(action)) {
      // `arrowRight` with a letter pending only settles it, so two letters
      // of one key can be typed without waiting. The cursor stays put.
      if (action is ArrowRightAction && settleMultiTapOnArrowRight(target)) {
        return;
      }
      handle(event, target);
      target.applyValue(_moveCursor(target.value, action));
      return;
    }
    if (typesSomething(event) && action is SelectAllAction) {
      handle(event, target);
      final value = target.value;
      target.applyValue(
        value.copyWith(
          selection: TextSelection(
            baseOffset: 0,
            extentOffset: value.text.length,
          ),
        ),
      );
      return;
    }
    handle(event, target);
  }

  /// Pastes the system clipboard into [target] once it is read, if it is
  /// still the target asked for.
  Future<void> _pasteIntoTarget(
    TextTarget target, {
    bool Function()? isStillAttached,
  }) async {
    final text = await readSystemClipboardText();
    if (text == null || text.isEmpty) return;
    if (isStillAttached != null && !isStillAttached()) return;
    if (!identical(_lastTarget, target)) return;
    // The user may have gone on typing while the clipboard was read.
    finish(target);
    target.commitText(text);
    _lastTargetProcessed = target.value;
  }

  /// The result of typing [event] into [value].
  ///
  /// Only taps and repeats change anything. Undo and redo need a history, so
  /// they leave [value] as it is. Cut and copy apply to the value, but paste
  /// cannot: reading the system clipboard is asynchronous and a value has
  /// nowhere to land later, so it leaves [value] as it is and calls [onPaste]
  /// instead, so a caller with a real field can land the text when it
  /// arrives.
  ///
  /// [enableDoubleSpacePeriod] overrides the setting of this composer for
  /// this event. [isPrivate] and [isObscured] shape cut and copy, and
  /// [clipboardHistory] replaces this composer's own history for them.
  TextEditingValue applyToValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    bool? enableDoubleSpacePeriod,
    bool isPrivate = false,
    bool isObscured = false,
    ClipboardHistory? clipboardHistory,
    VoidCallback? onPaste,
  }) {
    if (!typesSomething(event)) return value;
    // A value this composer did not leave means the field changed elsewhere.
    if (_lastProcessed != null && value != _lastProcessed) {
      reset();
    }
    var current = value;
    for (final step in expandMacroSequence(event)) {
      final action = step.effectiveAction;
      _valueTarget.setValue(current);
      if (action is SelectAllAction) {
        // The composer resets the word and punctuation state; selecting is
        // done here, on the value.
        handle(step, _valueTarget);
        current = _valueTarget.value;
        current = current.copyWith(
          selection: TextSelection(
            baseOffset: 0,
            extentOffset: current.text.length,
          ),
        );
        continue;
      }
      if (action is CutAction || action is CopyAction) {
        // The composer settles a pending multi-tap letter first, so the
        // selection it leaves is the one cut or copied here.
        handle(step, _valueTarget);
        current = _valueTarget.value;
        final text = isObscured ? null : selectedClipboardText(current);
        if (text != null) {
          setSystemClipboardText(text);
          if (!isPrivate) {
            (clipboardHistory ?? this.clipboardHistory)?.add(text);
          }
          if (action is CutAction) {
            final selection = current.selection;
            final length = current.text.length;
            current = replaceText(
              current,
              TextRange(
                start: selection.start.clamp(0, length),
                end: selection.end.clamp(0, length),
              ),
              '',
            );
          }
        }
        continue;
      }
      if (action is PasteAction) {
        handle(step, _valueTarget);
        current = _valueTarget.value;
        // Reading the clipboard is asynchronous: the caller with a real
        // field lands the text when it arrives. A bare value has nowhere
        // for it to land, so paste leaves the value as settled.
        onPaste?.call();
        continue;
      }
      if (isCursorMovementAction(action)) {
        // `arrowRight` with a letter pending only settles it, so two letters
        // of one key can be typed without waiting. The cursor stays put.
        if (action is ArrowRightAction &&
            settleMultiTapOnArrowRight(_valueTarget)) {
          current = _valueTarget.value;
          continue;
        }
        handle(step, _valueTarget);
        current = _moveCursor(_valueTarget.value, action);
        continue;
      }
      if (isNonEditingAction(action)) {
        handle(step, _valueTarget);
        current = _valueTarget.value;
        continue;
      }
      handle(
        step,
        _valueTarget,
        enableDoubleSpacePeriod: enableDoubleSpacePeriod,
      );
      current = _valueTarget.value;
    }
    _lastProcessed = current;
    return current;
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
    if (!typesSomething(event)) return null;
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

  /// Finishes the word being composed on [target], keeping its text.
  ///
  /// A pending multi-tap letter settles, each stage does what it still has to
  /// do ([InputStage.finish]), and the composing range is cleared. The composer
  /// does this itself before a paste, a cut, a copy, a cursor movement and the
  /// field's action.
  ///
  /// Call it before you edit the target yourself while the user may be
  /// composing, as an emoji panel or a voice input does. Otherwise
  /// [TextTarget.commitText] and [TextTarget.setComposing] replace the word.
  void finish(TextTarget target) {
    if (target.isDisposed) return;
    settlePendingMultiTap(target);
    target.batch(() => _finishStages(target));
    reset();
    if (identical(_lastTarget, target)) _lastTargetProcessed = target.value;
  }

  void _finishStages(TextTarget target) {
    for (final stage in _stages) {
      stage.finish(target);
    }
    for (final stage in _languageStages) {
      stage.finish(target);
    }
    target.finishComposing();
    _resetStages();
  }

  /// Forgets the pending double-space and the current word, as when another
  /// field gets focus.
  ///
  /// A pending multi-tap letter settles without going to the typing stage: it
  /// stays in its target's text, and its timer stops.
  void reset() {
    _resetPunctuation();
    _multiTapStage.reset();
    _resetStages();
  }

  /// Hears what a letter that settled by [multiTapTimeout] changed.
  ///
  /// No key event is running then, so a caller that edits a copy of the text
  /// has nobody else to tell it that the copy changed.
  @internal
  void Function(TextEditingValue before, TextEditingValue after)?
  onMultiTapTimeoutSettled;

  /// Whether a multi-tap letter is pending in some target.
  @internal
  bool get hasPendingMultiTap => _multiTapStage.hasPending;

  /// Settles a pending letter when `arrowRight` is pressed in [target].
  ///
  /// Returns true when a letter was pending in this target and is now
  /// settled, so the caller must not move the cursor. Returns false when
  /// nothing was pending there; a letter the target no longer holds as the
  /// stage left it is forgotten instead.
  @internal
  bool settleMultiTapOnArrowRight(TextTarget target) {
    if (!_multiTapStage.hasPending) return false;
    if (!_multiTapStage.matches(target)) {
      _multiTapStage.dropPending();
      return false;
    }
    target.batch(() => _settlePendingMultiTap(target));
    return true;
  }

  /// Settles a pending letter in [target], if the stage still holds one
  /// there exactly as it left it.
  @internal
  void settlePendingMultiTap(TextTarget target) {
    if (!_multiTapStage.hasPending) return;
    if (!_multiTapStage.matches(target)) {
      _multiTapStage.dropPending();
      return;
    }
    target.batch(() => _settlePendingMultiTap(target));
  }

  void _handleStep(
    LayeredKeyboardEvent event,
    TextTarget target, {
    Object? stateKey,
    required bool allowPeriod,
  }) {
    if (_multiTapStep(
      event,
      target,
      stateKey: stateKey,
      allowPeriod: allowPeriod,
    )) {
      return;
    }
    final action = event.effectiveAction;
    if (isNonEditingAction(action)) {
      _resetPunctuation();
      // Shift, Caps Lock and layers keep a word in progress.
      if (keepsWord(action)) return;
      if (action is UndoAction || action is RedoAction) {
        // An edit now would be the one that the field undoes.
        _resetStages();
      } else {
        _finishStages(target);
      }
      return;
    }
    if (isCursorMovementAction(action) || action is SelectAllAction) {
      _resetPunctuation();
      _finishStages(target);
      return;
    }
    if (_runStagesForTarget(event, target)) {
      return;
    }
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

  // Multi-tap stage. Runs before the typing stage and before the rule that
  // skips obscured and non-prose fields, so a keypad types letters there too.

  /// Runs the multi-tap stage for [event]. True when the event is done.
  bool _multiTapStep(
    LayeredKeyboardEvent event,
    TextTarget target, {
    Object? stateKey,
    required bool allowPeriod,
  }) {
    final action = event.effectiveAction;
    final stage = _multiTapStage;
    if (action is MultiTapAction && action.characters.isNotEmpty) {
      if (stage.hasPending) {
        if (stage.isSameKey(event) && stage.matches(target)) {
          stage.cycle(
            event,
            target,
            stateKey: stateKey,
            allowPeriod: allowPeriod,
          );
          _resetPunctuation();
          return true;
        }
        _settlePendingMultiTap(target);
      }
      stage.insert(event, target, stateKey: stateKey, allowPeriod: allowPeriod);
      _resetPunctuation();
      return true;
    }
    if (!stage.hasPending) return false;
    if (action is ArrowRightAction) {
      if (stage.matches(target)) {
        _settlePendingMultiTap(target);
        return true;
      }
      stage.dropPending();
      _resetStages();
      _resetPunctuation();
      return false;
    }
    if (action is BackspaceAction) {
      if (stage.matches(target)) {
        stage.deletePending(target);
        _resetPunctuation();
        return true;
      }
      stage.dropPending();
      _resetStages();
      return false;
    }
    _settlePendingMultiTap(target);
    return false;
  }

  /// Settles the pending letter in [target] and hands it to the stages.
  ///
  /// A letter the target no longer holds as the stage left it was changed
  /// from outside, so it is forgotten without touching the text or the
  /// stages. In an obscured field the letter is already plain text and only
  /// the pending state ends.
  void _settlePendingMultiTap(TextTarget target) {
    final pending = _multiTapStage.takePending();
    if (pending == null) return;
    if (!identical(pending.target, target)) return;
    final value = target.value;
    if (value != pending.expectedValue) {
      _resetStages();
      _resetPunctuation();
      return;
    }
    if (pending.isObscured) return;
    // Take the letter back out of the composing text, keeping any word
    // before it composing, so the stages below type it once, as an ordinary
    // letter at this spot.
    final composing = value.composing;
    if (composing.isValid &&
        composing.end == pending.range.end &&
        composing.start <= pending.range.start) {
      final prefix = value.text.substring(composing.start, pending.range.start);
      target.setComposing(prefix);
    } else {
      target.replaceRange(pending.range, '');
    }
    final settled = _settledLetterEvent(pending);
    if (_runStagesForTarget(settled, target)) {
      return;
    }
    if (_punctuate(
      settled,
      target,
      stateKey: pending.stateKey,
      allowPeriod: pending.allowPeriod,
    )) {
      return;
    }
    _edit(settled, target);
  }

  LayeredKeyboardEvent _settledLetterEvent(MultiTapPending pending) {
    final KeyboardAction action;
    final String? character;
    if (pending.letter == ' ') {
      action = const KeyboardAction.space();
      character = null;
    } else {
      action = KeyboardAction.character(pending.letter);
      character = pending.letter;
    }
    return LayeredKeyboardEvent(
      type: LayeredKeyboardEventType.keyTap,
      binding: KeyBinding(action: action),
      layerName: pending.layerName,
      character: character,
      isShifted: pending.isShifted,
      isCapsLocked: pending.isCapsLocked,
    );
  }

  void _onMultiTapTimeout() {
    final pending = _multiTapStage.pending;
    if (pending == null) return;
    final target = pending.target;
    // The timer must not settle into a target that is gone, or one whose
    // text moved on: then nobody is left to take the letter, and it stays
    // as plain text where it was typed.
    if (!identical(_watchedTarget, target)) {
      _multiTapStage.dropPending();
      return;
    }
    if (target.value != pending.expectedValue) {
      _multiTapStage.dropPending();
      return;
    }
    final before = target.value;
    target.batch(() => _settlePendingMultiTap(target));
    if (identical(_lastTarget, target)) {
      _lastTargetProcessed = target.value;
    }
    onMultiTapTimeoutSettled?.call(before, target.value);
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
    final now = event.time ?? _clock();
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

  // Edit stage.

  void _edit(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    final value = target.value;
    final span = editingSpan(value);
    switch (action) {
      case CharacterAction():
        target.replaceRange(span, event.character ?? action.character);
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
        final start = span.end > span.start
            ? span.start
            : span.start - backspaceLength(value.text.substring(0, span.start));
        target.replaceRange(TextRange(start: start, end: span.end), '');
      case DeleteWordAction():
        _deleteWord(target);
      case EnterAction():
        target.replaceRange(span, '\n');
      case SpaceAction():
        target.replaceRange(span, ' ');
      case MultiTapAction():
        // The multi-tap stage types and settles these before this stage.
        break;
      case SelectAllAction():
      case UndoAction():
      case RedoAction():
      case CutAction():
      case CopyAction():
      case PasteAction():
      case DismissKeyboardAction():
      case OpenPanelAction():
      case ClosePanelAction():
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
      case OneShotModifierAction():
      case DelayAction():
      case LayerToAction():
      case LayerMomentaryAction():
      case LayerToggleAction():
      case LayerStickyAction():
      case TransparentAction():
      case HoldTapAction():
      case BehaviorAction():
      case NoopAction():
      case CustomAction():
      case DeviceKeyAction():
      case DeviceKeyChordAction():
      case MouseButtonAction():
      case GamepadButtonAction():
      case GamepadDPadAction():
      case TouchpadClickAction():
        break;
      case UnlistedKeyboardAction():
        throw StateError('Never made.');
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

  // The target whose outside changes end a word.

  void _watchTarget(TextTarget target) {
    if (identical(_watchedTarget, target)) return;
    // The old target's word and punctuation state belongs to it.
    final keepLastTarget = identical(_lastTarget, target);
    _stopWatching();
    if (keepLastTarget) _lastTarget = target;
    _watchedTarget = target;
    addTargetWriteListener(target, _followFormatter);
    _watch = target.externalChanges.listen(
      (_) {
        _resetPunctuation();
        _multiTapStage.reset();
        _resetStages();
      },
      onDone: () {
        if (!identical(_watchedTarget, target)) return;
        _resetPunctuation();
        _multiTapStage.reset();
        _resetStages();
        removeTargetWriteListener(target, _followFormatter);
        _watchedTarget = null;
        _watch = null;
      },
    );
  }

  /// Keeps the word and the pending letter in a field whose formatter changed
  /// the letters just written, such as one for capitals. It is no change from
  /// outside.
  void _followFormatter() {
    final target = _watchedTarget;
    if (target == null) return;
    if (identical(_lastTarget, target)) {
      final last = _lastTargetProcessed;
      if (last != null && MultiTapStage.isReformatted(last, target.value)) {
        _lastTargetProcessed = target.value;
      }
    }
    _multiTapStage.followFormatter(target);
  }

  /// Stops listening to the current target and forgets its pending state,
  /// keeping the stages themselves alive for the next target.
  void _stopWatching() {
    _watch?.cancel();
    _watch = null;
    if (_watchedTarget case final target?) {
      removeTargetWriteListener(target, _followFormatter);
    }
    _watchedTarget = null;
    _lastTarget = null;
    _lastProcessed = null;
    _lastTargetProcessed = null;
    _resetPunctuation();
    _multiTapStage.reset();
    _resetStages();
  }

  /// Stops listening to the current target, forgets its pending state and
  /// disposes the composer's stages.
  ///
  /// A host that owns the composer calls this when the target goes away for
  /// good; the composer is not used again afterwards.
  void dispose() {
    _stopWatching();
    for (final stage in _stages) {
      stage.dispose();
    }
    for (final stage in _languageStages) {
      stage.dispose();
    }
    _stages.clear();
    _languageStages.clear();
  }

  /// The value after a cursor movement.
  static TextEditingValue _moveCursor(
    TextEditingValue value,
    KeyboardAction action,
  ) {
    final text = value.text;
    final selection = value.selection;
    final length = text.length;
    final start = selection.isValid ? selection.start.clamp(0, length) : length;
    final end = selection.isValid ? selection.end.clamp(0, length) : length;
    final hasSelection = end > start;

    final cursor = switch (action) {
      ArrowLeftAction() when hasSelection => start,
      ArrowLeftAction() when start == 0 => 0,
      ArrowLeftAction() =>
        start - text.substring(0, start).characters.last.length,
      ArrowRightAction() when hasSelection => end,
      ArrowRightAction() when start >= length => length,
      ArrowRightAction() =>
        start + text.substring(start).characters.first.length,
      ArrowUpAction() => _moveUp(text, start),
      ArrowDownAction() => _moveDown(text, start),
      HomeAction() => _lineStart(text, start),
      EndAction() => _lineEnd(text, start),
      PageUpAction() => _pageUp(text, start),
      PageDownAction() => _pageDown(text, start),
      _ => start,
    };

    return value.copyWith(selection: TextSelection.collapsed(offset: cursor));
  }

  static int _lineStart(String text, int position) {
    final pos = position.clamp(0, text.length);
    if (pos == 0) return 0;
    final newline = text.lastIndexOf('\n', pos - 1);
    return newline < 0 ? 0 : newline + 1;
  }

  static int _lineEnd(String text, int position) {
    final pos = position.clamp(0, text.length);
    final newline = text.indexOf('\n', pos);
    if (newline < 0) return text.length;
    if (newline > 0 && text[newline - 1] == '\r') return newline - 1;
    return newline;
  }

  static int _moveUp(String text, int position) {
    final lineStart = _lineStart(text, position);
    if (lineStart == 0) return 0;
    final column = text.substring(lineStart, position).characters.length;
    final prevLineStart = _lineStart(text, lineStart - 1);
    final prevLineEnd = _lineEnd(text, lineStart - 1);
    final targetLine = text.substring(prevLineStart, prevLineEnd);
    final offset =
        targetLine.characters.take(column).toString().length + prevLineStart;
    return offset.clamp(prevLineStart, prevLineEnd);
  }

  static int _moveDown(String text, int position) {
    final lineEnd = _lineEnd(text, position);
    if (lineEnd >= text.length) return text.length;
    final lineStart = _lineStart(text, position);
    final column = text.substring(lineStart, position).characters.length;
    var nextLineStart = lineEnd + 1;
    if (lineEnd + 1 < text.length &&
        text[lineEnd] == '\r' &&
        text[lineEnd + 1] == '\n') {
      nextLineStart = lineEnd + 2;
    }
    final nextLineEnd = _lineEnd(text, nextLineStart);
    final targetLine = text.substring(nextLineStart, nextLineEnd);
    final offset =
        targetLine.characters.take(column).toString().length + nextLineStart;
    return offset.clamp(nextLineStart, nextLineEnd);
  }

  static int _pageUp(String text, int position, [int pageSize = 10]) {
    var pos = position;
    for (var i = 0; i < pageSize; i++) {
      pos = _moveUp(text, pos);
    }
    return pos;
  }

  static int _pageDown(String text, int position, [int pageSize = 10]) {
    var pos = position;
    for (var i = 0; i < pageSize; i++) {
      pos = _moveDown(text, pos);
    }
    return pos;
  }
}

/// A [TextTarget] over a value, for [InputComposer.applyToValue].
final class _ValueTextTarget with TextTarget {
  TextEditingValue _value = TextEditingValue.empty;

  /// Points the target at [value].
  void setValue(TextEditingValue value) => _value = value;

  @override
  final TextTargetHints hints = const TextTargetHints();

  @override
  bool get isDisposed => false;

  @override
  TextEditingValue readValue() => _value;

  @override
  void writeValue(TextEditingValue value) => _value = value;
}

/// The default stage: it extends the composing range while typing.
final class _ComposingStage extends InputStage {
  const _ComposingStage();

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final value = target.value;
    final composing = value.composing;
    if (!composing.isValid ||
        composing.isCollapsed ||
        composing.start > composing.end ||
        composing.end > value.text.length) {
      return false;
    }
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
          ? (event.character ?? action.character)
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
      target.setComposing(
        word.substring(0, word.length - backspaceLength(word)),
      );
      return true;
    }
    // A separator or another action ends the word, then edits as usual.
    target.finishComposing();
    return false;
  }

  @override
  void reset() {}

  @override
  void dispose() {}
}
