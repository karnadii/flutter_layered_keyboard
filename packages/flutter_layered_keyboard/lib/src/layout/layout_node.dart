import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis, Offset, Rect;

import '../theme/key_style.dart';
import 'key_shape.dart';

/// One node of a keyboard layout tree.
///
/// A layout is a tree of containers ([RowNode], [ColumnNode], [GridNode],
/// [ScrollNode], [CanvasNode], [KeyGroupNode]) and leaves ([KeySlot],
/// [SensorSlot], [Gap]). The resolver turns it into flat rectangles.
///
/// Closed on purpose: the resolver handles exactly these nodes, so a
/// custom node could not be laid out. Build the tree from the built-in
/// nodes instead. A minor release may add one, so end a `switch` with
/// a default case.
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

/// Stands for every [LayoutNode] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new node has to be handled in.
@internal
abstract final class UnlistedLayoutNode extends LayoutNode {
  const UnlistedLayoutNode._();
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
final class LayoutChild {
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
final class GridCell {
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
///
/// Closed: a `switch` over every value needs no default case.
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
final class CanvasChild {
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

/// How a touch resolves to the members of a [KeyGroupNode].
///
/// The group only decides which member a touch belongs to; members stay
/// ordinary keys with their own bindings on every layer.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyGroupTouch {
  /// Each member is touched only where it lies.
  ///
  /// A touch on the plate between members goes to the nearest member, as a
  /// touch between canvas keys does. This is the free form's default.
  independent,

  /// A touch that moves from one member to another presses the next one.
  ///
  /// The first member is released as the touch reaches the next. Members
  /// resolve by angle from the group's centre, so the gaps between them
  /// never drop the touch. A partitioned group resolves its touches by
  /// angle from the start.
  roll,

  /// Like [roll], and a touch between two neighbours presses both.
  ///
  /// A four-way group therefore gives eight directions, diagonals included.
  /// The band between two neighbours is `KeyGroupNode.chordAngle` degrees
  /// wide, centred on the boundary between them.
  chord,
}

/// The plate behind the members of a free-form [KeyGroupNode].
///
/// A plate is paint only: it never takes a touch by itself, never moves a
/// key, and a floating sensor cuts it like a keycap. [KeyGroupOutline.none]
/// paints nothing, [KeyGroupOutline.plate] paints the group's own shape,
/// and [KeyGroupOutline.hull] and [KeyGroupOutline.union] take their
/// outline from the members. Equality is by value.
///
/// A minor release may add subtypes: end a `switch` with a default case.
sealed class KeyGroupOutline {
  /// Creates a group outline.
  const KeyGroupOutline();

  /// No plate: the members are still one group.
  const factory KeyGroupOutline.none() = NoneKeyGroupOutline;

  /// The group's own [shape], drawn in its frame and grown by [padding]
  /// units, painted behind the members.
  const factory KeyGroupOutline.plate(KeyShape shape, {double padding}) =
      PlateKeyGroupOutline;

  /// The convex hull of the members' outlines, grown by [padding] units,
  /// with the theme's corner radius.
  ///
  /// A null [padding] takes the theme's default group padding.
  const factory KeyGroupOutline.hull({double? padding}) = HullKeyGroupOutline;

  /// The union of the members' outlines, each grown by [padding] units, so
  /// the plate takes on the members' shape.
  ///
  /// A null [padding] takes the theme's default group padding.
  const factory KeyGroupOutline.union({double? padding}) = UnionKeyGroupOutline;

  /// The plate's own shape, or null for the other outlines.
  ///
  /// Internal: the resolver asks.
  @internal
  KeyShape? get plateShape => null;

  /// How far the plate grows beyond its outline, in group units.
  ///
  /// Null for [KeyGroupOutline.none] and for a hull or union left at the
  /// theme's default padding.
  ///
  /// Internal: the resolver asks.
  @internal
  double? get padding => null;

  /// Whether this outline paints no plate.
  ///
  /// Internal: the resolver asks.
  @internal
  bool get isNone => false;

  /// Whether this outline is the group's own shape.
  ///
  /// Internal: the resolver asks.
  @internal
  bool get isPlate => false;

  /// Whether this outline is the convex hull of the members.
  ///
  /// Internal: the resolver asks.
  @internal
  bool get isHull => false;

  /// Whether this outline is the union of the members.
  ///
  /// Internal: the resolver asks.
  @internal
  bool get isUnion => false;
}

/// Stands for every [KeyGroupOutline] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new outline has to be handled in.
@internal
abstract final class UnlistedKeyGroupOutline extends KeyGroupOutline {
  const UnlistedKeyGroupOutline._();
}

/// No plate: the members are still one group.
///
/// The outline that [KeyGroupOutline.none] makes.
final class NoneKeyGroupOutline extends KeyGroupOutline {
  /// Creates an outline with no plate.
  const NoneKeyGroupOutline();

  @override
  bool get isNone => true;

  @override
  bool operator ==(Object other) => other is NoneKeyGroupOutline;

  @override
  int get hashCode => (NoneKeyGroupOutline).hashCode;

  @override
  String toString() => 'KeyGroupOutline.none()';
}

/// The group's own [shape], grown by [padding].
///
/// The outline that [KeyGroupOutline.plate] makes.
final class PlateKeyGroupOutline extends KeyGroupOutline {
  /// Creates a plate of [shape], grown by [padding] group units.
  const PlateKeyGroupOutline(this.shape, {this.padding = 0});

  /// The plate's shape, drawn in the group's frame.
  final KeyShape shape;

  /// How far the shape grows, in group units.
  @override
  final double padding;

  @override
  KeyShape? get plateShape => shape;

  @override
  bool get isPlate => true;

  @override
  bool operator ==(Object other) =>
      other is PlateKeyGroupOutline &&
      other.shape == shape &&
      other.padding == padding;

  @override
  int get hashCode => Object.hash(PlateKeyGroupOutline, shape, padding);

  @override
  String toString() =>
      'KeyGroupOutline.plate($shape${padding == 0 ? '' : ', padding: $padding'})';
}

/// The convex hull of the members, grown by [padding].
///
/// The outline that [KeyGroupOutline.hull] makes.
final class HullKeyGroupOutline extends KeyGroupOutline {
  /// Creates a hull grown by [padding] group units, or by the theme's
  /// default group padding when it is null.
  const HullKeyGroupOutline({this.padding});

  /// How far the hull grows, in group units, or null for the theme default.
  @override
  final double? padding;

  @override
  bool get isHull => true;

  @override
  bool operator ==(Object other) =>
      other is HullKeyGroupOutline && other.padding == padding;

  @override
  int get hashCode => Object.hash(HullKeyGroupOutline, padding);

  @override
  String toString() =>
      'KeyGroupOutline.hull(${padding == null ? '' : 'padding: $padding'})';
}

/// The union of the members, each grown by [padding].
///
/// The outline that [KeyGroupOutline.union] makes.
final class UnionKeyGroupOutline extends KeyGroupOutline {
  /// Creates a union of members each grown by [padding] group units, or by
  /// the theme's default group padding when it is null.
  const UnionKeyGroupOutline({this.padding});

  /// How far each member grows, in group units, or null for the theme
  /// default.
  @override
  final double? padding;

  @override
  bool get isUnion => true;

  @override
  bool operator ==(Object other) =>
      other is UnionKeyGroupOutline && other.padding == padding;

  @override
  int get hashCode => Object.hash(UnionKeyGroupOutline, padding);

  @override
  String toString() =>
      'KeyGroupOutline.union(${padding == null ? '' : 'padding: $padding'})';
}

/// Several ordinary keys that look and feel like one control.
///
/// A key group is a frame of [width] by [height] units holding member keys:
/// an ABXY cluster on a round plate, a D-pad cut from one cross, an
/// inverted-T of arrows. Each member is a [KeySlot] with its own id, shape
/// and binding on every layer, and works like any key; the group adds a
/// plate ([outline], [plateStyle]) and touch rules ([touch]) only, and
/// never types anything by itself.
///
/// ```dart
/// const arrows = KeyGroupNode(
///   id: 'arrows',
///   width: 3,
///   height: 3,
///   outline: KeyGroupOutline.union(padding: 0.08),
///   semanticLabel: 'Arrows',
///   members: [
///     CanvasChild(KeySlot('up'), x: 1, y: 0, width: 1, height: 1),
///     CanvasChild(KeySlot('right'), x: 2, y: 1, width: 1, height: 1),
///     CanvasChild(KeySlot('down'), x: 1, y: 2, width: 1, height: 1),
///     CanvasChild(KeySlot('left'), x: 0, y: 1, width: 1, height: 1),
///   ],
/// );
/// ```
///
/// The group's [id] shares the namespace of key and sensor slot ids in the
/// layout and must be unique there; a member id must differ from it too.
/// Every member's [CanvasChild.node] must be a [KeySlot]; a member may turn
/// as a canvas child does. `KeyboardLayout.validate` checks the frame, the
/// members and the outline's padding.
///
/// The resolver scales the frame uniformly to fit the group's cell and
/// centres it, so members keep their proportions whatever the cell's aspect
/// ratio. The group is [height] row units tall, like a [KeySlot] of that
/// size, and takes its share of a row or column like one. A group placed by
/// a [CanvasChild] turns as a whole with that rotation; its members turn
/// with it, and their labels follow the child's `isLabelUpright`.
///
/// [KeyGroupNode.partitioned] cuts one shape into sector slices instead of
/// placing members by hand. Presets for the common shapes are in
/// `KeyGroups`.
final class KeyGroupNode extends LayoutNode {
  /// Creates a free-form group of [width] by [height] units holding
  /// [members].
  ///
  /// [width] and [height] must be finite and greater than zero, and every
  /// member must be a [KeySlot] inside the frame;
  /// `KeyboardLayout.validate` checks both.
  const KeyGroupNode({
    required this.id,
    required this.width,
    required this.height,
    required this.members,
    this.outline = const KeyGroupOutline.none(),
    this.touch = KeyGroupTouch.independent,
    this.chordAngle = 30,
    this.plateStyle,
    this.semanticLabel,
  }) : sectorIds = const [],
       shape = null,
       startAngle = -45,
       centerRadius = 0,
       centerId = null,
       _isPartitioned = false;

  /// Creates a group that is one [shape] cut into [sectorIds] slices.
  ///
  /// The shape is the whole control, drawn in the [width] by [height]
  /// frame: an ellipse, a polygon such as a cross or an octagon, or a
  /// custom outline. Sector *i*, clockwise from [startAngle] (degrees from
  /// the top, 0 pointing up), starts at `startAngle + i * 360 / n` and
  /// sweeps `360 / n` degrees, and is a member with id `sectorIds[i]`. The
  /// default start of -45 with four ids centres the sectors on up, right,
  /// down and left.
  ///
  /// Each member's shape is its slice: the shape intersected with its
  /// wedge, minus the centre disc, inset by half the key spacing on every
  /// edge, so neighbouring slices show exactly one spacing between them.
  /// [centerRadius] is a fraction of the shape's inscribed radius, from 0
  /// to 0.8. With [centerId] the disc becomes a centre member, inset the
  /// same way; without one it is a dead hole that still belongs to the
  /// plate.
  ///
  /// Slices are resolved by angle, so [touch] is [KeyGroupTouch.roll] by
  /// default and [KeyGroupTouch.independent] is not allowed here;
  /// `KeyboardLayout.validate` checks the sector count, the centre radius
  /// and the touch mode.
  const KeyGroupNode.partitioned({
    required this.id,
    required this.sectorIds,
    KeyShape this.shape = const KeyShape.ellipse(),
    this.startAngle = -45,
    this.centerRadius = 0,
    this.centerId,
    this.width = 1,
    this.height = 1,
    this.touch = KeyGroupTouch.roll,
    this.chordAngle = 30,
    this.plateStyle,
    this.semanticLabel,
  }) : members = const [],
       outline = const KeyGroupOutline.none(),
       _isPartitioned = true;

  /// The name of the group, shared with the layout's key and sensor ids.
  final String id;

  /// The frame width, in group units.
  final double width;

  /// The frame height, in group units.
  final double height;

  /// The member keys and where they sit in the frame, in declaration order.
  ///
  /// Empty for a partitioned group, whose members are its sectors. Every
  /// member's node must be a [KeySlot].
  final List<CanvasChild> members;

  /// The plate behind the members, or [KeyGroupOutline.none] for none.
  ///
  /// A partitioned group always paints its whole shape as its plate.
  final KeyGroupOutline outline;

  /// How a touch resolves to the members.
  ///
  /// With [KeyGroupTouch.roll] a held touch moves its press from member to
  /// member by angle, without lifting; with [KeyGroupTouch.chord] a touch
  /// in a band between two neighbours presses both. Inside a roll or chord
  /// group the alternates popup, the slide down to an alternate, the
  /// spacebar trackpad and the Backspace word swipe are off, because a
  /// slide there means "move to the next member". Long press still
  /// repeats, and behaviours still hear every press and release.
  final KeyGroupTouch touch;

  /// How wide, in degrees, the band between two neighbouring members is
  /// under [KeyGroupTouch.chord].
  ///
  /// The band is centred on the boundary between the neighbours, so a
  /// four-way group with the default 30 degrees gives diagonals within
  /// 15 degrees of each corner. It must be from 0 to half the narrowest
  /// angle between neighbouring members; `KeyboardLayout.validate`
  /// reports a wider band.
  final double chordAngle;

  /// Overrides of the plate's colour, border and shadows.
  ///
  /// Over the theme's key group values; only `color`, `border` and
  /// `shadow` are read.
  final KeyStyle? plateStyle;

  /// What a screen reader announces for the group as a whole.
  final String? semanticLabel;

  /// The sector member ids of a partitioned group, clockwise.
  ///
  /// Empty for a free-form group.
  final List<String> sectorIds;

  /// The whole shape a partitioned group is cut from, or null for a
  /// free-form group.
  final KeyShape? shape;

  /// Where the first sector starts, in degrees clockwise from the top.
  final double startAngle;

  /// The centre disc's radius as a fraction of the shape's inscribed
  /// radius, from 0 to 0.8.
  final double centerRadius;

  /// The centre member's id, or null when the centre is a dead hole.
  final String? centerId;

  final bool _isPartitioned;

  /// Whether this group is one shape cut into slices.
  bool get isPartitioned => _isPartitioned;

  @override
  double get intrinsicUnits => height;

  /// The member ids, in declaration order: the placed keys of a free-form
  /// group, or a partitioned group's sectors clockwise then its centre.
  ///
  /// Internal: the layout walk and the keymap's reading order ask.
  @internal
  List<String> get memberIds => _isPartitioned
      ? [...sectorIds, ?centerId]
      : [
          for (final member in members)
            if (member.node case KeySlot(:final id)) id,
        ];

  @override
  bool operator ==(Object other) =>
      other is KeyGroupNode &&
      other.id == id &&
      other.width == width &&
      other.height == height &&
      listEquals(other.members, members) &&
      other.outline == outline &&
      other.touch == touch &&
      other.chordAngle == chordAngle &&
      other.plateStyle == plateStyle &&
      other.semanticLabel == semanticLabel &&
      listEquals(other.sectorIds, sectorIds) &&
      other.shape == shape &&
      other.startAngle == startAngle &&
      other.centerRadius == centerRadius &&
      other.centerId == centerId &&
      other._isPartitioned == _isPartitioned;

  @override
  int get hashCode => Object.hashAll([
    id,
    width,
    height,
    Object.hashAll(members),
    outline,
    touch,
    chordAngle,
    plateStyle,
    semanticLabel,
    Object.hashAll(sectorIds),
    shape,
    startAngle,
    centerRadius,
    centerId,
    _isPartitioned,
  ]);

  @override
  String toString() => _isPartitioned
      ? 'KeyGroupNode.partitioned($id, sectors: $sectorIds'
            '${centerId == null ? '' : ', center: $centerId'})'
      : 'KeyGroupNode($id, $width x $height, members: $members, '
            'outline: $outline, touch: ${touch.name})';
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
    case KeyGroupNode(:final isPartitioned, :final members, :final memberIds):
      if (isPartitioned) {
        // A partitioned group's members are its sectors and centre; they
        // are keys like any other, so the walk visits them as slots.
        for (final id in memberIds) {
          yield KeySlot(id);
        }
      } else {
        for (final member in members) {
          yield* walkLayout(member.node);
        }
      }
    case KeySlot():
    case SensorSlot():
    case Gap():
      break;
    case UnlistedLayoutNode():
      throw StateError('Never made.');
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
    case KeyGroupNode(:final memberIds):
      yield* memberIds;
    case UnlistedLayoutNode():
      throw StateError('Never made.');
  }
}

/// Whether [frameCenter] lies strictly inside [member]'s inscribed disc
/// (within half its smaller side of its centre): the member a roll or
/// chord group takes by radius at its centre, where there can be at most
/// one.
///
/// Internal: validation and the resolver ask.
@internal
bool groupMemberIsCentreCandidate(CanvasChild member, Offset frameCenter) {
  final centre = canvasChildRotatedCenter(member);
  final limit = math.min(member.width, member.height) / 2;
  return (centre - frameCenter).distance < limit - 1e-9;
}

/// The angle of [point] from [center], in degrees clockwise from up,
/// from 0 to just under 360.
///
/// Internal: validation and touch resolution ask.
@internal
double groupAngleDegrees(Offset center, Offset point) {
  final offset = point - center;
  return (math.atan2(offset.dx, -offset.dy) * 180 / math.pi) % 360;
}

/// The narrowest clockwise gap between neighbouring [angles] (degrees
/// from up, any range), or null with fewer than two.
///
/// Internal: validation asks how wide a chord band may be.
@internal
double? groupNarrowestGap(List<double> angles) {
  if (angles.length < 2) return null;
  final sorted = [for (final angle in angles) angle % 360]..sort();
  var narrowest = 360.0;
  for (var i = 0; i < sorted.length; i++) {
    final clockwise = i + 1 < sorted.length
        ? sorted[i + 1] - sorted[i]
        : 360.0 + sorted[0] - sorted[i];
    if (clockwise < narrowest) narrowest = clockwise;
  }
  return narrowest;
}
