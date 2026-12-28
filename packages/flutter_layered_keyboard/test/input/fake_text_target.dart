import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A [TextTarget] for tests that records calls instead of editing.
///
/// A test can push an outside edit with [emitExternal], then check [calls] for
/// what the code under test asked the target to do.
final class FakeTextTarget with TextTarget {
  /// Starts with [value] and [hints].
  FakeTextTarget({
    TextEditingValue? value,
    this.hints = const TextTargetHints(),
  }) : _value = value ?? TextEditingValue.empty;

  final List<String> calls = [];
  final StreamController<TextEditingValue> _changes =
      StreamController<TextEditingValue>.broadcast();

  TextEditingValue _value;
  bool _disposed = false;

  @override
  final TextTargetHints hints;

  @override
  TextEditingValue readValue() => _value;

  @override
  void writeValue(TextEditingValue value) {
    _value = value;
    calls.add('writeValue(${value.text})');
  }

  @override
  Stream<TextEditingValue> get externalChanges => _changes.stream;

  /// How many [batch] calls are open right now.
  int batchDepth = 0;

  /// The last action passed to [performAction].
  TextInputAction? lastAction;

  /// Whether [dispose] was called.
  @override
  bool get isDisposed => _disposed;

  /// Whether something listens to [externalChanges] right now.
  bool get hasExternalListener => _changes.hasListener;

  /// Reports [value] as a change from outside the target.
  void emitExternal(TextEditingValue value) {
    _value = value;
    if (!_changes.isClosed) _changes.add(value);
  }

  @override
  void commitText(String text) => calls.add('commitText($text)');

  @override
  void setComposing(String text) => calls.add('setComposing($text)');

  @override
  void finishComposing() => calls.add('finishComposing');

  @override
  void deleteSurrounding(int before, int after) =>
      calls.add('deleteSurrounding($before, $after)');

  @override
  void replaceRange(TextRange range, String text) =>
      calls.add('replaceRange(${range.start}, ${range.end}, $text)');

  @override
  void performAction(TextInputAction action) {
    lastAction = action;
    calls.add('performAction($action)');
  }

  @override
  void batch(void Function() edits) {
    batchDepth++;
    calls.add('batch.start');
    try {
      edits();
    } finally {
      calls.add('batch.end');
      batchDepth--;
    }
  }

  /// Closes [externalChanges].
  void dispose() {
    _disposed = true;
    unawaited(_changes.close());
  }
}
