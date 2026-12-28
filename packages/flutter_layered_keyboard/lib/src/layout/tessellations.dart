import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'key_shape.dart';
import 'layout_node.dart';

/// How a hexagon tile points.
///
/// Closed: a `switch` over every value needs no default case.
enum HexOrientation {
  /// A vertex at the top and bottom, flat sides at left and right.
  ///
  /// Rows of hexagons are offset by half a unit from one row to the next.
  pointyTop,

  /// Flat sides at the top and bottom, vertices at left and right.
  ///
  /// Columns of hexagons are offset by half a unit from one column to the
  /// next.
  flatTop,
}

/// Canvas layouts whose polygon keys tile edge to edge.
///
/// Every key is an unrotated [KeySlot] with a [KeyShape.polygon] shape, so
/// the resolver needs nothing new: each tile's cell is its bounding box, its
/// shape's fractions are the tile within it, and the outline spacing puts
/// exactly one key spacing between neighbours sharing an edge — the slanted
/// edges included. Tiles are listed in reading order, row by row.
///
/// The default id of the tile at a (row, column) is `'t:$row:$column'`;
/// pass `idOf` to name tiles otherwise.
abstract final class Tessellations {
  /// Alternating up and down triangles, one unit wide at the base.
  ///
  /// Each row is `sqrt(3) / 2` units tall (the height of an equilateral
  /// triangle on a one-unit base): an up triangle's base runs along the
  /// row's bottom edge, the next tile down shares its slanted side, and the
  /// rows stack base to base. The canvas is `(columns + 1) / 2` units wide
  /// — a trailing down triangle reaches half a unit past the last up one's
  /// base — and `rows` triangle heights tall.
  static CanvasNode triangles({
    required int rows,
    required int columns,
    String Function(int row, int column)? idOf,
  }) {
    _checkGrid(rows, columns);
    final nameOf = idOf ?? (row, column) => 't:$row:$column';
    final height = math.sqrt(3) / 2;
    return CanvasNode(
      width: (columns + 1) / 2,
      height: rows * height,
      children: [
        for (var row = 0; row < rows; row++)
          for (var column = 0; column < columns; column++)
            _tile(
              nameOf(row, column),
              x: column.isEven
                  ? (column ~/ 2).toDouble()
                  : (column - 1) / 2 + 0.5,
              y: row * height,
              width: 1,
              height: height,
              fractions: column.isEven ? _upTriangle : _downTriangle,
            ),
      ],
    );
  }

  /// Regular hexagons, one unit across the flats.
  ///
  /// With [HexOrientation.pointyTop] (the default) a tile is one unit wide
  /// across its left and right flats and `2 / sqrt(3)` tall; rows sit
  /// `sqrt(3) / 2` units apart, odd rows shifted half a unit right, so the
  /// canvas is `columns + 0.5` units wide when there is more than one row.
  ///
  /// With [HexOrientation.flatTop] a tile is one unit tall across its top
  /// and bottom flats and `2 / sqrt(3)` wide; columns sit `sqrt(3) / 2`
  /// units apart, odd columns shifted half a unit down, so the canvas is
  /// `rows + 0.5` units tall when there is more than one column.
  static CanvasNode hexagons({
    required int rows,
    required int columns,
    HexOrientation orientation = HexOrientation.pointyTop,
    String Function(int row, int column)? idOf,
  }) {
    _checkGrid(rows, columns);
    final nameOf = idOf ?? (row, column) => 't:$row:$column';
    final flat = 1.0;
    final point = 2 / math.sqrt(3);
    final step = math.sqrt(3) / 2;
    return switch (orientation) {
      HexOrientation.pointyTop => CanvasNode(
        width: columns * flat + (rows > 1 ? 0.5 : 0),
        height: point + (rows - 1) * step,
        children: [
          for (var row = 0; row < rows; row++)
            for (var column = 0; column < columns; column++)
              _tile(
                nameOf(row, column),
                x: column * flat + (row.isOdd ? 0.5 : 0),
                y: row * step,
                width: flat,
                height: point,
                fractions: _pointyHexagon,
              ),
        ],
      ),
      HexOrientation.flatTop => CanvasNode(
        width: point + (columns - 1) * step,
        height: rows * flat + (columns > 1 ? 0.5 : 0),
        children: [
          for (var row = 0; row < rows; row++)
            for (var column = 0; column < columns; column++)
              _tile(
                nameOf(row, column),
                x: column * step,
                y: row * flat + (column.isOdd ? 0.5 : 0),
                width: point,
                height: flat,
                fractions: _flatHexagon,
              ),
        ],
      ),
    };
  }

  /// Rhombi (diamonds) with unit sides and an acute corner of [angle]
  /// degrees.
  ///
  /// Each tile is a parallelogram on a horizontal unit side and a second
  /// side one unit long turned [angle] clockwise from it, so at the default
  /// 60 degrees the tiles lean right as the rows descend. At 90 degrees
  /// they are plain squares. The canvas holds exactly the tiles: no
  /// padding is added around the leaning rows.
  static CanvasNode rhombi({
    required int rows,
    required int columns,
    double angle = 60,
    String Function(int row, int column)? idOf,
  }) {
    _checkGrid(rows, columns);
    if (!angle.isFinite || angle <= 0 || angle >= 180) {
      throw ArgumentError.value(
        angle,
        'angle',
        'The acute angle of a rhombus must lie between 0 and 180 degrees',
      );
    }
    final nameOf = idOf ?? (row, column) => 't:$row:$column';
    final radians = angle * math.pi / 180;
    final slant = Offset(math.cos(radians), math.sin(radians));
    final side = const Offset(1, 0);

    // Every tile's corners, so the canvas can be fitted to the leaning
    // rows whatever the angle (past 90 degrees they lean left).
    final corners = <List<Offset>>[];
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final origin = side * column.toDouble() + slant * row.toDouble();
        final tile = [
          origin,
          origin + side,
          origin + side + slant,
          origin + slant,
        ];
        corners.add(tile);
        for (final corner in tile) {
          left = math.min(left, corner.dx);
          top = math.min(top, corner.dy);
          right = math.max(right, corner.dx);
          bottom = math.max(bottom, corner.dy);
        }
      }
    }

    var index = 0;
    return CanvasNode(
      width: right - left,
      height: bottom - top,
      children: [
        for (var row = 0; row < rows; row++)
          for (var column = 0; column < columns; column++)
            _tileFromCorners(nameOf(row, column), [
              for (final corner in corners[index++]) corner - Offset(left, top),
            ]),
      ],
    );
  }

  static void _checkGrid(int rows, int columns) {
    if (rows <= 0 || columns <= 0) {
      throw ArgumentError(
        'A tessellation needs positive rows and columns, '
        'got $rows by $columns',
      );
    }
  }

  static CanvasChild _tile(
    String id, {
    required double x,
    required double y,
    required double width,
    required double height,
    required List<Offset> fractions,
  }) => CanvasChild(
    KeySlot(id, shape: KeyShape.polygon(fractions)),
    x: x,
    y: y,
    width: width,
    height: height,
  );

  /// A tile whose cell is the bounds of its [corners] (already in canvas
  /// coordinates), its shape the corners as fractions of that cell.
  static CanvasChild _tileFromCorners(String id, List<Offset> corners) {
    var left = corners.first.dx;
    var top = corners.first.dy;
    var right = left;
    var bottom = top;
    for (final corner in corners) {
      left = math.min(left, corner.dx);
      top = math.min(top, corner.dy);
      right = math.max(right, corner.dx);
      bottom = math.max(bottom, corner.dy);
    }
    final width = right - left;
    final height = bottom - top;
    return CanvasChild(
      KeySlot(
        id,
        shape: KeyShape.polygon([
          for (final corner in corners)
            Offset((corner.dx - left) / width, (corner.dy - top) / height),
        ]),
      ),
      x: left,
      y: top,
      width: width,
      height: height,
    );
  }

  static const _upTriangle = [Offset(0.5, 0), Offset(1, 1), Offset(0, 1)];

  static const _downTriangle = [Offset(0, 0), Offset(1, 0), Offset(0.5, 1)];

  static const _pointyHexagon = [
    Offset(0.5, 0),
    Offset(1, 0.25),
    Offset(1, 0.75),
    Offset(0.5, 1),
    Offset(0, 0.75),
    Offset(0, 0.25),
  ];

  static const _flatHexagon = [
    Offset(0.25, 0),
    Offset(0.75, 0),
    Offset(1, 0.5),
    Offset(0.75, 1),
    Offset(0.25, 1),
    Offset(0, 0.5),
  ];
}
