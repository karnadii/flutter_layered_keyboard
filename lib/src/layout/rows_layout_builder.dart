import '../models/key_definition.dart';
import '../models/key_id.dart';
import '../models/keyboard_action.dart';
import 'keyboard_layout.dart';
import 'layout_node.dart';

/// Builds a [KeyboardLayout] from today's rows of keys.
///
/// Each row becomes a flexible [RowNode] in a [ColumnNode], so an explicit
/// height shares space between rows just as the rows renderer does. A key's
/// [KeyDefinition.flex] becomes its flex weight and a spacer becomes a [Gap]
/// with the same weight.
///
/// A key keeps its [KeyDefinition.id] when it has one. Keys without one get a
/// deterministic id, `auto:<row>:<column>` with zero-based positions, and
/// `auto:<row>:<column>#<n>` when that is already taken. Synthesised ids never
/// equal a user id in the same layout.
///
/// Throws an [ArgumentError] when two keys of [rows] have the same explicit id.
KeyboardLayout layoutFromRows(String id, List<List<KeyDefinition>> rows) {
  final explicitIds = <KeyId>{};
  for (final row in rows) {
    for (final key in row) {
      final keyId = key.id;
      if (keyId != null) explicitIds.add(keyId);
    }
  }

  final usedIds = <KeyId>{};
  final rowNodes = <LayoutChild>[];
  for (var row = 0; row < rows.length; row++) {
    final children = <LayoutChild>[];
    for (var column = 0; column < rows[row].length; column++) {
      final key = rows[row][column];
      if (key.action is SpacerAction) {
        children.add(LayoutChild.flex(const Gap(), key.flex));
        continue;
      }
      final keyId = key.id ?? _synthesiseId(row, column, explicitIds, usedIds);
      if (!usedIds.add(keyId)) {
        throw ArgumentError.value(
          keyId.value,
          'rows[$row][$column]',
          'Duplicate key id "${keyId.value}" in layout "$id"',
        );
      }
      children.add(LayoutChild.flex(KeySlot(keyId), key.flex));
    }
    rowNodes.add(LayoutChild.flex(RowNode(children), 1));
  }

  return KeyboardLayout.validated(id, ColumnNode(rowNodes));
}

KeyId _synthesiseId(
  int row,
  int column,
  Set<KeyId> explicitIds,
  Set<KeyId> usedIds,
) {
  final base = 'auto:$row:$column';
  var candidate = KeyId(base);
  var suffix = 1;
  while (explicitIds.contains(candidate) || usedIds.contains(candidate)) {
    candidate = KeyId('$base#${suffix++}');
  }
  return candidate;
}
