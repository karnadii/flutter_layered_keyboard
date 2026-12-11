import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Types events into plain strings, so tests need not build editing values.
extension ApplyEvent on TextInputHandler {
  /// The text and cursor after typing [event] into [text].
  ///
  /// The cursor starts at the end unless [cursorPosition] is given.
  ({String text, int cursorPosition}) applyEvent(
    String text,
    LayeredKeyboardEvent event, {
    int? cursorPosition,
    int? selectionEnd,
  }) {
    final start = (cursorPosition ?? text.length).clamp(0, text.length);
    final result = applyEventToValue(
      TextEditingValue(
        text: text,
        selection: TextSelection(
          baseOffset: start,
          extentOffset: (selectionEnd ?? start).clamp(0, text.length),
        ),
      ),
      event,
    );
    return (text: result.text, cursorPosition: result.selection.start);
  }
}
