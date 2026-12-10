import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'text_editing_delta.dart';
import 'text_target.dart';
import 'text_target_editing.dart';

/// A [TextTarget] over the [TextInputClient] of a focused field.
///
/// Edits are sent to the field as text input, so its `inputFormatters`,
/// `onChanged` and other callbacks run, and a `TextEditingController` behind
/// the field is never written directly.
///
/// `LayeredKeyboardInput` owns one for the focused field and exposes it with
/// `LayeredKeyboardInput.maybeOf(context)?.textTarget`, and feeds it the
/// changes made to the field outside the target.
class TextInputClientTarget with TextTargetEditing {
  /// Edits [client], whose configuration is [configuration].
  ///
  /// Only `LayeredKeyboardInput` may construct this: its writes go through
  /// [TextInput.updateEditingValue] to the current connection, so it is safe
  /// only while that widget owns the field. A host gets the target from the
  /// input's handle.
  @internal
  TextInputClientTarget({
    required TextInputClient client,
    required TextInputConfiguration configuration,
  }) : _client = client,
       _lastSeen = client.currentTextEditingValue ?? TextEditingValue.empty {
    _configuration = configuration;
    _changes = StreamController<TextEditingValue>.broadcast();
  }

  final TextInputClient _client;
  late TextInputConfiguration _configuration;
  late final StreamController<TextEditingValue> _changes;

  /// Whether [configuration] allows personalized learning from its text.
  ///
  /// A configuration that hides its text never allows it.
  /// `LayeredKeyboardInput` uses the same rule to tell whether a field
  /// forbids learning and is therefore private.
  @internal
  static bool isLearningAllowed(TextInputConfiguration configuration) =>
      !configuration.obscureText && configuration.enableIMEPersonalizedLearning;

  // The last value written or reported, to tell echoes and duplicates apart.
  TextEditingValue _lastSeen;
  bool _writing = false;
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  TextTargetHints get hints => TextTargetHints(
    inputType: _configuration.inputType,
    isObscured: _configuration.obscureText,
    isLearningAllowed: TextInputClientTarget.isLearningAllowed(_configuration),
    isAutocorrectEnabled: _configuration.autocorrect,
  );

  @override
  Stream<TextEditingValue> get externalChanges => _changes.stream;

  @override
  TextEditingValue readValue() => _client.currentTextEditingValue ?? _lastSeen;

  @override
  void writeValue(TextEditingValue value) {
    if (_disposed) return;
    final before = _client.currentTextEditingValue ?? _lastSeen;
    if (value == before) {
      _lastSeen = before;
      return;
    }
    _writing = true;
    try {
      if (_configuration.enableDeltaModel && _client is DeltaTextInputClient) {
        _client.updateEditingValueWithDeltas([textEditingDelta(before, value)]);
      } else {
        // Not the client directly: this also tells the platform input control
        // about the new editing state, as a device keyboard would.
        TextInput.updateEditingValue(value);
      }
    } finally {
      _writing = false;
    }
    // The field may have formatted the value, so read back what it kept.
    _lastSeen = _client.currentTextEditingValue ?? value;
  }

  /// Follows a new configuration, as when the field changes its input type.
  @internal
  void updateConfiguration(TextInputConfiguration configuration) {
    if (_disposed) return;
    _configuration = configuration;
  }

  /// Reports [value] as a change made outside this target.
  ///
  /// Values equal to the last one written or received are ignored, and so are
  /// echoes of this target's own writes, formatted or not. `LayeredKeyboardInput`
  /// calls this for each editing state it receives from the field.
  void updateExternalValue(TextEditingValue value) {
    if (_disposed || isBatching || _writing) return;
    if (value == _lastSeen) return;
    _lastSeen = value;
    if (!_changes.isClosed) _changes.add(value);
  }

  /// Writes [value] to the field as one edit.
  ///
  /// Used by the keyboard to apply an event's result; it is not part of
  /// [TextTarget].
  @internal
  void applyValue(TextEditingValue value) {
    if (_disposed) return;
    applyEdit(value);
  }

  @override
  void performAction(TextInputAction action) {
    if (_disposed) return;
    flushBatch();
    _client.performAction(action);
  }

  /// Closes [externalChanges].
  ///
  /// Every edit or action after this is ignored, so a host may keep the
  /// reference after focus moved.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_changes.close());
  }
}
