import 'package:flutter/foundation.dart';

import '../models/key_id.dart';
import 'floating_region.dart';
import 'layout_node.dart';

/// How far a placed child may pass its canvas edge, in units.
///
/// Fractional positions such as `0.1 + 0.2` round past the edge in floating
/// point, so an exact comparison would reject a child that fits.
const double _canvasTolerance = 1e-9;

/// A named layout tree.
///
/// It is a plain value: [root] describes geometry only, never bindings. A layer
/// refers to it by [id]. Two layouts are equal when their ids and trees are.
///
/// A layout may pin part of itself below the scrolling key area: [pinnedRoot]
/// holds that subtree. The pinned part keeps its natural height while [root]
/// scrolls when the available height is smaller than it.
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
  ///
  /// [pinnedRoot] is the part kept fixed below the scrolling area, or null.
  /// Its key ids must be new ones, not ids of [root].
  ///
  /// [floatingRegions] sit between keys and cut the keycaps around them.
  const KeyboardLayout(
    this.id,
    this.root, {
    this.pinnedRoot,
    this.floatingRegions = const [],
  });

  /// Creates a layout and validates it immediately.
  ///
  /// Throws an [ArgumentError] for duplicate key ids or an invalid grid.
  factory KeyboardLayout.validated(
    String id,
    LayoutNode root, {
    LayoutNode? pinnedRoot,
    List<FloatingRegion> floatingRegions = const [],
  }) {
    final layout = KeyboardLayout(
      id,
      root,
      pinnedRoot: pinnedRoot,
      floatingRegions: floatingRegions,
    );
    layout.validate();
    return layout;
  }

  /// The name layers use to refer to this layout.
  final String id;

  /// The top of the layout tree, the part that scrolls when space is short.
  final LayoutNode root;

  /// The subtree pinned below the scrolling part, or null.
  ///
  /// It is laid out at its natural height, so its rows stay visible while
  /// [root] scrolls. Its key ids share the layer's bindings with [root].
  final LayoutNode? pinnedRoot;

  /// The regions between keys, from back to front.
  final List<FloatingRegion> floatingRegions;

  /// How many row units [root] needs, before a body unit count overrides it.
  double get intrinsicUnits => root.intrinsicUnits;

  /// How many row units [pinnedRoot] needs, or zero without one.
  double get pinnedUnits => pinnedRoot?.intrinsicUnits ?? 0;

  /// Every key id in [root] and [pinnedRoot], in tree order.
  Iterable<KeyId> get keyIds sync* {
    yield* walkLayout(root).whereType<KeySlot>().map((slot) => slot.id);
    final pinned = pinnedRoot;
    if (pinned != null) {
      yield* walkLayout(pinned).whereType<KeySlot>().map((slot) => slot.id);
    }
  }

  /// Every region id in [root], [pinnedRoot] and [floatingRegions], in order.
  Iterable<String> get regionIds sync* {
    yield* walkLayout(root).whereType<RegionSlot>().map((slot) => slot.id);
    final pinned = pinnedRoot;
    if (pinned != null) {
      yield* walkLayout(pinned).whereType<RegionSlot>().map((slot) => slot.id);
    }
    yield* floatingRegions.map((region) => region.id);
  }

  /// Checks the trees, throwing an [ArgumentError] when one is invalid.
  ///
  /// It rejects a key id that appears twice, in one tree or across both, a
  /// region id that appears twice or that equals a key id, a region inside a
  /// scroll strip, a scroll strip id that appears twice, a grid cell outside
  /// its grid, two grid cells that overlap, a scroll strip without a positive
  /// visible extent, a canvas without a positive size, a placed child outside
  /// its canvas or with a non-positive size, a negative or non-finite fixed
  /// size, a non-positive or non-finite flex, and a floating region that names
  /// no keys, or keys that are not together outside the scroll strips.
  void validate() {
    final seenIds = <KeyId>{};
    final seenRegions = <String>{};
    final seenStrips = <String>{};
    _validateTree(root, seenIds, seenRegions, seenStrips);
    final pinned = pinnedRoot;
    if (pinned != null) {
      _validateTree(pinned, seenIds, seenRegions, seenStrips);
    }
    for (final region in floatingRegions) {
      _validateFloating(region, seenIds, seenRegions);
    }
  }

  void _validateFloating(
    FloatingRegion region,
    Set<KeyId> keyIds,
    Set<String> seenRegions,
  ) {
    ArgumentError invalid(String message) =>
        ArgumentError.value(region, 'layout "$id"', message);

    if (keyIds.contains(KeyId(region.id))) {
      throw invalid('Region id "${region.id}" is also a key id');
    }
    if (!seenRegions.add(region.id)) {
      throw invalid('Duplicate region id "${region.id}"');
    }
    if (!region.size.isFinite || region.size <= 0) {
      throw invalid('Floating region size must be finite and positive');
    }
    if (region.between.isEmpty) {
      throw invalid('A floating region needs at least one key');
    }
    final pinned = pinnedRoot;
    if (!_hasFixedKeys(root, region.between) &&
        (pinned == null || !_hasFixedKeys(pinned, region.between))) {
      throw invalid(
        'The keys of a floating region must be in one part of the layout, '
        'outside its scroll strips',
      );
    }
  }

  /// Whether [tree] has every one of [keys] outside its scroll strips.
  static bool _hasFixedKeys(LayoutNode tree, List<KeyId> keys) =>
      fixedKeyIds(tree).toSet().containsAll(keys);

  void _validateTree(
    LayoutNode tree,
    Set<KeyId> seenIds,
    Set<String> seenRegions,
    Set<String> seenStrips,
  ) {
    for (final node in walkLayout(tree)) {
      switch (node) {
        case KeySlot(:final id):
          if (seenRegions.contains(id.value)) {
            throw ArgumentError.value(
              id.value,
              'layout "${this.id}"',
              'Key id "${id.value}" is also a region id',
            );
          }
          if (!seenIds.add(id)) {
            throw ArgumentError.value(
              id.value,
              'layout "${this.id}"',
              'Duplicate key id "${id.value}"',
            );
          }
        case RegionSlot(:final id):
          if (seenIds.contains(KeyId(id))) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Region id "$id" is also a key id',
            );
          }
          if (!seenRegions.add(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Duplicate region id "$id"',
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
            if (flex != null && (!flex.isFinite || flex <= 0)) {
              throw ArgumentError.value(
                flex,
                'layout "$id"',
                'Flex must be finite and greater than zero',
              );
            }
            if (units != null && (!units.isFinite || units < 0)) {
              throw ArgumentError.value(
                units,
                'layout "$id"',
                'Fixed units must be finite and not negative',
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
        case ScrollNode(:final id, :final visibleUnits, :final children):
          if (!seenStrips.add(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Duplicate scroll strip id "$id"',
            );
          }
          if (!visibleUnits.isFinite || visibleUnits <= 0) {
            throw ArgumentError.value(
              visibleUnits,
              'layout "${this.id}"',
              'Scroll strip "$id" visible units must be finite and positive',
            );
          }
          for (final child in children) {
            for (final descendant in walkLayout(child)) {
              if (descendant is RegionSlot) {
                throw ArgumentError.value(
                  descendant.id,
                  'layout "${this.id}"',
                  'Region "${descendant.id}" cannot be inside scroll strip '
                      '"$id": its scrolling would compete with the region',
                );
              }
            }
          }
        case CanvasNode(:final width, :final height, :final children):
          if (!width.isFinite ||
              width <= 0 ||
              !height.isFinite ||
              height <= 0) {
            throw ArgumentError.value(
              '$width x $height',
              'layout "$id"',
              'Canvas width and height must be finite and positive',
            );
          }
          for (final child in children) {
            final validSize =
                child.width.isFinite &&
                child.width > 0 &&
                child.height.isFinite &&
                child.height > 0;
            final validPosition =
                child.x.isFinite &&
                child.y.isFinite &&
                child.x >= 0 &&
                child.y >= 0 &&
                child.x + child.width <= width + _canvasTolerance &&
                child.y + child.height <= height + _canvasTolerance;
            if (!validSize || !validPosition) {
              throw ArgumentError.value(
                child,
                'layout "$id"',
                validSize
                    ? 'Placed child is outside the $width x $height canvas'
                    : 'Placed child width and height must be finite and '
                          'positive',
              );
            }
          }
        case Gap():
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLayout &&
          other.id == id &&
          other.root == root &&
          other.pinnedRoot == pinnedRoot &&
          listEquals(other.floatingRegions, floatingRegions);

  @override
  int get hashCode =>
      Object.hash(id, root, pinnedRoot, Object.hashAll(floatingRegions));

  @override
  String toString() =>
      'KeyboardLayout($id, $root'
      '${pinnedRoot == null ? '' : ', pinned: $pinnedRoot'}'
      '${floatingRegions.isEmpty ? '' : ', floating: $floatingRegions'})';
}
