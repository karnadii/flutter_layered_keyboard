import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'text_target.dart';
import 'text_target_edits.dart';

/// The editing rules shared by [TextTarget] adapters.
///
/// A custom target mixes this in and supplies only how values move in and
/// out of its field: [readValue], [writeValue] and [isDisposed] (the
/// `@protected` members below), plus the [TextTarget] members this mixin
/// does not implement — [TextTarget.hints], [TextTarget.externalChanges]
/// and [TextTarget.performAction]. In return it gets the whole editing
/// surface of [TextTarget]: [TextTarget.value], selections, composing
/// ranges, grapheme-aware deletion and batching, with the batch rules of
/// [TextTarget.batch]. That is what cursor movement and select-all need
/// too: the composer writes a whole new value through [applyValue] on
/// targets that use this mixin, and a target that does not use it cannot
/// be given a new selection that way.
///
/// ```dart
/// class MyTarget with TextTargetEditing {
///   MyTarget(this.controller);
///   final TextEditingController controller;
///   bool _disposed = false;
///   @override bool get isDisposed => _disposed;
///   @override TextEditingValue readValue() => controller.value;
///   @override void writeValue(TextEditingValue value) =>
///       controller.value = value;
///   // hints, externalChanges and performAction as TextTarget requires.
/// }
/// ```
mixin TextTargetEditing implements TextTarget {
  int _batchDepth = 0;
  TextEditingValue? _batchValue;

  /// Whether this target has been disposed and must ignore edits.
  @protected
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

  @override
  TextEditingValue get value => _batchValue ?? readValue();

  /// Applies an edited value, keeping it in the open batch if there is one.
  @protected
  void applyEdit(TextEditingValue value) {
    if (_batchDepth > 0) {
      _batchValue = value;
    } else {
      writeValue(value);
    }
  }

  /// Writes [value] whole, as one edit, keeping it in an open batch.
  ///
  /// The composer uses it for cursor movement and select all, which change
  /// only the selection: no [TextTarget] method moves a selection without
  /// also replacing text. It is not part of [TextTarget], so a target that
  /// does not use this mixin cannot be given a new selection.
  void applyValue(TextEditingValue value) {
    if (isDisposed) return;
    applyEdit(value);
  }

  /// Writes what an open [batch] has edited so far.
  ///
  /// An action must see the text typed before it, so adapters call this first.
  @protected
  void flushBatch() {
    if (isDisposed) return;
    final pending = _batchValue;
    if (pending == null) return;
    writeValue(pending);
    // The field may have formatted the value.
    _batchValue = readValue();
  }

  @override
  void commitText(String text) {
    if (isDisposed) return;
    final current = value;
    final range = hasComposing(current)
        ? current.composing
        : editingSpan(current);
    applyEdit(replaceText(current, range, text));
  }

  @override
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

  @override
  void finishComposing() {
    if (isDisposed) return;
    final current = value;
    if (!current.composing.isValid) return;
    applyEdit(current.copyWith(composing: TextRange.empty));
  }

  @override
  void deleteSurrounding(int before, int after) {
    if (isDisposed) return;
    final current = value;
    final range = deleteSurroundingRange(current, before, after);
    if (range.isCollapsed) return;
    applyEdit(replaceText(current, range, ''));
  }

  @override
  void replaceRange(TextRange range, String text) {
    if (isDisposed) return;
    applyEdit(replaceText(value, range, text));
  }

  @override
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
      if (!isDisposed) writeValue(result);
    }
  }
}
