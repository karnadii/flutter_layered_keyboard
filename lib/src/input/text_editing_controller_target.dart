import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'text_target.dart';
import 'text_target_editing.dart';

/// A [TextTarget] over a plain [TextEditingController].
///
/// Edits go straight to the controller, so its listeners see them. A field
/// that owns the controller runs its formatters and callbacks only when the
/// controller is attached to the field; to edit such a field through them use
/// the target of the focused field instead, see
/// `LayeredKeyboardInput.maybeOf(context)?.textTarget`.
///
/// ```dart
/// final target = TextEditingControllerTarget(controller);
/// target.commitText('hello');
/// target.dispose();
/// ```
class TextEditingControllerTarget with TextTargetEditing {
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

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<TextEditingValue> get externalChanges => _changes.stream;

  @override
  TextEditingValue readValue() => controller.value;

  @override
  void writeValue(TextEditingValue value) {
    if (_disposed || value == controller.value) return;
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
