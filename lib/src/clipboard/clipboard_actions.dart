import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/keyboard_action.dart';

/// Whether [action] is one of the clipboard actions.
@internal
bool isClipboardAction(KeyboardAction action) =>
    action is CutAction || action is CopyAction || action is PasteAction;

/// The selected text of [value], or null when nothing is selected.
///
/// Offsets are clamped to the text, like every other edit.
@internal
String? selectedClipboardText(TextEditingValue value) {
  final selection = value.selection;
  if (!selection.isValid || selection.isCollapsed) return null;
  final text = value.text;
  final start = selection.start.clamp(0, text.length);
  final end = selection.end.clamp(0, text.length);
  if (end <= start) return null;
  return text.substring(start, end);
}

/// Puts [text] on the system clipboard.
///
/// A failed platform call is swallowed: a clipboard that cannot be set
/// must not break typing.
@internal
void setSystemClipboardText(String text) {
  Clipboard.setData(ClipboardData(text: text)).catchError((Object _) {});
}

/// Reads the system clipboard's text, or null when it holds none or the
/// platform call failed.
///
/// This is the only read of the system clipboard the package makes besides
/// paste itself, and it runs only when the user asks to paste or presses
/// "Add" in the panel: iOS asks the user and Android shows a message on
/// every read, so nothing reads it on its own.
@internal
Future<String?> readSystemClipboardText() async {
  try {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  } catch (_) {
    return null;
  }
}
