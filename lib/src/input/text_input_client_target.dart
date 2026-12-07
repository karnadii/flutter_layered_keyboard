import 'dart:async';

import 'package:flutter/services.dart';

import 'text_editing_delta.dart';
import 'text_target.dart';
import 'text_target_edits.dart';

/// A [TextTarget] over the [TextInputClient] of a focused field.
///
/// Edits are sent to the field as text input, so its `inputFormatters`,
/// `onChanged` and other callbacks run, and a `TextEditingController` behind
/// the field is never written directly.
///
/// `LayeredKeyboardInput` owns one for the focused field and exposes it with
/// `LayeredKeyboardInput.textTargetOf`. External changes are fed in by that
/// widget; a host using this adapter directly calls [updateExternalValue] when
/// the field changes outside the target.
class TextInputClientTarget implements TextTarget {
  /// Edits [client], whose configuration is [configuration].
  TextInputClientTarget({
    required TextInputClient client,
    required TextInputConfiguration configuration,
  }) : _client = client,
       _value = client.currentTextEditingValue ?? TextEditingValue.empty {
    _configuration = configuration;
    _changes = StreamController<TextEditingValue>.broadcast();
  }

  final TextInputClient _client;
  late TextInputConfiguration _configuration;
  late final StreamController<TextEditingValue> _changes;

  TextEditingValue _value;
  bool _disposed = false;
  int _batchDepth = 0;
  TextEditingValue? _batchValue;

  @override
  TextEditingValue get value => _batchValue ?? _value;

  @override
  TextTargetHints get hints => TextTargetHints(
    inputType: _configuration.inputType,
    isObscured: _configuration.obscureText,
    isLearningAllowed: !_configuration.obscureText,
  );

  @override
  Stream<TextEditingValue> get externalChanges => _changes.stream;

  /// Follows a new configuration, as when the field changes its input type.
  void updateConfiguration(TextInputConfiguration configuration) {
    _configuration = configuration;
  }

  /// Reports [value] as a change made outside this target.
  ///
  /// Values equal to the last one written or received are ignored, so the echo
  /// of this target's own edits is not reported. `LayeredKeyboardInput` calls
  /// this for each editing state it receives from the field.
  void updateExternalValue(TextEditingValue value) {
    if (_batchDepth > 0 || value == _value) return;
    _value = value;
    if (!_changes.isClosed) _changes.add(value);
  }

  /// Writes [value] to the field as one edit.
  ///
  /// Used by the keyboard to apply an event's result; it is not part of
  /// [TextTarget].
  void applyValue(TextEditingValue value) => _write(value);

  void _write(TextEditingValue value) {
    if (_batchDepth > 0) {
      _batchValue = value;
      return;
    }
    final before = _client.currentTextEditingValue ?? _value;
    if (value == before) {
      _value = before;
      return;
    }
    if (_configuration.enableDeltaModel && _client is DeltaTextInputClient) {
      _client.updateEditingValueWithDeltas([textEditingDelta(before, value)]);
    } else {
      _client.updateEditingValue(value);
    }
    // The field may have formatted the value, so read back what it kept.
    _value = _client.currentTextEditingValue ?? value;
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
  void performAction(TextInputAction action) => _client.performAction(action);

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
    _batchValue = _value;
    try {
      edits();
    } finally {
      final result = _batchValue!;
      _batchDepth = 0;
      _batchValue = null;
      _write(result);
    }
  }

  /// Closes [externalChanges].
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_changes.close());
  }
}
