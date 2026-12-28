import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'text_target.dart';

/// A [TextTarget] over a plain [TextEditingController].
///
/// Edits go straight to the controller, so its listeners see them. A field
/// that owns the controller runs its formatters and callbacks only when the
/// controller is attached to the field; to edit such a field through them use
/// the target of the focused field instead, see
/// `LayeredKeyboardInput.maybeOf(context)?.textTarget`.
///
/// ```dart
/// final target = TextEditingControllerTarget(controller, focusNode: node);
/// target.commitText('hello');
/// target.dispose();
/// ```
final class TextEditingControllerTarget with TextTarget {
  /// Listens to [controller].
  ///
  /// [hints] describe the field, since a controller has none of its own.
  /// [onAction] receives [performAction], because a controller has no action
  /// handler; without it the action does nothing. [focusNode] is the field's
  /// node: an edit or action through this target requests focus on it first
  /// when it is not focused, so the cursor shows where the edit lands.
  /// [undoController] is the history [undo] and [redo] go through; without
  /// it they do nothing, as a plain controller has no history of its own.
  TextEditingControllerTarget(
    this.controller, {
    this.hints = const TextTargetHints(),
    this.onAction,
    this.focusNode,
    this.undoController,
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

  /// The field's focus node, requested on edits while unfocused.
  ///
  /// Null never requests focus, as for a panel's own box, whose caret is
  /// drawn by the panel while the field behind it keeps focus.
  final FocusNode? focusNode;

  /// The undo history [undo] and [redo] go through, or null for none.
  ///
  /// Give it the same `UndoHistoryController` the field was given, when the
  /// field has one.
  final UndoHistoryController? undoController;

  /// Undoes the last edit through [undoController], focusing first.
  ///
  /// Without one it does nothing and returns false.
  @override
  bool undo() {
    final history = undoController;
    if (_disposed || history == null) return false;
    flushBatch();
    _requestFocus();
    history.undo();
    return true;
  }

  /// Redoes the last undone edit through [undoController], focusing first.
  ///
  /// Without one it does nothing and returns false.
  @override
  bool redo() {
    final history = undoController;
    if (_disposed || history == null) return false;
    flushBatch();
    _requestFocus();
    history.redo();
    return true;
  }

  /// Requests [focusNode] when it is neither focused nor unable to take it.
  void _requestFocus() {
    final node = focusNode;
    if (node != null && !node.hasFocus && node.canRequestFocus) {
      node.requestFocus();
    }
  }

  late final StreamController<TextEditingValue> _changes;

  bool _applying = false;
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<TextEditingValue> get externalChanges => _changes.stream;

  @override
  TextEditingValue readValue() => controller.value;

  @override
  void writeValue(TextEditingValue value) {
    if (_disposed || value == controller.value) return;
    // Focus first, so the field shows its cursor before the edit lands:
    // focusing cannot move the cursor this write carries, and a valid
    // selection survives the focus change untouched.
    _requestFocus();
    _applying = true;
    try {
      controller.value = value;
    } finally {
      _applying = false;
    }
  }

  void _onControllerChanged() {
    if (_applying || isBatching || _changes.isClosed) return;
    _changes.add(controller.value);
  }

  @override
  void performAction(TextInputAction action) {
    if (_disposed) return;
    flushBatch();
    _requestFocus();
    onAction?.call(action);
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
