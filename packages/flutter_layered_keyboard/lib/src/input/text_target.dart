import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../copy_with.dart';
import 'text_target_edits.dart';

/// A writable text field that a keyboard or an input method can edit.
///
/// A [TextTarget] is the text side of an editor: it reads the current value and
/// hints, applies edits and reports changes that came from somewhere else. The
/// keyboard never edits text directly, so a host can plug in a plain
/// `TextEditingController`, the field focused under `LayeredKeyboardInput`, or
/// an editor of its own.
///
/// ## A target of your own
///
/// Mix it in, or extend it, and supply how a value moves in and out of the
/// field ([readValue] and [writeValue]), whether the target is gone
/// ([isDisposed]) and what the field accepts ([hints]). Everything else has a
/// default built on those, and members added later come with a default too:
///
/// ```dart
/// final class MyTarget with TextTarget {
///   MyTarget(this.controller);
///   final TextEditingController controller;
///   bool _disposed = false;
///   @override
///   bool get isDisposed => _disposed;
///   @override
///   TextTargetHints get hints => const TextTargetHints();
///   @override
///   TextEditingValue readValue() => controller.value;
///   @override
///   void writeValue(TextEditingValue value) => controller.value = value;
/// }
/// ```
///
/// Override [externalChanges] when something else can change the field,
/// [performAction] when Enter should do something, and [undo], [redo] and
/// [insertContent] when the field can do them.
///
/// ## Offsets and units
///
/// Text and ranges use UTF-16 code unit offsets, like [TextEditingValue] and
/// [TextRange]. Operations that count text, [deleteSurrounding], count
/// **grapheme clusters** instead, so a combining sequence or an emoji with its
/// modifiers is never split.
///
/// ## Selections and composing
///
/// An invalid selection, with a negative offset, is treated as a collapsed
/// cursor at the end of the text. A valid selection is clamped to the text.
/// A composing range is active when it [TextRange.isValid] and is not
/// collapsed; edits that overlap it adjust or clear it as documented on each
/// method.
abstract base mixin class TextTarget {
  int _batchDepth = 0;
  TextEditingValue? _batchValue;
  final List<VoidCallback> _writeListeners = [];

  /// Whether this target has been disposed and must ignore edits.
  bool get isDisposed;

  /// Whether a [batch] is open, so outside changes should not be applied yet.
  @protected
  bool get isBatching => _batchDepth > 0;

  /// The field's value right now, read fresh from the field.
  @protected
  TextEditingValue readValue();

  /// Writes one value to the field, with no batching of its own.
  @protected
  void writeValue(TextEditingValue value);

  /// The text, selection and composing range right now.
  ///
  /// Inside a [batch] it holds the edits made so far, before the field has
  /// them.
  TextEditingValue get value => _batchValue ?? readValue();

  /// What the field accepts and whether its text may be learned from.
  TextTargetHints get hints;

  /// Values that changed outside this target, such as when the app sets the
  /// text or the user moves the cursor.
  ///
  /// Edits made through this target are not emitted. The stream is a broadcast
  /// stream and closes when the target is disposed.
  ///
  /// By default it never emits and never ends, for a field that only this
  /// target changes.
  Stream<TextEditingValue> get externalChanges =>
      Stream<TextEditingValue>.multi((_) {}, isBroadcast: true);

  /// Applies an edited value, keeping it in the open batch if there is one.
  @protected
  void applyEdit(TextEditingValue value) {
    if (_batchDepth > 0) {
      _batchValue = value;
    } else {
      _write(value);
    }
  }

  void _write(TextEditingValue value) {
    if (_writeListeners.isEmpty) {
      writeValue(value);
      return;
    }
    final before = readValue();
    writeValue(value);
    if (isDisposed || readValue() == before) return;
    for (final listener in List.of(_writeListeners)) {
      if (_writeListeners.contains(listener)) listener();
    }
  }

  /// Writes [value] whole, as one edit, keeping it in an open [batch].
  ///
  /// The keyboard uses it for cursor movement and select all, which change
  /// only the selection: no other method moves a selection without also
  /// replacing text.
  void applyValue(TextEditingValue value) {
    if (isDisposed) return;
    applyEdit(value);
  }

  /// Writes what an open [batch] has edited so far.
  ///
  /// An action must see the text typed before it, so an override of
  /// [performAction], [undo], [redo] or [insertContent] calls this first.
  @protected
  void flushBatch() {
    if (isDisposed) return;
    final pending = _batchValue;
    if (pending == null) return;
    _batchValue = null;
    _write(pending);
    // The field may have formatted the value.
    _batchValue = readValue();
  }

  /// Inserts [text] in place of the composing range, or of the selection when
  /// nothing is being composed.
  ///
  /// The composing range is cleared and the cursor moves to the end of the
  /// inserted text.
  void commitText(String text) {
    if (isDisposed) return;
    final current = value;
    final range = hasComposing(current)
        ? current.composing
        : editingSpan(current);
    applyEdit(replaceText(current, range, text));
  }

  /// Replaces the composing range, or the selection when nothing is being
  /// composed, with [text] and marks the result as composing.
  ///
  /// The cursor moves to the end of the new composing text. With an empty
  /// [text] the existing composing text is removed and composing is cleared;
  /// with no composing text nothing but the composing range changes.
  void setComposing(String text) {
    if (isDisposed) return;
    final current = value;
    if (text.isEmpty) {
      if (hasComposing(current)) {
        applyEdit(replaceText(current, current.composing, ''));
      } else if (current.composing.isValid) {
        applyEdit(current.copyWith(composing: TextRange.empty));
      }
      return;
    }
    final range = hasComposing(current)
        ? current.composing
        : editingSpan(current);
    final start = range.start.clamp(0, current.text.length);
    final result = replaceText(current, range, text);
    applyEdit(
      result.copyWith(
        composing: TextRange(start: start, end: start + text.length),
      ),
    );
  }

  /// Clears the composing range without changing the text or the selection.
  void finishComposing() {
    if (isDisposed) return;
    final current = value;
    if (!current.composing.isValid) return;
    applyEdit(current.copyWith(composing: TextRange.empty));
  }

  /// Deletes up to [before] grapheme clusters before the selection and up to
  /// [after] after it.
  ///
  /// The selection itself is deleted too, as Backspace does with selected text.
  /// The cursor collapses where the deleted range started. Counts are grapheme
  /// clusters and are clamped to the text. Composing is cleared when the
  /// deleted range overlaps it, and shifted otherwise.
  void deleteSurrounding(int before, int after) {
    if (isDisposed) return;
    final current = value;
    final range = deleteSurroundingRange(current, before, after);
    if (range.isCollapsed) return;
    applyEdit(replaceText(current, range, ''));
  }

  /// Replaces [range] with [text].
  ///
  /// The range is clamped to the text; an invalid range is treated as
  /// collapsed at its clamped start. The cursor collapses to the end of the
  /// inserted text. Composing is cleared when the range overlaps it, and
  /// shifted otherwise.
  void replaceRange(TextRange range, String text) {
    if (isDisposed) return;
    applyEdit(replaceText(value, range, text));
  }

  /// Performs the field's action, such as moving to the next field or
  /// searching.
  ///
  /// Inside a [batch], the edits made so far reach the field first. By default
  /// it does nothing.
  void performAction(TextInputAction action) {}

  /// Undoes the field's last edit, and returns whether the field has a history
  /// to undo from.
  ///
  /// The Undo key calls it. By default it returns false and does nothing.
  bool undo() => false;

  /// Redoes the last undone edit, and returns whether the field has a history
  /// to redo from.
  ///
  /// The Redo key calls it. By default it returns false and does nothing.
  bool redo() => false;

  /// Inserts [content] that is not text, such as a picture, and returns
  /// whether the field took it.
  ///
  /// By default it returns false: the field accepts text only.
  bool insertContent(KeyboardInsertedContent content) => false;

  /// Runs [edits] and tells the field once at the end.
  ///
  /// Calls nest: only the outermost [batch] updates the field or notifies its
  /// listeners. If [edits] throws, the edits made before the throw are kept and
  /// the error is rethrown.
  void batch(void Function() edits) {
    if (isDisposed) return;
    if (_batchDepth > 0) {
      _batchDepth++;
      try {
        edits();
      } finally {
        _batchDepth--;
      }
      return;
    }
    _batchDepth = 1;
    _batchValue = readValue();
    try {
      edits();
    } finally {
      final result = _batchValue!;
      _batchDepth = 0;
      _batchValue = null;
      if (!isDisposed) _write(result);
    }
  }
}

/// Calls [listener] each time [target] has written a changed value to its
/// field, which [TextTarget.externalChanges] says nothing about.
///
/// Automatic Shift and the composer follow a paste, a picked suggestion and a
/// field that formats what it gets this way. Only the package uses it.
void addTargetWriteListener(TextTarget target, VoidCallback listener) =>
    target._writeListeners.add(listener);

/// Stops calling [listener] for the writes of [target].
void removeTargetWriteListener(TextTarget target, VoidCallback listener) =>
    target._writeListeners.remove(listener);

/// What a [TextTarget] accepts, for choosing a layout, suggestions or
/// corrections.
@immutable
final class TextTargetHints {
  /// Creates hints for a field.
  ///
  /// Without [isSuggestionEnabled], a field that forbids learning gets no
  /// suggestions either.
  const TextTargetHints({
    this.inputType = TextInputType.text,
    this.isObscured = false,
    this.isLearningAllowed = true,
    this.isAutocorrectEnabled = true,
    bool? isSuggestionEnabled,
  }) : isSuggestionEnabled = isSuggestionEnabled ?? isLearningAllowed;

  /// The kind of content the field expects, such as a number or a password.
  final TextInputType inputType;

  /// Whether the field hides its text.
  final bool isObscured;

  /// Whether suggestions may learn from what is typed, and whether it may be
  /// kept.
  ///
  /// False for obscured fields and while typing is private. A host should also
  /// set it to false for other sensitive content.
  final bool isLearningAllowed;

  /// Whether the field wants its words corrected.
  ///
  /// False turns off the double-space period in the input composer, as do
  /// [isObscured] and a non-prose [inputType].
  final bool isAutocorrectEnabled;

  /// Whether the field wants suggestions, as `TextField.enableSuggestions`
  /// says. Turn it off for user names, codes and licence keys.
  ///
  /// True together with [isLearningAllowed] false shows suggestions and teaches
  /// them nothing, as in private mode.
  final bool isSuggestionEnabled;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  TextTargetHints Function({
    TextInputType inputType,
    bool isObscured,
    bool isLearningAllowed,
    bool isAutocorrectEnabled,
    bool isSuggestionEnabled,
  })
  get copyWith => _copyWith;

  TextTargetHints _copyWith({
    Object? inputType = unset,
    Object? isObscured = unset,
    Object? isLearningAllowed = unset,
    Object? isAutocorrectEnabled = unset,
    Object? isSuggestionEnabled = unset,
  }) => TextTargetHints(
    inputType: given(inputType, this.inputType),
    isObscured: given(isObscured, this.isObscured),
    isLearningAllowed: given(isLearningAllowed, this.isLearningAllowed),
    isAutocorrectEnabled: given(
      isAutocorrectEnabled,
      this.isAutocorrectEnabled,
    ),
    isSuggestionEnabled: given(isSuggestionEnabled, this.isSuggestionEnabled),
  );

  @override
  bool operator ==(Object other) =>
      other is TextTargetHints &&
      other.inputType == inputType &&
      other.isObscured == isObscured &&
      other.isLearningAllowed == isLearningAllowed &&
      other.isAutocorrectEnabled == isAutocorrectEnabled &&
      other.isSuggestionEnabled == isSuggestionEnabled;

  @override
  int get hashCode => Object.hash(
    inputType,
    isObscured,
    isLearningAllowed,
    isAutocorrectEnabled,
    isSuggestionEnabled,
  );

  @override
  String toString() =>
      'TextTargetHints(inputType: $inputType, '
      'isObscured: $isObscured, isLearningAllowed: $isLearningAllowed, '
      'isAutocorrectEnabled: $isAutocorrectEnabled, '
      'isSuggestionEnabled: $isSuggestionEnabled)';
}
