import 'package:flutter/services.dart';

import '../models/keyboard_action.dart';

/// Whether [action] moves the cursor without editing text.
bool isCursorMovementAction(KeyboardAction action) =>
    action is ArrowLeftAction ||
    action is ArrowRightAction ||
    action is ArrowUpAction ||
    action is ArrowDownAction ||
    action is HomeAction ||
    action is EndAction ||
    action is PageUpAction ||
    action is PageDownAction;

/// Whether the next character typed into [value] should be a capital.
bool shouldCapitalizeAt(
  TextEditingValue value,
  TextCapitalization textCapitalization,
) {
  if (textCapitalization == TextCapitalization.none) return false;
  if (textCapitalization == TextCapitalization.characters) return true;

  final text = value.text;
  final rawOffset = value.selection.isValid
      ? value.selection.start
      : text.length;
  final cursor = rawOffset.clamp(0, text.length);

  if (cursor == 0) return true;

  if (textCapitalization == TextCapitalization.words) {
    return text[cursor - 1].trim().isEmpty;
  }

  // A sentence starts the text or a line, or follows `.`, `!` or `?` and
  // whitespace. A bare `.` keeps lowercase, as in a domain name.
  var i = cursor;
  while (i > 0 && (text[i - 1] == ' ' || text[i - 1] == '\t')) {
    i--;
  }
  final hasTrailingSpaces = i < cursor;
  if (i == 0) return true;
  final prev = text[i - 1];
  if (prev == '\n') return true;
  return hasTrailingSpaces && (prev == '.' || prev == '!' || prev == '?');
}
