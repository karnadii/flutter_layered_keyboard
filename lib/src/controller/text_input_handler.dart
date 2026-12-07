import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../composer/composer_rules.dart';
import '../composer/input_composer.dart';
import '../composer/macro_expansion.dart';
import '../input/text_target.dart';
import '../input/text_target_editing.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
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
  /// [DateTime.now] for the double-space timing, for tests.
  TextInputHandler({
    this.useSpacesForTab = false,
    int tabSize = 4,
    this.enableDoubleSpacePeriod = false,
    DateTime Function()? clock,
  }) : tabSize = tabSize.clamp(1, 8),
       _clock = clock ?? DateTime.now;

  /// Whether Tab inserts spaces rather than a tab character.
  final bool useSpacesForTab;

  /// How many spaces Tab inserts when [useSpacesForTab] is true.
  final int tabSize;

  /// Whether tapping space twice after a word types a period and a space.
  final bool enableDoubleSpacePeriod;

  final DateTime Function() _clock;

  // One target for every value-only call, so the composer keeps its pending
  // state between them.
  final _MemoryTextTarget _valueTarget = _MemoryTextTarget();

  late final InputComposer _composer = InputComposer(
    enableDoubleSpacePeriod: enableDoubleSpacePeriod,
    useSpacesForTab: useSpacesForTab,
    tabSize: tabSize,
    clock: _clock,
  );

  /// The composer that turns events into target edits.
  ///
  /// `LayeredKeyboardInput` runs the focused field's events through it, so the
  /// field and a plain controller share one pipeline and one pending state.
  @internal
  InputComposer get composer => _composer;

  /// Forgets a pending double-space, as when another field is focused.
  @internal
  void resetDoubleSpace() => _composer.reset();

  /// The result of typing [event] into [value].
  ///
  /// Only taps and repeats change anything. Undo and redo need a history, so
  /// they leave [value] as it is; see [applyEventToController].
  TextEditingValue applyEventToValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    bool? enableDoubleSpacePeriod,
  }) => _processValue(
    value,
    event,
    enableDoubleSpacePeriod: enableDoubleSpacePeriod,
  );

  /// Types [event] into [controller].
  ///
  /// Undo and redo keys go to [undoController], which should be the one given
  /// to the text field. Without it they do nothing.
  void applyEventToController(
    TextEditingController controller,
    LayeredKeyboardEvent event, {
    UndoHistoryController? undoController,
  }) {
    final action = event.effectiveAction;
    if (_typesSomething(event) &&
        (action is UndoAction || action is RedoAction)) {
      _composer.reset();
      action is UndoAction ? undoController?.undo() : undoController?.redo();
      return;
    }
    final value = _processValue(controller.value, event, stateKey: controller);
    if (value != controller.value) controller.value = value;
  }

  /// Applies [event] to [target] through the composer.
  ///
  /// Returns the Shift hint, or null when Shift should be left alone.
  @internal
  bool? applyEventToTarget(
    TextTarget target,
    LayeredKeyboardEvent event, {
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    final before = target.value;
    _composer.handle(event, target, stateKey: target);
    return _composer.shiftFor(
      event,
      before: before,
      after: target.value,
      textCapitalization: textCapitalization,
    );
  }

  TextEditingValue _processValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    Object? stateKey,
    bool? enableDoubleSpacePeriod,
  }) {
    if (!_typesSomething(event)) return value;
    var current = value;
    for (final step in expandMacroSequence(event)) {
      final action = step.effectiveAction;
      if (action is SelectAllAction) {
        current = current.copyWith(
          selection: TextSelection(
            baseOffset: 0,
            extentOffset: current.text.length,
          ),
        );
        _composer.reset();
        continue;
      }
      if (isCursorMovementAction(action)) {
        current = _moveCursor(current, action);
        _composer.reset();
        continue;
      }
      if (_isNonEditingAction(action)) {
        _composer.reset();
        continue;
      }
      _valueTarget.setValue(current);
      _composer.handle(
        step,
        _valueTarget,
        stateKey: stateKey,
        enableDoubleSpacePeriod: enableDoubleSpacePeriod,
      );
      current = _valueTarget.value;
    }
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
  /// Tapping Shift, Caps Lock or a modifier is never overridden. Moving the
  /// cursor never turns Shift on; it only releases Shift when the cursor leaves
  /// a position that would be capitalized.
  void applyAndCapitalize(
    TextEditingController textController,
    LayeredKeyboardController keyboardController,
    LayeredKeyboardEvent event, {
    TextCapitalization textCapitalization = TextCapitalization.none,
    UndoHistoryController? undoController,
  }) {
    final previousValue = textController.value;
    applyEventToController(
      textController,
      event,
      undoController: undoController,
    );
    final shift = _composer.shiftFor(
      event,
      before: previousValue,
      after: textController.value,
      textCapitalization: textCapitalization,
    );
    if (shift != null) keyboardController.setShift(shift);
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
