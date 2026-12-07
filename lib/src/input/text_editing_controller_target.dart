import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'text_target.dart';
import 'text_target_edits.dart';

/// A [TextTarget] over a plain [TextEditingController].
///
/// Edits go straight to the controller, so its listeners see them. A field
/// that owns the controller runs its formatters and callbacks only when the
/// controller is attached to the field; to edit such a field through them use
/// the target of the focused field instead, see
/// `LayeredKeyboardInput.textTargetOf`.
///
/// ```dart
/// final target = TextEditingControllerTarget(controller);
/// target.commitText('hello');
/// target.dispose();
/// ```
class TextEditingControllerTarget implements TextTarget {
  /// Listens to [controller].
  ///
  /// [hints] describe the field, since a controller has none of its own.
  /// [onAction] receives [performAction], because a controller has no action
  /// handler; without it the action does nothing.
  TextEditingControllerTarget(
    this.controller, {
    this.hints = const TextTargetHints(),
    this.onAction,
  }) {
    controller.addListener(_onControllerChanged);
    _changes = StreamController<TextEditingValue>.broadcast();
  }

  /// The controller edited by this target.
  final TextEditingController controller;

  @override
  final TextTargetHints hints;

  /// Receives [performAction].
  final ValueChanged<TextInputAction>? onAction;

  late final StreamController<TextEditingValue> _changes;

  bool _applying = false;
  bool _disposed = false;
  int _batchDepth = 0;
  TextEditingValue? _batchValue;

  @override
  TextEditingValue get value => _batchValue ?? controller.value;

  @override
  Stream<TextEditingValue> get externalChanges => _changes.stream;

  void _onControllerChanged() {
    if (_applying || _batchDepth > 0 || _changes.isClosed) return;
    _changes.add(controller.value);
  }

  void _write(TextEditingValue value) {
    if (_batchDepth > 0) {
      _batchValue = value;
      return;
    }
    if (value == controller.value) return;
    _applying = true;
    try {
      controller.value = value;
    } finally {
      _applying = false;
    }
  }

  @override
  void commitText(String text) {
    final current = value;
    final range = hasComposing(current)
        ? current.composing
        : editingSpan(current);
    _write(replaceText(current, range, text));
  }

  @override
  void setComposing(String text) {
    final current = value;
    if (text.isEmpty) {
      if (hasComposing(current)) {
        _write(replaceText(current, current.composing, ''));
      } else if (current.composing.isValid) {
        _write(current.copyWith(composing: TextRange.empty));
      }
      return;
    }
    final range = hasComposing(current)
        ? current.composing
        : editingSpan(current);
    final start = range.start.clamp(0, current.text.length);
    final result = replaceText(current, range, text);
    _write(
      result.copyWith(
        composing: TextRange(start: start, end: start + text.length),
      ),
    );
  }

  @override
  void finishComposing() {
    final current = value;
    if (!current.composing.isValid) return;
    _write(current.copyWith(composing: TextRange.empty));
  }

  @override
  void deleteSurrounding(int before, int after) {
    final current = value;
    final range = deleteSurroundingRange(current, before, after);
    if (range.isCollapsed) return;
    _write(replaceText(current, range, ''));
  }

  @override
  void replaceRange(TextRange range, String text) =>
      _write(replaceText(value, range, text));

  @override
  void performAction(TextInputAction action) => onAction?.call(action);

  @override
  void batch(void Function() edits) {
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
    _batchValue = controller.value;
    try {
      edits();
    } finally {
      final result = _batchValue!;
      _batchDepth = 0;
      _batchValue = null;
      _write(result);
    }
  }

  /// Stops listening to [controller] and closes [externalChanges].
  ///
  /// The controller itself is left alone.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    controller.removeListener(_onControllerChanged);
    unawaited(_changes.close());
  }
}
