import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../clipboard/clipboard_actions.dart';
import '../clipboard/clipboard_history.dart';
import '../composer/composer_rules.dart';
import '../composer/input_composer.dart';
import '../composer/macro_expansion.dart';
import '../composer/word_composer.dart';
import '../input/text_target.dart';
import '../input/text_target_editing.dart';
import '../input/text_target_edits.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'keyboard_runtime.dart';
import 'layered_keyboard_controller.dart';

/// Types keyboard events into a [TextEditingController], a [TextEditingValue]
/// or a [TextTarget].
///
/// The keyboard only reports what was pressed; this turns the reports into
/// text, selection and cursor changes through the [InputComposer] pipeline.
///
/// ```dart
/// final textController = TextEditingController();
/// final handler = TextInputHandler(enableDoubleSpacePeriod: true);
/// late final LayeredKeyboardController keyboardController;
/// keyboardController = LayeredKeyboardController(
///   keymap: UsEnKeymap.defaultKeymap,
///   onKeyEvent: (event) => handler.applyAndCapitalize(
///     textController,
///     keyboardController,
///     event,
///     textCapitalization: TextCapitalization.sentences,
///   ),
/// );
/// ```
class TextInputHandler {
  /// Creates a handler.
  ///
  /// [tabSize] is limited to the range 1 to 8. [clock] replaces
  /// [DateTime.now] for the double-space timing, for tests. [wordComposer]
  /// replaces the default word stage, also when the handler is given to
  /// `LayeredKeyboardInput`. [multiTapTimeout] is how long a press of the
  /// same multi-tap key may follow the previous one and cycle its letter.
  /// [clipboardHistory] also keeps what the keyboard cuts or copies, unless
  /// the typing is private; without it the actions still use the system
  /// clipboard.
  TextInputHandler({
    this.useSpacesForTab = false,
    int tabSize = 4,
    this.enableDoubleSpacePeriod = false,
    this.wordComposer,
    this.multiTapTimeout = defaultMultiTapTimeout,
    this.clipboardHistory,
    KeyboardClock? clock,
  }) : tabSize = tabSize.clamp(1, 8),
       _clock = clock ?? DateTime.now;

  /// How long a letter of a multi-tap key stays open for the same key again.
  static const Duration defaultMultiTapTimeout =
      InputComposer.defaultMultiTapTimeout;

  /// How long a press of the same multi-tap key may follow the previous one
  /// and replace its letter instead of starting a new one.
  final Duration multiTapTimeout;

  /// Whether Tab inserts spaces rather than a tab character.
  final bool useSpacesForTab;

  /// How many spaces Tab inserts when [useSpacesForTab] is true.
  final int tabSize;

  /// Whether tapping space twice after a word types a period and a space.
  final bool enableDoubleSpacePeriod;

  /// The word stage of the composer, or null for the default one.
  ///
  /// It only runs for fields that allow word work, and is reset when a word
  /// ends. See [WordComposer].
  final WordComposer? wordComposer;

  /// Where texts cut or copied with the keyboard are also kept, for a
  /// clipboard panel. Null keeps them only on the system clipboard.
  final ClipboardHistory? clipboardHistory;

  final KeyboardClock _clock;

  // One target for every value-only call, so the composer keeps its pending
  // state between them.
  final _MemoryTextTarget _valueTarget = _MemoryTextTarget();

  // What the last value-only call left, to spot edits from outside between them.
  TextEditingValue? _lastProcessed;

  late final InputComposer _composer = InputComposer(
    enableDoubleSpacePeriod: enableDoubleSpacePeriod,
    useSpacesForTab: useSpacesForTab,
    tabSize: tabSize,
    wordComposer: wordComposer,
    multiTapTimeout: multiTapTimeout,
    clock: _clock,
  )..onMultiTapTimeoutSettled = _writeSettledLetter;

  /// The controller the last event typed into, for a letter that settles
  /// without an event.
  TextEditingController? _typedController;

  /// The target the last event typed into, so a paste that finishes late
  /// lands only while this is still the target it was asked for.
  TextTarget? _lastTarget;

  void _writeSettledLetter(TextEditingValue before, TextEditingValue after) {
    final controller = _typedController;
    if (controller != null && controller.value == before) {
      controller.value = after;
    }
  }

  /// The composer that turns events into target edits.
  ///
  /// `LayeredKeyboardInput` runs the focused field's events through it, so the
  /// field and a plain controller share one pipeline and one pending state.
  @internal
  InputComposer get composer => _composer;

  /// Forgets the pending double-space and the current word, as when another
  /// field is focused.
  @internal
  void resetComposer() => _composer.reset();

  /// Releases the composer's listener on the target it last edited.
  ///
  /// Call it when the handler is no longer used, before disposing the
  /// [TextEditingController] it typed into. `LayeredKeyboardInput` disposes the
  /// handler it created itself.
  void dispose() {
    _typedController = null;
    _lastTarget = null;
    _composer.dispose();
  }

  /// The result of typing [event] into [value].
  ///
  /// Only taps and repeats change anything. Undo and redo need a history, so
  /// they leave [value] as it is; see [applyEventToController]. Cut and copy
  /// apply to the value, but paste cannot: reading the system clipboard is
  /// asynchronous and a value has nowhere to land later, so it leaves
  /// [value] as it is; see [applyEventToController].
  TextEditingValue applyEventToValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    bool? enableDoubleSpacePeriod,
  }) => _processValue(
    value,
    event,
    enableDoubleSpacePeriod: enableDoubleSpacePeriod,
  );

  /// Types a clipboard action into [value] with the caller's clipboard,
  /// privacy and obscured state, for `InputClientEditor` writing to a
  /// client that has no target.
  @internal
  TextEditingValue applyClipboardToValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    ClipboardHistory? clipboardHistory,
    bool isPrivate = false,
    bool isObscured = false,
  }) => _processValue(
    value,
    event,
    isPrivate: isPrivate,
    isObscured: isObscured,
    clipboardHistory: clipboardHistory,
  );

  /// Types [event] into [controller].
  ///
  /// Undo and redo keys go to [undoController], which should be the one given
  /// to the text field. Without it they do nothing. [isPrivate] says the
  /// typing is private, so what is cut or copied is not kept in
  /// [clipboardHistory];
  /// it still goes to the system clipboard. Paste reads the system
  /// clipboard and lands in [controller] when the read finishes, unless
  /// this handler has typed into another controller or been disposed by
  /// then.
  ///
  /// [focusNode] is the field's node. A tap or repeat requests it first when
  /// it is not focused, so the user sees the cursor where the typing lands;
  /// without it the edit still applies, as it always has.
  void applyEventToController(
    TextEditingController controller,
    LayeredKeyboardEvent event, {
    UndoHistoryController? undoController,
    bool isPrivate = false,
    FocusNode? focusNode,
  }) {
    if (typesSomething(event) &&
        focusNode != null &&
        !focusNode.hasFocus &&
        focusNode.canRequestFocus) {
      focusNode.requestFocus();
    }
    final action = event.effectiveAction;
    if (typesSomething(event) &&
        (action is UndoAction || action is RedoAction)) {
      _composer.reset();
      action is UndoAction ? undoController?.undo() : undoController?.redo();
      return;
    }
    final value = _processValue(
      controller.value,
      event,
      stateKey: controller,
      isPrivate: isPrivate,
      onPaste: () => unawaited(_pasteIntoController(controller)),
    );
    if (value != controller.value) controller.value = value;
    _typedController = controller;
  }

  /// Pastes the system clipboard into [controller] once it is read, if it
  /// is still the controller this handler last typed into.
  Future<void> _pasteIntoController(TextEditingController controller) async {
    final text = await readSystemClipboardText();
    if (text == null || text.isEmpty) return;
    if (!identical(_typedController, controller)) return;
    try {
      final value = controller.value;
      final range = hasComposing(value) ? value.composing : editingSpan(value);
      controller.value = replaceText(value, range, text);
      _lastProcessed = controller.value;
    } catch (_) {
      // The controller went away while the clipboard was being read.
    }
  }

  /// Applies [event] to [target] through the composer.
  ///
  /// Returns the Shift hint, or null when Shift should be left alone.
  ///
  /// Cut, copy and paste run here against [target]: cut and copy never work
  /// in an obscured target, and what they take is kept in [clipboardHistory]
  /// unless [isPrivate] or the [clipboardHistory] given here replaces it.
  /// Paste reads the system clipboard and lands in [target] when the read
  /// finishes, unless [target] is no longer this handler's last target (or
  /// [isStillAttached] says it went away) by then.
  @internal
  bool? applyEventToTarget(
    TextTarget target,
    LayeredKeyboardEvent event, {
    TextCapitalization textCapitalization = TextCapitalization.none,
    ClipboardHistory? clipboardHistory,
    bool isPrivate = false,
    bool Function()? isStillAttached,
  }) {
    _typedController = null;
    _lastTarget = target;
    final before = target.value;
    final action = event.effectiveAction;
    if (typesSomething(event) &&
        (action is CutAction ||
            action is CopyAction ||
            action is PasteAction)) {
      // A pending multi-tap letter settles before the clipboard action, so
      // the selection it leaves is the one the action sees.
      _composer.settlePendingMultiTap(target);
      _composer.reset();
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
      return _composer.shiftFor(
        event,
        before: before,
        after: target.value,
        textCapitalization: textCapitalization,
      );
    }
    _composer.handle(event, target, stateKey: target);
    return _composer.shiftFor(
      event,
      before: before,
      after: target.value,
      textCapitalization: textCapitalization,
    );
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
    target.commitText(text);
  }

  TextEditingValue _processValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    Object? stateKey,
    bool? enableDoubleSpacePeriod,
    bool isPrivate = false,
    bool isObscured = false,
    ClipboardHistory? clipboardHistory,
    VoidCallback? onPaste,
  }) {
    _typedController = null;
    if (!typesSomething(event)) return value;
    // A value the handler did not leave means the field changed elsewhere.
    if (_lastProcessed != null && value != _lastProcessed) {
      _composer.reset();
    }
    var current = value;
    for (final step in expandMacroSequence(event)) {
      final action = step.effectiveAction;
      _valueTarget.setValue(current);
      if (action is SelectAllAction) {
        // The composer resets the word and punctuation state; selecting is
        // the caller's job.
        _composer.handle(step, _valueTarget, stateKey: stateKey);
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
        _composer.handle(step, _valueTarget, stateKey: stateKey);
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
        _composer.handle(step, _valueTarget, stateKey: stateKey);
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
            _composer.settleMultiTapOnArrowRight(_valueTarget)) {
          current = _valueTarget.value;
          continue;
        }
        _composer.handle(step, _valueTarget, stateKey: stateKey);
        current = _moveCursor(current, action);
        continue;
      }
      if (isNonEditingAction(action)) {
        _composer.handle(step, _valueTarget, stateKey: stateKey);
        continue;
      }
      _composer.handle(
        step,
        _valueTarget,
        stateKey: stateKey,
        enableDoubleSpacePeriod: enableDoubleSpacePeriod,
      );
      current = _valueTarget.value;
    }
    _lastProcessed = current;
    return current;
  }

  /// Turns [keyboardController]'s Shift on or off to suit the cursor position
  /// in [value]. Caps Lock is left alone.
  ///
  /// Call this when a field gets focus, so its first letter is capitalized.
  void syncAutoCapitalization(
    LayeredKeyboardController keyboardController,
    TextEditingValue value, {
    TextCapitalization textCapitalization = TextCapitalization.sentences,
  }) {
    if (textCapitalization == TextCapitalization.none ||
        keyboardController.isCapsLocked) {
      return;
    }
    keyboardController.setShift(
      shouldCapitalize(value, textCapitalization: textCapitalization),
      isAutomatic: true,
    );
  }

  /// Whether the next character typed into [value] should be a capital.
  static bool shouldCapitalize(
    TextEditingValue value, {
    required TextCapitalization textCapitalization,
  }) => shouldCapitalizeAt(value, textCapitalization);

  /// Types [event] into [textController], then updates Shift on
  /// [keyboardController] for [textCapitalization].
  ///
  /// When a panel has redirected the keys with
  /// `KeyboardPanelContext.redirectTextTo`, typing goes to that panel's
  /// target instead of [textController], as it does under
  /// `LayeredKeyboardInput`.
  ///
  /// Tapping Shift, Caps Lock or a modifier is never overridden. Moving the
  /// cursor never turns Shift on; it only releases Shift when the cursor leaves
  /// a position that would be capitalized.
  ///
  /// [focusNode] is the field's node, passed on to [applyEventToController]:
  /// typing requests it when the field is not focused.
  void applyAndCapitalize(
    TextEditingController textController,
    LayeredKeyboardController keyboardController,
    LayeredKeyboardEvent event, {
    TextCapitalization textCapitalization = TextCapitalization.none,
    UndoHistoryController? undoController,
    FocusNode? focusNode,
  }) {
    // A panel that redirected the keys (an emoji search box, a clipboard
    // draft) takes them instead of the field, as `LayeredKeyboardInput`
    // already does for its panels. Enter reports done to that target.
    final redirect = KeyboardRuntime.of(
      keyboardController,
    ).redirectedTextTarget;
    if (redirect != null) {
      if (typesSomething(event) && event.effectiveAction is EnterAction) {
        redirect.finishComposing();
        redirect.performAction(TextInputAction.done);
        return;
      }
      applyEventToTarget(
        redirect,
        event,
        isPrivate: keyboardController.isPrivate,
        isStillAttached: () => identical(
          KeyboardRuntime.of(keyboardController).redirectedTextTarget,
          redirect,
        ),
      );
      return;
    }
    final previousValue = textController.value;
    applyEventToController(
      textController,
      event,
      undoController: undoController,
      isPrivate: keyboardController.isPrivate,
      focusNode: focusNode,
    );
    final shift = _composer.shiftFor(
      event,
      before: previousValue,
      after: textController.value,
      textCapitalization: textCapitalization,
    );
    if (shift != null) {
      keyboardController.setShift(shift, isAutomatic: true);
    }
  }

  /// The value after a cursor movement, which keeps the composing range.
  TextEditingValue _moveCursor(TextEditingValue value, KeyboardAction action) {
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

/// A [TextTarget] over a value, for the value-only entry points.
class _MemoryTextTarget with TextTargetEditing {
  TextEditingValue _value = TextEditingValue.empty;

  /// Points the target at [value].
  void setValue(TextEditingValue value) => _value = value;

  @override
  final TextTargetHints hints = const TextTargetHints();

  // Nobody edits this target from outside, so its stream never emits or ends.
  @override
  Stream<TextEditingValue> get externalChanges =>
      Stream<TextEditingValue>.multi((_) {});

  @override
  bool get isDisposed => false;

  @override
  TextEditingValue readValue() => _value;

  @override
  void writeValue(TextEditingValue value) => _value = value;

  @override
  void performAction(TextInputAction action) {}
}
