import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis, Offset, Rect;

import 'key_shape.dart';

/// One node of a keyboard layout tree.
///
/// A layout is a tree of containers ([RowNode], [ColumnNode], [GridNode],
/// [ScrollNode], [CanvasNode]) and leaves ([KeySlot], [SensorSlot], [Gap]).
/// The resolver turns it into flat rectangles.
///
/// Closed on purpose: the resolver handles exactly these nodes, so a
/// custom node could not be laid out. Build the tree from the built-in
/// nodes instead.
sealed class LayoutNode {
  /// Creates a layout node.
  const LayoutNode();

  /// How many row units this node needs when nothing else sets its height.
  ///
  /// A row is as tall as its tallest child and at least one unit, a column sums
  /// its children, a grid uses its row count, a canvas its height and a leaf is
  /// one unit. The resolver multiplies it by the resolved unit.
  double get intrinsicUnits;
}

/// A key of the layout, identified by [id].
final class KeySlot extends LayoutNode {
  /// Creates a slot for the key [id], with an optional [shape].
  const KeySlot(this.id, {this.shape});

  /// The key this slot shows.
  final String id;

  /// The outline of the key, or null for a plain rectangle.
  ///
  /// The shape is geometry, so it follows the slot through every layer that
  /// uses this layout. It decides how the key is painted and where it is
  /// touched.
  final KeyShape? shape;

  @override
  double get intrinsicUnits => 1;

  @override
  bool operator ==(Object other) =>
      other is KeySlot && other.id == id && other.shape == shape;

  @override
  int get hashCode => Object.hash(id, shape);

  @override
  String toString() => shape == null ? 'KeySlot($id)' : 'KeySlot($id, $shape)';
}

/// A non-key touch area of the layout, identified by [id].
///
/// A sensor takes its share of the row or column like a key, but it has no
/// label and types nothing: it is a surface for touches, such as a touchpad.
/// The keymap puts a sensor in it with `Keymap.sensors`, by [id]; a
/// sensor slot without a sensor is inert.
///
/// Sensor ids are their own namespace. They must be unique in a layout and
/// must not equal any key id, and a sensor cannot sit inside a [ScrollNode],
/// whose scrolling would compete with the sensor's drag.
///
/// A sensor is not focusable: it is skipped by D-pad traversal, since a
/// touchpad or joystick cannot be operated by a D-pad. It never takes focus
/// from the text field.
final class SensorSlot extends LayoutNode {
  /// Creates a sensor slot for [id], with an optional [shape].
  const SensorSlot(this.id, {this.shape, this.isKeySized = false});

  /// The id of the sensor, and of the sensor it shows.
  final String id;

  /// The outline of the sensor, or null for a plain rectangle.
  ///
  /// The shape is geometry, so it follows the slot through every layer that
  /// uses this layout. It decides how the sensor is painted and where it is
  /// touched.
  final KeyShape? shape;

  /// Whether the sensor is drawn as large as a key in this slot would be.
  ///
  /// Then the key gap stays free around it, for a sensor that stands among
  /// keys. Touches in the gap still reach the sensor, as they reach a key.
  /// Otherwise the sensor fills its slot.
  final bool isKeySized;

  @override
  double get intrinsicUnits => 1;

  @override
  bool operator ==(Object other) =>
      other is SensorSlot &&
      other.id == id &&
      other.shape == shape &&
      other.isKeySized == isKeySized;

  @override
  int get hashCode => Object.hash(id, shape, isKeySized);

  @override
  String toString() =>
      'SensorSlot($id'
      '${shape == null ? '' : ', $shape'}'
      '${isKeySized ? ', key-sized' : ''})';
}

/// Empty space in a layout.
///
/// It takes its share of the row or column like a key, but draws nothing and
/// resolves to no geometry. Today's spacer keys become gaps.
final class Gap extends LayoutNode {
  /// Creates an empty slot.
  const Gap();

  @override
  double get intrinsicUnits => 1;

  @override
  bool operator ==(Object other) => other is Gap;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'Gap()';
}

/// One child of a [RowNode] or [ColumnNode], with how it is sized.
///
/// Exactly one of [flex] and [units] is set. A flexible child shares the space
/// that is left after the fixed ones; a fixed child takes [units] row units.
@immutable
class LayoutChild {
  /// Creates a child that shares the remaining space with the weight [flex].
  ///
  /// [flex] must be finite and greater than zero.
  const LayoutChild.flex(this.node, this.flex) : units = null;

  /// Creates a child that takes [units] row units.
  ///
  /// [units] must be finite and not negative.
  const LayoutChild.fixed(this.node, this.units) : flex = null;

  /// The node to place.
  final LayoutNode node;

  /// The weight among flexible siblings, or null for a fixed child.
  final double? flex;

  /// The number of row units, or null for a flexible child.
  final double? units;

  /// Whether this child shares the remaining space.
  bool get isFlex => flex != null;

  /// The row units this child adds to its parent's intrinsic height.
  ///
  /// A fixed child adds its units; a flexible child adds the intrinsic units of
  /// its node, since flex only redistributes space that the parent already has.
  double get intrinsicUnits => units ?? node.intrinsicUnits;

  @override
  bool operator ==(Object other) =>
      other is LayoutChild &&
      other.node == node &&
      other.flex == flex &&
      other.units == units;

  @override
  int get hashCode => Object.hash(node, flex, units);

  @override
  String toString() =>
      'LayoutChild($node, ${flex != null ? 'flex: $flex' : 'units: $units'})';
}

/// Places its children side by side, left to right.
///
/// Children are sized by flex or fixed units; see [LayoutChild]. Their physical
/// order is always left to right, whatever the app's text direction.
final class RowNode extends LayoutNode {
  /// Creates a row of [children].
  const RowNode(this.children);

  /// The children, from left to right.
  final List<LayoutChild> children;

  // A child's flex or fixed size is its width here, so only its node says how
  // tall it is.
  @override
  double get intrinsicUnits => children.fold(
    1,
    (tallest, child) => math.max(tallest, child.node.intrinsicUnits),
  );

  @override
  bool operator ==(Object other) =>
      other is RowNode && listEquals(other.children, children);

  @override
  int get hashCode => Object.hash(RowNode, Object.hashAll(children));

  @override
  String toString() => 'RowNode($children)';
}

/// Stacks its children top to bottom.
///
/// Its intrinsic height is the sum of its children's units.
final class ColumnNode extends LayoutNode {
  /// Creates a column of [children].
  const ColumnNode(this.children);

  /// The children, from top to bottom.
  final List<LayoutChild> children;

  @override
  double get intrinsicUnits =>
      children.fold(0, (sum, child) => sum + child.intrinsicUnits);

  @override
  bool operator ==(Object other) =>
      other is ColumnNode && listEquals(other.children, children);

  @override
  int get hashCode => Object.hash(ColumnNode, Object.hashAll(children));

  @override
  String toString() => 'ColumnNode($children)';
}

/// One entry of a [GridNode]: [node] at [column], [row], spanning cells.
@immutable
class GridCell {
  /// Creates a cell of [node] at [column], [row].
  ///
  /// [column] and [row] are zero based. [columnSpan] and [rowSpan] are at least
  /// one; `KeyboardLayout.validate` checks that the cell fits the grid.
  const GridCell({
    required this.node,
    required this.column,
    required this.row,
    this.columnSpan = 1,
    this.rowSpan = 1,
  });

  /// What the cell shows.
  final LayoutNode node;

  /// The first column, zero based.
  final int column;

  /// The first row, zero based.
  final int row;

  /// How many columns the cell covers.
  final int columnSpan;

  /// How many rows the cell covers.
  final int rowSpan;

  @override
  bool operator ==(Object other) =>
      other is GridCell &&
      other.node == node &&
      other.column == column &&
      other.row == row &&
      other.columnSpan == columnSpan &&
      other.rowSpan == rowSpan;

  @override
  int get hashCode => Object.hash(node, column, row, columnSpan, rowSpan);

  @override
  String toString() =>
      'GridCell($node, column: $column, row: $row, '
      'columnSpan: $columnSpan, rowSpan: $rowSpan)';
}

/// A grid of [columns] by [rows] equal tracks with spanning cells.
///
/// Its intrinsic height is [rows] units. Cells are placed in reading order for
/// focus; `KeyboardLayout.validate` rejects cells outside the grid and
/// overlapping cells.
final class GridNode extends LayoutNode {
  /// Creates a grid.
  ///
  /// [columns] and [rows] must be positive.
  const GridNode({
    required this.columns,
    required this.rows,
    required this.cells,
  });

  /// The number of equal-width columns.
  final int columns;

  /// The number of equal-height rows.
  final int rows;

  /// The cells of the grid, in no required order.
  final List<GridCell> cells;

  @override
  double get intrinsicUnits => rows.toDouble();

  @override
  bool operator ==(Object other) =>
      other is GridNode &&
      other.columns == columns &&
      other.rows == rows &&
      listEquals(other.cells, cells);

  @override
  int get hashCode =>
      Object.hash(GridNode, columns, rows, Object.hashAll(cells));

  @override
  String toString() =>
      'GridNode(columns: $columns, rows: $rows, cells: $cells)';
}

/// A strip of the layout that scrolls inside its own slot.
///
/// The strip fills the slot its parent gives it and clips the content to it.
/// Children are laid out one after another along [axis], so content longer
/// than the slot scrolls.
///
/// [visibleUnits] sets the scale of the axis: one strip unit is the viewport
/// extent divided by it, so exactly that many one-unit children fit. A
/// horizontal strip of ten units in a full-width row has keys as wide as a
/// plain ten-key row, and a vertical strip in a taller slot has taller keys.
/// The count also sets the strip's intrinsic height: a vertical strip is that
/// many row units tall, and hidden children do not make the keyboard taller.
/// A horizontal strip is as tall as its tallest child. With a fractional
/// count a page ends in the middle of a child.
///
/// The strip is identified by [id]. The keyboard keeps its scroll position
/// while a strip with the same id is shown, across rebuilds and layer changes,
/// and forgets it when the strip goes away.
///
/// ```dart
/// const ScrollNode(
///   id: 'operators',
///   axis: Axis.vertical,
///   visibleUnits: 1,
///   children: [KeySlot('plus'), KeySlot('minus')],
/// )
/// ```
final class ScrollNode extends LayoutNode {
  /// Creates a scrolling strip.
  ///
  /// [visibleUnits] must be finite and greater than zero.
  const ScrollNode({
    required this.id,
    required this.axis,
    required this.children,
    required this.visibleUnits,
    this.shouldSnapToPages = false,
  });

  /// The name the strip keeps its scroll position under.
  final String id;

  /// The direction the content scrolls in.
  final Axis axis;

  /// The content, in scroll order.
  final List<LayoutNode> children;

  /// How many child units fit in the viewport along [axis].
  ///
  /// The strip scales its axis by this, so its children follow the space it
  /// gets. A vertical strip also asks its parent for this many row units of
  /// height; the slot may still give it another one. A horizontal strip is as
  /// tall as its tallest child.
  final double visibleUnits;

  /// Whether a drag settles on whole pages, a page being the visible length.
  final bool shouldSnapToPages;

  @override
  double get intrinsicUnits => axis == Axis.vertical
      ? visibleUnits
      : children.fold(
          1,
          (tallest, child) => math.max(tallest, child.intrinsicUnits),
        );

  @override
  bool operator ==(Object other) =>
      other is ScrollNode &&
      other.id == id &&
      other.axis == axis &&
      listEquals(other.children, children) &&
      other.visibleUnits == visibleUnits &&
      other.shouldSnapToPages == shouldSnapToPages;

  @override
  int get hashCode => Object.hash(
    id,
    axis,
    Object.hashAll(children),
    visibleUnits,
    shouldSnapToPages,
  );

  @override
  String toString() =>
      'ScrollNode($id, axis: $axis, visibleUnits: $visibleUnits'
      '${shouldSnapToPages ? ', shouldSnapToPages' : ''}, children: $children)';
}

/// How a [CanvasNode] maps its unit space onto the slot it is given.
enum CanvasFit {
  /// Fills the slot, scaling x and y independently.
  ///
  /// A square child becomes a rectangle unless the slot has the canvas aspect
  /// ratio.
  stretch,

  /// Keeps the canvas aspect ratio and centres it in the slot.
  ///
  /// A square child stays square, so circles stay circles. This is the
  /// default.
  contain,
}

/// One child of a [CanvasNode], placed at [x], [y] with a size, in canvas
/// units.
///
/// [x], [y], [width] and [height] describe the child *before* [rotation],
/// so a placement that turns keys, such as a KLE layout's `r` with its
/// `rx`/`ry` pivot, maps directly: [pivot] is that turn's centre.
@immutable
class CanvasChild {
  /// Places [node] at ([x], [y]) with [width] and [height] canvas units,
  /// turned by [rotation] degrees clockwise about [pivot].
  const CanvasChild(
    this.node, {
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.pivot,
    this.isLabelUpright = false,
  });

  /// The node to place.
  final LayoutNode node;

  /// The left edge, in canvas units, before [rotation].
  final double x;

  /// The top edge, in canvas units, before [rotation].
  final double y;

  /// The width, in canvas units.
  final double width;

  /// The height, in canvas units.
  final double height;

  /// How far the child turns, in degrees clockwise on screen.
  ///
  /// Zero keeps the child upright, as most children are.
  final double rotation;

  /// The point the child turns around, in canvas units.
  ///
  /// Null turns the child about its own centre. A pivot away from the
  /// centre moves the child as it turns, so a whole cluster can share one
  /// pivot, as KLE's `rx`/`ry` and Ergogen's splay origin do. The child
  /// itself still turns about its own centre.
  final Offset? pivot;

  /// Whether a key's label and hints stay upright when the child turns.
  ///
  /// The keycap still turns with the child; only its content is
  /// counter-rotated, so a legend stays readable on a turned key.
  final bool isLabelUpright;

  @override
  bool operator ==(Object other) =>
      other is CanvasChild &&
      other.node == node &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.rotation == rotation &&
      other.pivot == pivot &&
      other.isLabelUpright == isLabelUpright;

  @override
  int get hashCode =>
      Object.hash(node, x, y, width, height, rotation, pivot, isLabelUpright);

  @override
  String toString() =>
      'CanvasChild($node, x: $x, y: $y, width: $width, height: $height'
      '${rotation == 0 ? '' : ', rotation: $rotation'}'
      '${pivot == null ? '' : ', pivot: $pivot'}'
      '${isLabelUpright ? ', isLabelUpright: true' : ''})';
}

/// [vector] turned by [radians] clockwise on screen, where y grows down
/// (so turning right by a quarter turn points down).
///
/// Child of the layout math shared by the fitted canvas, validation and
/// the resolver. Internal: not exported from the main library.
@internal
Offset rotateClockwise(Offset vector, double radians) {
  if (radians == 0) return vector;
  final cos = math.cos(radians);
  final sin = math.sin(radians);
  return Offset(
    vector.dx * cos - vector.dy * sin,
    vector.dx * sin + vector.dy * cos,
  );
}

/// The centre of [child] before its rotation, in canvas units.
///
/// Internal: not exported from the main library.
@internal
Offset canvasChildCenter(CanvasChild child) =>
    Offset(child.x + child.width / 2, child.y + child.height / 2);

/// The centre of [child] after [CanvasChild.pivot] is baked in, in
/// canvas units: `pivot + R(rotation) * (center - pivot)`.
///
/// Internal: not exported from the main library.
@internal
Offset canvasChildRotatedCenter(CanvasChild child) {
  final pivot = child.pivot ?? canvasChildCenter(child);
  final center = canvasChildCenter(child);
  final radians = child.rotation * math.pi / 180;
  return pivot + rotateClockwise(center - pivot, radians);
}

/// The axis-aligned bounds of [child] after its rotation, in canvas
/// units.
///
/// Internal: not exported from the main library.
@internal
Rect canvasChildRotatedBounds(CanvasChild child) {
  final center = canvasChildRotatedCenter(child);
  final radians = child.rotation * math.pi / 180;
  if (radians == 0) {
    return Rect.fromLTWH(
      center.dx - child.width / 2,
      center.dy - child.height / 2,
      child.width,
      child.height,
    );
  }
  final halfWidth = child.width / 2;
  final halfHeight = child.height / 2;
  final corners = [
    for (final corner in [
      Offset(-halfWidth, -halfHeight),
      Offset(halfWidth, -halfHeight),
      Offset(halfWidth, halfHeight),
      Offset(-halfWidth, halfHeight),
    ])
      center + rotateClockwise(corner, radians),
  ];
  final left = corners.map((corner) => corner.dx).reduce(math.min);
  final right = corners.map((corner) => corner.dx).reduce(math.max);
  final top = corners.map((corner) => corner.dy).reduce(math.min);
  final bottom = corners.map((corner) => corner.dy).reduce(math.max);
  return Rect.fromLTRB(left, top, right, bottom);
}

/// A free canvas of [width] by [height] units with children placed on it.
///
/// Each [CanvasChild] sits at its own position and size, so layouts that do
/// not follow a grid, such as a gamepad with a D-pad cluster on one side and
/// face buttons on the other, are written directly.
///
/// Children may overlap. Later children paint on top of earlier ones and win a
/// touch where they overlap. Focus and semantics follow reading order, top to
/// bottom and then left to right, not list order.
///
/// The canvas fills the slot its parent gives it. By default it keeps its
/// aspect ratio and is centred in the slot ([CanvasFit.contain]), so circles
/// stay circles; [CanvasFit.stretch] fills the slot on both axes instead. Its
/// intrinsic height is [height] units.
///
/// ```dart
/// const CanvasNode(
///   width: 4,
///   height: 2,
///   children: [
///     CanvasChild(KeySlot('left'), x: 0, y: 0.5, width: 1, height: 1),
///     CanvasChild(KeySlot('right'), x: 1, y: 0.5, width: 3, height: 1),
///   ],
/// )
/// ```
final class CanvasNode extends LayoutNode {
  /// Creates a canvas.
  ///
  /// [width] and [height] must be finite and greater than zero. Every child
  /// must lie inside the canvas; `KeyboardLayout.validate` checks it.
  const CanvasNode({
    required this.width,
    required this.height,
    required this.children,
    this.fit = CanvasFit.contain,
  });

  /// Creates a canvas that fits [children] turned as they are.
  ///
  /// [width] and [height] come from the rotated bounds of the children,
  /// and the children move so the smallest x and y of those bounds equal
  /// [padding]. Importers build their placements this way, so the core
  /// never learns their pivots or anchors.
  factory CanvasNode.fitted(
    List<CanvasChild> children, {
    double padding = 0,
    CanvasFit fit = CanvasFit.contain,
  }) {
    assert(
      padding.isFinite && padding >= 0,
      'padding must be finite and not negative',
    );
    if (children.isEmpty) {
      return CanvasNode(
        width: padding * 2,
        height: padding * 2,
        children: children,
        fit: fit,
      );
    }
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final child in children) {
      final bounds = canvasChildRotatedBounds(child);
      left = math.min(left, bounds.left);
      top = math.min(top, bounds.top);
      right = math.max(right, bounds.right);
      bottom = math.max(bottom, bounds.bottom);
    }
    final shift = Offset(padding - left, padding - top);
    return CanvasNode(
      width: right - left + padding * 2,
      height: bottom - top + padding * 2,
      fit: fit,
      children: [
        for (final child in children)
          CanvasChild(
            child.node,
            x: child.x + shift.dx,
            y: child.y + shift.dy,
            width: child.width,
            height: child.height,
            rotation: child.rotation,
            pivot: child.pivot == null ? null : child.pivot! + shift,
            isLabelUpright: child.isLabelUpright,
          ),
      ],
    );
  }

  /// The canvas width, in units.
  final double width;

  /// The canvas height, in units.
  final double height;

  /// The children, in stacking order: later children are on top.
  final List<CanvasChild> children;

  /// How units map onto the slot.
  final CanvasFit fit;

  @override
  double get intrinsicUnits => height;

  @override
  bool operator ==(Object other) =>
      other is CanvasNode &&
      other.width == width &&
      other.height == height &&
      other.fit == fit &&
      listEquals(other.children, children);

  @override
  int get hashCode =>
      Object.hash(CanvasNode, width, height, fit, Object.hashAll(children));

  @override
  String toString() =>
      'CanvasNode(width: $width, height: $height, fit: $fit, '
      'children: $children)';
}

/// Visits [root] and its descendants in tree order.
///
/// Rows and columns keep their child order; grid cells are visited in list
/// order, a scroll strip visits its content in scroll order and a canvas
/// visits its children in stacking order. Key slots come out in reading order
/// for a rows-built layout.
Iterable<LayoutNode> walkLayout(LayoutNode root) sync* {
  yield root;
  switch (root) {
    case RowNode(:final children) || ColumnNode(:final children):
      for (final child in children) {
        yield* walkLayout(child.node);
      }
    case GridNode(:final cells):
      for (final cell in cells) {
        yield* walkLayout(cell.node);
      }
    case ScrollNode(:final children):
      for (final child in children) {
        yield* walkLayout(child);
      }
    case CanvasNode(:final children):
      for (final child in children) {
        yield* walkLayout(child.node);
      }
    case KeySlot():
    case SensorSlot():
    case Gap():
  }
}

/// The keys below [node] that no scroll strip moves, in tree order.
@internal
Iterable<String> fixedKeyIds(LayoutNode node) sync* {
  switch (node) {
    case KeySlot(:final id):
      yield id;
    case SensorSlot() || Gap() || ScrollNode():
      return;
    case RowNode(:final children) || ColumnNode(:final children):
      for (final child in children) {
        yield* fixedKeyIds(child.node);
      }
    case GridNode(:final cells):
      for (final cell in cells) {
        yield* fixedKeyIds(cell.node);
      }
    case CanvasNode(:final children):
      for (final child in children) {
        yield* fixedKeyIds(child.node);
      }
  }
}
