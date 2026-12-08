import 'package:flutter/foundation.dart';

import '../models/key_binding.dart';
import '../models/key_id.dart';
import 'keyboard_layout.dart';
import 'layout_node.dart';

/// A layout built from rows, with the key of each of its slots.
@immutable
class RowsLayout {
  /// Creates a rows layout.
  const RowsLayout({required this.layout, required this.bindings});

  /// The geometry of the rows.
  final KeyboardLayout layout;

  /// The key at each slot of [layout], by slot id.
  final Map<KeyId, KeyBinding> bindings;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RowsLayout &&
          other.layout == layout &&
          mapEquals(other.bindings, bindings);

  @override
  int get hashCode =>
      Object.hash(layout, Object.hashAllUnordered(bindings.entries));

  @override
  String toString() => 'RowsLayout($layout, $bindings)';
}

/// Builds a [KeyboardLayout] from rows of keys, with its bindings.
///
/// Each row becomes a flexible [RowNode] in a [ColumnNode], so an explicit
/// height shares space between rows just as the rows renderer does. A
/// [KeyBinding] is one unit wide, a [RowSpan] sets its own width and a
/// [RowGap] becomes a [Gap].
///
/// Slots are named by position, `auto:<row>:<column>`, with zero-based indexes
/// that count gaps. A transparent key without an id therefore falls through to
/// the same position of the layer below. A binding's own [KeyBinding.id] is
/// matched separately, so shared ids still carry across layouts.
///
/// [pinnedRowCount] moves the last rows into [KeyboardLayout.pinnedRoot], where
/// they keep their natural height below the scrolling area. Their slot ids keep
/// the row numbers of the whole layer.
RowsLayout buildRowsLayout(
  String id,
  List<List<RowItem>> rows, {
  int pinnedRowCount = 0,
}) {
  RangeError.checkValueInInterval(
    pinnedRowCount,
    0,
    rows.length,
    'pinnedRowCount',
  );
  final pinnedStart = rows.length - pinnedRowCount;
  final bindings = <KeyId, KeyBinding>{};
  final rowNodes = <LayoutChild>[];
  final pinnedNodes = <LayoutChild>[];
  for (var row = 0; row < rows.length; row++) {
    final children = <LayoutChild>[];
    for (var column = 0; column < rows[row].length; column++) {
      final item = rows[row][column];
      switch (item) {
        case RowGap(:final flex):
          children.add(LayoutChild.flex(const Gap(), flex));
        case RowSpan(:final binding, :final flex):
          final keyId = KeyId('auto:$row:$column');
          bindings[keyId] = binding;
          children.add(LayoutChild.flex(KeySlot(keyId), flex));
        case KeyBinding():
          final keyId = KeyId('auto:$row:$column');
          bindings[keyId] = item;
          children.add(LayoutChild.flex(KeySlot(keyId), 1));
      }
    }
    (row < pinnedStart ? rowNodes : pinnedNodes).add(
      LayoutChild.flex(RowNode(children), 1),
    );
  }

  return RowsLayout(
    layout: KeyboardLayout.validated(
      id,
      ColumnNode(rowNodes),
      pinnedRoot: pinnedRowCount == 0 ? null : ColumnNode(pinnedNodes),
    ),
    bindings: Map<KeyId, KeyBinding>.unmodifiable(bindings),
  );
}

/// Builds a [KeyboardLayout] from rows of keys.
///
/// See [buildRowsLayout] for the ids it gives the slots and what
/// [pinnedRowCount] does.
KeyboardLayout layoutFromRows(
  String id,
  List<List<RowItem>> rows, {
  int pinnedRowCount = 0,
}) => buildRowsLayout(id, rows, pinnedRowCount: pinnedRowCount).layout;
