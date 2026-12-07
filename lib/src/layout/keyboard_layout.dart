import 'package:flutter/foundation.dart';

import '../models/key_id.dart';
import 'layout_node.dart';

/// A named layout tree.
///
/// It is a plain value: [root] describes geometry only, never bindings. A layer
/// refers to it by [id]. Two layouts are equal when their ids and trees are.
///
/// ```dart
/// const KeyboardLayout(
///   'letters',
///   ColumnNode([
///     LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot(KeyId('a')), 1)]), 1),
///   ]),
/// );
/// ```
///
/// The const constructor cannot walk the tree, so it does not validate it.
/// [validate] rejects duplicate key ids and invalid grid cells; the resolver
/// calls it before it resolves anything. Use [KeyboardLayout.validated] to
/// check at construction.
@immutable
class KeyboardLayout {
  /// Creates a layout named [id] with the tree [root].
  const KeyboardLayout(this.id, this.root);

  /// Creates a layout and validates it immediately.
  ///
  /// Throws an [ArgumentError] for duplicate key ids or an invalid grid.
  factory KeyboardLayout.validated(String id, LayoutNode root) {
    final layout = KeyboardLayout(id, root);
    layout.validate();
    return layout;
  }

  /// The name layers use to refer to this layout.
  final String id;

  /// The top of the layout tree.
  final LayoutNode root;

  /// How many row units [root] needs, before a body unit count overrides it.
  double get intrinsicUnits => root.intrinsicUnits;

  /// Every key id in the tree, in tree order.
  Iterable<KeyId> get keyIds =>
      walkLayout(root).whereType<KeySlot>().map((slot) => slot.id);

  /// Checks the tree, throwing an [ArgumentError] when it is invalid.
  ///
  /// It rejects a key id that appears twice, a grid cell outside its grid, two
  /// grid cells that overlap, a negative fixed size and a non-positive flex.
  void validate() {
    final seenIds = <KeyId>{};
    for (final node in walkLayout(root)) {
      switch (node) {
        case KeySlot(:final id):
          if (!seenIds.add(id)) {
            throw ArgumentError.value(
              id.value,
              'layout "${this.id}"',
              'Duplicate key id "${id.value}"',
            );
          }
        case RowNode(:final children) || ColumnNode(:final children):
          for (final child in children) {
            final flex = child.flex;
            final units = child.units;
            if ((flex == null) == (units == null)) {
              throw ArgumentError.value(
                child,
                'layout "$id"',
                'A child needs exactly one of flex and units',
              );
            }
            if (flex != null && flex <= 0) {
              throw ArgumentError.value(
                flex,
                'layout "$id"',
                'Flex must be greater than zero',
              );
            }
            if (units != null && units < 0) {
              throw ArgumentError.value(
                units,
                'layout "$id"',
                'Fixed units must not be negative',
              );
            }
          }
        case GridNode(:final columns, :final rows, :final cells):
          if (columns <= 0 || rows <= 0) {
            throw ArgumentError.value(
              '$columns x $rows',
              'layout "$id"',
              'Grid columns and rows must be positive',
            );
          }
          final occupied = <int>{};
          for (final cell in cells) {
            final int endColumn = cell.column + cell.columnSpan;
            final int endRow = cell.row + cell.rowSpan;
            if (cell.column < 0 ||
                cell.row < 0 ||
                cell.columnSpan < 1 ||
                cell.rowSpan < 1 ||
                endColumn > columns ||
                endRow > rows) {
              throw ArgumentError.value(
                cell,
                'layout "$id"',
                'Grid cell is outside the $columns x $rows grid',
              );
            }
            for (var row = cell.row; row < endRow; row++) {
              for (var column = cell.column; column < endColumn; column++) {
                if (!occupied.add(row * columns + column)) {
                  throw ArgumentError.value(
                    cell,
                    'layout "$id"',
                    'Grid cell overlaps another cell at '
                        'column $column, row $row',
                  );
                }
              }
            }
          }
        case Gap():
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLayout && other.id == id && other.root == root;

  @override
  int get hashCode => Object.hash(id, root);

  @override
  String toString() => 'KeyboardLayout($id, $root)';
}
