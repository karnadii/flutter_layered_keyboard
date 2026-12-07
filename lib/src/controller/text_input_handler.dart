import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'layered_keyboard_controller.dart';

/// Where an action leaves the text and the cursor.
typedef _Edit = ({String text, int cursor});

/// Types keyboard events into a [TextEditingController] or
/// [TextEditingValue].
///
/// The keyboard only reports what was pressed; this turns the reports into
/// text, selection and cursor changes.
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

  static const int _maxMacroDepth = 16;

  DateTime? _lastSpaceTapTime;
  int? _lastSpaceCursorOffset;
  Object? _lastSpaceStateKey;
  String? _lastSpaceTextSnapshot;

  /// Forgets a pending double-space, as when another field is focused.
  @internal
  void resetDoubleSpace() => _resetSpaceState();

  void _resetSpaceState() {
    _lastSpaceTapTime = null;
    _lastSpaceCursorOffset = null;
    _lastSpaceStateKey = null;
    _lastSpaceTextSnapshot = null;
  }

  static bool _sameStateKey(Object? a, Object? b) => identical(a, b) || a == b;

  static final RegExp _wordCharRegExp = RegExp(r'[\p{L}\p{N}_]', unicode: true);
  static final RegExp _spaceOrPunctuationRegExp = RegExp(r'[\s.!?]');

  _Edit _applyAction(
    String text,
    LayeredKeyboardEvent event, {
    required int start,
    required int end,
    Object? stateKey,
    bool? enableDoubleSpacePeriod,
  }) {
    final allowPeriod = enableDoubleSpacePeriod ?? this.enableDoubleSpacePeriod;
    final action = event.effectiveAction;
    final hasSelection = end > start;

    final currentKey = stateKey ?? text;
    if (_lastSpaceStateKey != null &&
        !_sameStateKey(_lastSpaceStateKey, currentKey)) {
      _resetSpaceState();
    }

    if (action is! SpaceAction) {
      _resetSpaceState();
    }

    switch (action) {
      case CharacterAction():
        final char = event.character ?? action.value;
        final before = text.substring(0, start);
        final after = text.substring(end);
        return (text: '$before$char$after', cursor: start + char.length);
      case MacroAction():
        final val = action.value;
        final before = text.substring(0, start);
        final after = text.substring(end);
        return (text: '$before$val$after', cursor: start + val.length);
      case MacroSequenceAction():
        // Expanded into its steps before this is reached.
        return (text: text, cursor: start);
      case TabAction():
        final before = text.substring(0, start);
        final after = text.substring(end);
        if (useSpacesForTab) {
          final spaces = ' ' * tabSize;
          return (text: '$before$spaces$after', cursor: start + tabSize);
        }
        return (text: '$before\t$after', cursor: start + 1);
      case ClearAction():
        return (text: '', cursor: 0);
      case BackspaceAction():
        if (hasSelection) {
          return (
            text: '${text.substring(0, start)}${text.substring(end)}',
            cursor: start,
          );
        }
        if (start > 0) {
          final before = text.substring(0, start);
          final newBefore = before.characters.skipLast(1).toString();
          final newCursor = start - (before.length - newBefore.length);
          return (
            text: '$newBefore${text.substring(start)}',
            cursor: newCursor,
          );
        }
        return (text: text, cursor: 0);
      case DeleteWordAction():
        if (hasSelection) {
          return (
            text: '${text.substring(0, start)}${text.substring(end)}',
            cursor: start,
          );
        }
        if (start == 0) return (text: text, cursor: 0);

        final wordChar = _wordCharRegExp;
        final before = text.substring(0, start);
        final chars = before.characters.toList();

        var i = chars.length;
        while (i > 0 && chars[i - 1].trim().isEmpty) {
          i--;
        }
        if (i == 0) {
          return (text: text.substring(start), cursor: 0);
        }

        final isTargetingWordChars = wordChar.hasMatch(chars[i - 1]);

        while (i > 0) {
          final grapheme = chars[i - 1];
          if (grapheme.trim().isEmpty) break;
          if (wordChar.hasMatch(grapheme) != isTargetingWordChars) break;
          i--;
        }

        var wordStart = chars.sublist(0, i).join().length;

        if (wordStart > 0 && text[wordStart - 1] == ' ') {
          wordStart--;
        }
        return (
          text: '${text.substring(0, wordStart)}${text.substring(start)}',
          cursor: wordStart,
        );
      case EnterAction():
        final before = text.substring(0, start);
        final after = text.substring(end);
        return (text: '$before\n$after', cursor: start + 1);
      case SpaceAction():
        final now = _clock();
        final before = text.substring(0, start);
        final after = text.substring(end);
        final resultText = '$before $after';

        final canDoubleTap =
            allowPeriod && event.type == LayeredKeyboardEventType.keyTap;

        final followsPlainWord =
            before.length >= 2 &&
            before.endsWith(' ') &&
            !_spaceOrPunctuationRegExp.hasMatch(before[before.length - 2]);

        if (canDoubleTap &&
            !hasSelection &&
            _lastSpaceTapTime != null &&
            now.difference(_lastSpaceTapTime!) <
                const Duration(milliseconds: 300) &&
            start == _lastSpaceCursorOffset &&
            _lastSpaceTextSnapshot == text &&
            followsPlainWord) {
          _resetSpaceState();
          return (
            text: '${before.substring(0, before.length - 1)}. $after',
            cursor: start + 1,
          );
        }

        if (allowPeriod && event.type == LayeredKeyboardEventType.keyTap) {
          _lastSpaceTapTime = now;
          _lastSpaceCursorOffset = start + 1;
          _lastSpaceStateKey = stateKey ?? resultText;
          _lastSpaceTextSnapshot = resultText;
        } else {
          _resetSpaceState();
        }
        return (text: resultText, cursor: start + 1);
      case ArrowLeftAction():
        if (hasSelection) return (text: text, cursor: start);
        if (start == 0) return (text: text, cursor: 0);
        final step = text.substring(0, start).characters.last.length;
        return (text: text, cursor: start - step);
      case ArrowRightAction():
        if (hasSelection) return (text: text, cursor: end);
        if (start >= text.length) return (text: text, cursor: text.length);
        final step = text.substring(start).characters.first.length;
        return (text: text, cursor: start + step);
      case ArrowUpAction():
        return (text: text, cursor: _moveUp(text, start));
      case ArrowDownAction():
        return (text: text, cursor: _moveDown(text, start));
      case HomeAction():
        return (text: text, cursor: _lineStart(text, start));
      case EndAction():
        return (text: text, cursor: _lineEnd(text, start));
      case PageUpAction():
        return (text: text, cursor: _pageUp(text, start));
      case PageDownAction():
        return (text: text, cursor: _pageDown(text, start));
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
      case SelectAllAction():
      case UndoAction():
      case RedoAction():
      case DismissKeyboardAction():
        return (text: text, cursor: start);
    }
  }

  TextEditingValue _applyMacroSequence(
    TextEditingValue initial,
    MacroSequenceAction sequence,
    String layerName, {
    Object? stateKey,
    bool? enableDoubleSpacePeriod,
    required int depth,
  }) {
    if (depth >= _maxMacroDepth) return initial;
    var current = initial;
    for (final step in sequence.actions) {
      final stepEvent = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyDefinition(action: step),
        layerName: layerName,
        character: step is CharacterAction ? step.value : null,
      );
      current = _apply(
        current,
        stepEvent,
        stateKey: stateKey,
        enableDoubleSpacePeriod: enableDoubleSpacePeriod,
        depth: depth + 1,
      );
    }
    return current;
  }

  /// The result of typing [event] into [value].
  ///
  /// Only taps and repeats change anything. Undo and redo need a history, so
  /// they leave [value] as it is; see [applyEventToController].
  TextEditingValue applyEventToValue(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    bool? enableDoubleSpacePeriod,
  }) => _apply(
    value,
    event,
    enableDoubleSpacePeriod: enableDoubleSpacePeriod,
    depth: 0,
  );

  TextEditingValue _apply(
    TextEditingValue value,
    LayeredKeyboardEvent event, {
    Object? stateKey,
    bool? enableDoubleSpacePeriod,
    required int depth,
  }) {
    if (!_typesSomething(event)) return value;

    final action = event.effectiveAction;
    if (action is MacroSequenceAction) {
      return _applyMacroSequence(
        value,
        action,
        event.layerName,
        stateKey: stateKey,
        enableDoubleSpacePeriod: enableDoubleSpacePeriod,
        depth: depth,
      );
    }

    final selection = value.selection;
    final length = value.text.length;
    final start = selection.isValid ? selection.start.clamp(0, length) : length;
    final end = selection.isValid ? selection.end.clamp(0, length) : length;

    if (action is SelectAllAction) {
      return value.copyWith(
        selection: TextSelection(baseOffset: 0, extentOffset: length),
      );
    }

    if (_isNonEditingAction(action)) {
      _resetSpaceState();
      return value;
    }

    final result = _applyAction(
      value.text,
      event,
      start: start,
      end: end,
      stateKey: stateKey,
      enableDoubleSpacePeriod: enableDoubleSpacePeriod,
    );

    return TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.cursor),
      composing: result.text != value.text ? TextRange.empty : value.composing,
    );
  }

  static bool _typesSomething(LayeredKeyboardEvent event) =>
      event.type == LayeredKeyboardEventType.keyTap ||
      event.type == LayeredKeyboardEventType.keyRepeat;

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
      _resetSpaceState();
      action is UndoAction ? undoController?.undo() : undoController?.redo();
      return;
    }
    controller.value = _apply(
      controller.value,
      event,
      stateKey: controller,
      depth: 0,
    );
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
  }) {
    if (textCapitalization == TextCapitalization.none) return false;
    if (textCapitalization == TextCapitalization.characters) return true;

    final text = value.text;
    final rawOffset = value.selection.isValid
        ? value.selection.start
        : text.length;
    final cursor = rawOffset.clamp(0, text.length);

    if (cursor == 0) return true;

    if (textCapitalization == TextCapitalization.words) {
      return text[cursor - 1].trim().isEmpty;
    }

    // A sentence starts the text or a line, or follows `.`, `!` or `?` and
    // whitespace. A bare `.` keeps lowercase, as in a domain name.
    var i = cursor;
    while (i > 0 && (text[i - 1] == ' ' || text[i - 1] == '\t')) {
      i--;
    }
    final hasTrailingSpaces = i < cursor;
    if (i == 0) return true;
    final prev = text[i - 1];
    if (prev == '\n') return true;
    return hasTrailingSpaces && (prev == '.' || prev == '!' || prev == '?');
  }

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
    if (!_typesSomething(event)) return;
    final action = event.effectiveAction;
    if (action is ShiftAction ||
        action is CapsLockAction ||
        action is ModifierAction) {
      return;
    }
    if (_isCursorMovement(action)) {
      final leftCapitalPosition =
          shouldCapitalize(
            previousValue,
            textCapitalization: textCapitalization,
          ) &&
          !shouldCapitalize(
            textController.value,
            textCapitalization: textCapitalization,
          );
      if (leftCapitalPosition) keyboardController.setShift(false);
      return;
    }
    syncAutoCapitalization(
      keyboardController,
      textController.value,
      textCapitalization: textCapitalization,
    );
  }

  static bool _isCursorMovement(KeyboardAction action) =>
      action is ArrowLeftAction ||
      action is ArrowRightAction ||
      action is ArrowUpAction ||
      action is ArrowDownAction ||
      action is HomeAction ||
      action is EndAction ||
      action is PageUpAction ||
      action is PageDownAction;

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
