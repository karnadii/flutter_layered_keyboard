import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;

import '../models/key_binding.dart';
import 'floating_sensor.dart';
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
  final Map<String, KeyBinding> bindings;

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
/// [KeyBinding] is one unit wide, a [RowSpan] sets its own width, a [RowSplit]
/// shares one cell between keys, a [RowSensor] becomes a key-sized
/// [SensorSlot] and a [RowGap] becomes a [Gap].
///
/// Slots are named by position, `auto:<row>:<column>`, with zero-based indexes
/// that count gaps and sensors. A transparent key without an id therefore falls through to
/// the same position of the layer below. The parts of a [RowSplit] add one
/// index of their own, `auto:<row>:<column>:<part>`, so the ids of every other
/// key stay where they were. A binding's own [KeyBinding.fallThroughId] is matched
/// separately, so shared ids still carry across layouts.
///
/// [pinnedRowCount] moves the last rows into [KeyboardLayout.pinnedRoot], where
/// they keep their natural height below the scrolling area. Their slot ids keep
/// the row numbers of the whole layer.
///
/// [floatingSensors] name the keys they sit between by those slot ids, by the
/// keys' own ids or by the characters they type.
RowsLayout buildRowsLayout(
  String id,
  List<List<RowItem>> rows, {
  int pinnedRowCount = 0,
  List<FloatingSensor> floatingSensors = const [],
}) {
  RangeError.checkValueInInterval(
    pinnedRowCount,
    0,
    rows.length,
    'pinnedRowCount',
  );
  final pinnedStart = rows.length - pinnedRowCount;
  final bindings = <String, KeyBinding>{};
  final rowNodes = <LayoutChild>[];
  final pinnedNodes = <LayoutChild>[];
  for (var row = 0; row < rows.length; row++) {
    final children = <LayoutChild>[];
    for (var column = 0; column < rows[row].length; column++) {
      final item = rows[row][column];
      switch (item) {
        case RowGap(:final flex):
          children.add(LayoutChild.flex(const Gap(), flex));
        case RowSensor(:final id, :final flex):
          children.add(
            LayoutChild.flex(SensorSlot(id, isKeySized: true), flex),
          );
        case RowSpan(:final binding, :final flex):
          final keyId = 'auto:$row:$column';
          bindings[keyId] = binding;
          children.add(LayoutChild.flex(KeySlot(keyId), flex));
        case RowSplit(:final keys, :final units, :final axis):
          if (keys.isEmpty) {
            throw ArgumentError.value(
              item,
              'rows[$row][$column]',
              'A split needs at least one key',
            );
          }
          final parts = <LayoutChild>[];
          for (var part = 0; part < keys.length; part++) {
            final keyId = 'auto:$row:$column:$part';
            bindings[keyId] = keys[part];
            parts.add(LayoutChild.flex(KeySlot(keyId), 1));
          }
          children.add(
            LayoutChild.flex(switch (axis) {
              Axis.vertical => _sharedRowHeight(ColumnNode(parts)),
              Axis.horizontal => RowNode(parts),
            }, units),
          );
        case KeyBinding():
          final keyId = 'auto:$row:$column';
          bindings[keyId] = item;
          children.add(LayoutChild.flex(KeySlot(keyId), 1));
        case UnlistedRowItem():
          throw StateError('Never made.');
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
      floatingSensors: [
        for (final sensor in floatingSensors)
          bindFloatingSensor(sensor, bindings),
      ],
    ),
    bindings: Map<String, KeyBinding>.unmodifiable(bindings),
  );
}

/// Wraps [node] so its row keeps one unit of intrinsic height.
///
/// A row is as tall as its tallest child, and a column of stacked parts is as
/// tall as all of them together. A one-cell grid reports one row while still
/// giving [node] the whole cell, so the parts share the height of the row
/// instead of making it taller.
LayoutNode _sharedRowHeight(LayoutNode node) => GridNode(
  columns: 1,
  rows: 1,
  cells: [GridCell(node: node, column: 0, row: 0)],
);

/// Builds a [KeyboardLayout] from rows of keys.
///
/// See [buildRowsLayout] for the ids it gives the slots and what
/// [pinnedRowCount] does.
KeyboardLayout layoutFromRows(
  String id,
  List<List<RowItem>> rows, {
  int pinnedRowCount = 0,
}) => buildRowsLayout(id, rows, pinnedRowCount: pinnedRowCount).layout;
