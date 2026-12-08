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
/// The first key with a [KeyDefinition.id] keeps it. Rows may repeat an id,
/// such as a Shift on each side, so later ones get `<id>#<n>`. Keys without an
/// id get `auto:<row>:<column>` with zero-based positions, suffixed the same
/// way when taken. Synthesised ids never equal a user id in the same layout.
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
      final explicit = key.id;
      final keyId = explicit != null && usedIds.add(explicit)
          ? explicit
          : _synthesiseId(
              explicit?.value ?? 'auto:$row:$column',
              explicitIds,
              usedIds,
            );
      children.add(LayoutChild.flex(KeySlot(keyId), key.flex));
    }
    rowNodes.add(LayoutChild.flex(RowNode(children), 1));
  }

  return KeyboardLayout.validated(id, ColumnNode(rowNodes));
}

KeyId _synthesiseId(String base, Set<KeyId> explicitIds, Set<KeyId> usedIds) {
  var candidate = KeyId(base);
  var suffix = 1;
  while (explicitIds.contains(candidate) || usedIds.contains(candidate)) {
    candidate = KeyId('$base#${suffix++}');
  }
  usedIds.add(candidate);
  return candidate;
}
