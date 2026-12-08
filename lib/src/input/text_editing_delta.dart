import 'dart:math' as math;

import 'package:flutter/services.dart';

/// The smallest delta that turns [before] into [after].
TextEditingDelta textEditingDelta(
  TextEditingValue before,
  TextEditingValue after,
) {
  final old = before.text;
  final text = after.text;
  if (old == text) {
    return TextEditingDeltaNonTextUpdate(
      oldText: old,
      selection: after.selection,
      composing: after.composing,
    );
  }
  final shortest = math.min(old.length, text.length);
  var prefix = 0;
  while (prefix < shortest &&
      old.codeUnitAt(prefix) == text.codeUnitAt(prefix)) {
    prefix++;
  }
  // Neither end of the change may split a surrogate pair.
  if (prefix > 0 && _isHighSurrogate(old.codeUnitAt(prefix - 1))) prefix--;
  var suffix = 0;
  while (suffix < shortest - prefix &&
      old.codeUnitAt(old.length - 1 - suffix) ==
          text.codeUnitAt(text.length - 1 - suffix)) {
    suffix++;
  }
  if (suffix > 0 && _isLowSurrogate(old.codeUnitAt(old.length - suffix))) {
    suffix--;
  }
  final removed = TextRange(start: prefix, end: old.length - suffix);
  final inserted = text.substring(prefix, text.length - suffix);
  if (removed.isCollapsed) {
    return TextEditingDeltaInsertion(
      oldText: old,
      textInserted: inserted,
      insertionOffset: prefix,
      selection: after.selection,
      composing: after.composing,
    );
  }
  if (inserted.isEmpty) {
    return TextEditingDeltaDeletion(
      oldText: old,
      deletedRange: removed,
      selection: after.selection,
      composing: after.composing,
    );
  }
  return TextEditingDeltaReplacement(
    oldText: old,
    replacementText: inserted,
    replacedRange: removed,
    selection: after.selection,
    composing: after.composing,
  );
}

bool _isHighSurrogate(int unit) => unit & 0xFC00 == 0xD800;

bool _isLowSurrogate(int unit) => unit & 0xFC00 == 0xDC00;
