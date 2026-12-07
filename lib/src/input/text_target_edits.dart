import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The span an edit replaces when nothing is being composed: the selection, or
/// the end of the text when the selection is invalid.
TextRange editingSpan(TextEditingValue value) {
  final text = value.text;
  final selection = value.selection;
  if (!selection.isValid) return TextRange.collapsed(text.length);
  final start = selection.start.clamp(0, text.length);
  final end = selection.end.clamp(start, text.length);
  return TextRange(start: start, end: end);
}

/// Whether [value] has a composing range with text in it.
bool hasComposing(TextEditingValue value) =>
    value.composing.isValid && !value.composing.isCollapsed;

/// The UTF-16 offsets where grapheme clusters start and end in [text].
List<int> graphemeBoundaries(String text) {
  final boundaries = <int>[0];
  var offset = 0;
  for (final grapheme in text.characters) {
    offset += grapheme.length;
    boundaries.add(offset);
  }
  return boundaries;
}

/// The index in [boundaries] of the last boundary at or before [offset].
int boundaryIndexAtOrBefore(List<int> boundaries, int offset) {
  var result = 0;
  for (var i = 0; i < boundaries.length; i++) {
    if (boundaries[i] > offset) break;
    result = i;
  }
  return result;
}

/// The index in [boundaries] of the first boundary at or after [offset].
int boundaryIndexAtOrAfter(List<int> boundaries, int offset) {
  for (var i = 0; i < boundaries.length; i++) {
    if (boundaries[i] >= offset) return i;
  }
  return boundaries.length - 1;
}

/// The range `deleteSurrounding` deletes, in UTF-16 offsets.
///
/// [before] and [after] count grapheme clusters and are clamped to the text.
TextRange deleteSurroundingRange(
  TextEditingValue value,
  int before,
  int after,
) {
  final span = editingSpan(value);
  final boundaries = graphemeBoundaries(value.text);
  final startIndex = boundaryIndexAtOrBefore(boundaries, span.start);
  final endIndex = boundaryIndexAtOrAfter(boundaries, span.end);
  final from = boundaries[math.max(0, startIndex - math.max(0, before))];
  final to =
      boundaries[math.min(
        boundaries.length - 1,
        endIndex + math.max(0, after),
      )];
  return TextRange(start: from, end: to);
}

/// Replaces [range] in [value] with [replacement].
///
/// The cursor collapses to the end of the inserted text. The composing range is
/// shifted when it lies after the edit and cleared when it overlaps it, unless
/// [composing] overrides it.
TextEditingValue replaceText(
  TextEditingValue value,
  TextRange range,
  String replacement, {
  TextRange? composing,
}) {
  final text = value.text;
  final start = range.start.clamp(0, text.length);
  final end = range.end.clamp(start, text.length);
  return TextEditingValue(
    text: text.replaceRange(start, end, replacement),
    selection: TextSelection.collapsed(offset: start + replacement.length),
    composing:
        composing ??
        _shiftComposing(
          value.composing,
          TextRange(start: start, end: end),
          replacement.length,
        ),
  );
}

TextRange _shiftComposing(TextRange composing, TextRange edited, int inserted) {
  if (!composing.isValid) return TextRange.empty;
  if (composing.end <= edited.start) return composing;
  if (composing.start >= edited.end) {
    final delta = inserted - (edited.end - edited.start);
    return TextRange(
      start: composing.start + delta,
      end: composing.end + delta,
    );
  }
  return TextRange.empty;
}
