import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/key_geometry.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

/// An L: the left half full height and the bottom half of the right half.
const _lVertices = [
  Offset(0, 0),
  Offset(0.5, 0),
  Offset(0.5, 0.5),
  Offset(1, 0.5),
  Offset(1, 1),
  Offset(0, 1),
];

KeyboardLayout _singleSlotLayout(String id, KeyShape shape) => KeyboardLayout(
  'single',
  RowNode([LayoutChild.flex(KeySlot(id, shape: shape), 1)]),
);

LayoutMetrics _metrics({
  double width = 200,
  double unitHeight = 100,
  Size keyGap = const Size(10, 10),
  double keyCornerRadius = 0,
}) => LayoutMetrics(
  width: width,
  unitHeight: unitHeight,
  keyGap: keyGap,
  keyCornerRadius: keyCornerRadius,
);

/// Points sampled along [path].
List<Offset> _sample(Path path) {
  final points = <Offset>[];
  for (final metric in path.computeMetrics()) {
    final steps = math.max(8, (metric.length / 2).ceil());
    for (var i = 0; i <= steps; i++) {
      final point = metric.getTangentForOffset(metric.length * i / steps);
      if (point != null) points.add(point.position);
    }
  }
  return points;
}

/// The closest approaches of two outlines.
double _gapBetween(Path a, Path b) {
  final pointsA = _sample(a);
  final pointsB = _sample(b);
  var best = double.infinity;
  for (final point in pointsA) {
    for (final other in pointsB) {
      best = math.min(best, (point - other).distance);
    }
  }
  return best;
}

void _expectGap(KeyGeometry a, KeyGeometry b, double gap) {
  expect(
    _gapBetween(a.outlinePath, b.outlinePath),
    closeTo(gap, 0.75),
    reason: 'outlines of ${a.slotId} and ${b.slotId}',
  );
}

void main() {
  group('KeyShape.polygon', () {
    test('maps its fractions into the cell', () {
      const shape = KeyShape.polygon(_lVertices);
      const rect = Rect.fromLTWH(10, 20, 100, 60);
      expect(shape.pathFor(rect).getBounds(), rect);
      expect(shape.contains(rect, const Offset(35, 40)), isTrue);
      expect(shape.contains(rect, const Offset(85, 30)), isFalse);
      expect(shape.contains(rect, const Offset(85, 65)), isTrue);
    });

    test('compares by value', () {
      expect(
        const KeyShape.polygon(_lVertices),
        const KeyShape.polygon(_lVertices),
      );
      expect(
        const KeyShape.polygon(_lVertices).hashCode,
        const KeyShape.polygon(_lVertices).hashCode,
      );
      expect(
        const KeyShape.polygon([Offset(0, 0), Offset(1, 0), Offset(0, 1)]),
        isNot(const KeyShape.polygon(_lVertices)),
      );
      expect(
        const KeyShape.polygon(_lVertices),
        isNot(const KeyShape.ellipse()),
      );
    });

    test('validate rejects fewer than three vertices', () {
      expect(
        _singleSlotLayout(
          'pair',
          const KeyShape.polygon([Offset(0, 0), Offset(1, 1)]),
        ).validate,
        throwsArgumentError,
      );
    });
  });

  group('KeyShape.regularPolygon', () {
    test('has a vertex at the top by default', () {
      const shape = KeyShape.regularPolygon(sides: 6);
      const rect = Rect.fromLTWH(0, 0, 100, 100);
      // Inscribed: the polygon touches the cell at its edge midpoints, so
      // its bounds stay inside the cell.
      expect(shape.pathFor(rect).getBounds().width, lessThan(100));
      expect(shape.contains(rect, const Offset(50, 2)), isTrue);
      expect(shape.contains(rect, const Offset(92, 50)), isTrue);
      expect(shape.contains(rect, const Offset(2, 2)), isFalse);
    });

    test('rotation turns it clockwise in degrees', () {
      const rect = Rect.fromLTWH(0, 0, 100, 100);
      const quarter = KeyShape.regularPolygon(sides: 3, rotation: 90);
      // The top vertex has turned to the right-hand side.
      expect(quarter.contains(rect, const Offset(98, 50)), isTrue);
      expect(quarter.contains(rect, const Offset(50, 2)), isFalse);
      const half = KeyShape.regularPolygon(sides: 3, rotation: 180);
      expect(half.contains(rect, const Offset(50, 98)), isTrue);
    });

    test('needs at least three sides', () {
      expect(() => KeyShape.regularPolygon(sides: 2), throwsAssertionError);
    });

    test('compares by value', () {
      expect(
        const KeyShape.regularPolygon(sides: 6, rotation: 15),
        const KeyShape.regularPolygon(sides: 6, rotation: 15),
      );
      expect(
        const KeyShape.regularPolygon(sides: 6, rotation: 15).hashCode,
        const KeyShape.regularPolygon(sides: 6, rotation: 15).hashCode,
      );
      expect(
        const KeyShape.regularPolygon(sides: 6),
        isNot(const KeyShape.regularPolygon(sides: 5)),
      );
      expect(
        const KeyShape.regularPolygon(sides: 6),
        isNot(const KeyShape.regularPolygon(sides: 6, rotation: 15)),
      );
    });
  });

  group('CustomKeyShape.outline', () {
    test('hands the builder the cell and the inset', () {
      final seen = <(Rect, double)>[];
      Path outline(Rect cell, double inset) {
        seen.add((cell, inset));
        return Path()..addRect(cell.deflate(inset));
      }

      final shape = CustomKeyShape.outline(outline);
      const rect = Rect.fromLTWH(0, 0, 100, 80);
      expect(shape.pathFor(rect).getBounds(), rect);
      expect(seen.last, (rect, 0.0));

      final spaced = shape.outlinePathFor(rect, 7, 3);
      expect(seen.last, (rect, 7.0));
      expect(spaced.getBounds(), rect.deflate(7));
      expect(shape.usesOutlineSpacing, isTrue);
      expect(shape.outlineBuilder, outline);
    });

    test('compares by its builder, unlike the plain shape', () {
      Path outline(Rect cell, double inset) =>
          Path()..addRect(cell.deflate(inset));
      expect(CustomKeyShape.outline(outline), CustomKeyShape.outline(outline));
      expect(
        CustomKeyShape.outline(outline).hashCode,
        CustomKeyShape.outline(outline).hashCode,
      );
      expect(
        CustomKeyShape.outline((cell, inset) => outline(cell, inset)),
        isNot(CustomKeyShape.outline(outline)),
      );
      expect(
        const KeyShape.customOutline(_rectOutline),
        const CustomKeyShape.outline(_rectOutline),
      );
      expect(
        const KeyShape.customOutline(_rectOutline).usesOutlineSpacing,
        isTrue,
      );
    });
  });

  group('outline spacing', () {
    test('a polygon keycap is its whole cell, spaced along the outline', () {
      final layout = _singleSlotLayout('l', const KeyShape.polygon(_lVertices));
      final key = resolveLayout(
        layout,
        _metrics(width: 200, unitHeight: 100, keyCornerRadius: 6),
      )['l']!;

      expect(key.keycap, key.hitBounds);
      expect(key.outlineInset, 5);
      expect(key.outlineCornerRadius, 6);
      // The anchor is the inset outline's bounds, not the cell's.
      expect(key.anchor, const Rect.fromLTRB(5, 5, 195, 95));

      final outline = key.outlinePath;
      expect(outline.contains(const Offset(25, 50)), isTrue);
      // Five pixels from the top edge is the line; inside it is touchable.
      expect(outline.contains(const Offset(25, 3)), isFalse);
      expect(outline.contains(const Offset(25, 6)), isTrue);
      // The notch is outside; just below its edge is inside.
      expect(outline.contains(const Offset(150, 25)), isFalse);
      expect(outline.contains(const Offset(150, 54)), isFalse);
      expect(outline.contains(const Offset(150, 56)), isTrue);
      // The reflex corner is mitred to (95, 55): the notch's vertical edge
      // moved left, its horizontal edge moved down.
      expect(outline.contains(const Offset(97, 53)), isFalse);
      expect(outline.contains(const Offset(97, 57)), isTrue);
    });

    test('rounded corners cut the mitred tip', () {
      final layout = _singleSlotLayout(
        'tri',
        const KeyShape.polygon([Offset(0.5, 0), Offset(1, 1), Offset(0, 1)]),
      );
      final sharp = resolveLayout(layout, _metrics())['tri']!;
      final rounded = resolveLayout(
        layout,
        _metrics(keyCornerRadius: 20),
      )['tri']!;

      // The apex tip belongs to the sharp outline, not the rounded one.
      expect(sharp.outlinePath.contains(const Offset(100, 12)), isTrue);
      expect(rounded.outlinePath.contains(const Offset(100, 12)), isFalse);
      expect(rounded.outlinePath.contains(const Offset(100, 40)), isTrue);
    });

    test('the inset is half the horizontal key spacing', () {
      final layout = _singleSlotLayout('l', const KeyShape.polygon(_lVertices));
      // A taller gap between rows does not widen a polygon's outline gap:
      // the horizontal spacing is the key spacing the outline follows.
      final key = resolveLayout(
        layout,
        _metrics(keyGap: const Size(12, 30)),
      )['l']!;

      expect(key.outlineInset, 6);
      expect(key.outlinePath.contains(const Offset(25, 4)), isFalse);
      expect(key.outlinePath.contains(const Offset(25, 7)), isTrue);
    });

    test('a collapse reports the slot', () {
      final layout = const KeyboardLayout(
        'tiny',
        CanvasNode(
          width: 1,
          height: 1,
          children: [
            CanvasChild(
              KeySlot(
                'tri',
                shape: KeyShape.polygon([
                  Offset(0.5, 0),
                  Offset(1, 1),
                  Offset(0, 1),
                ]),
              ),
              x: 0,
              y: 0,
              width: 0.4,
              height: 0.4,
            ),
          ],
        ),
      );
      expect(
        () => resolveLayout(
          layout,
          _metrics(width: 100, unitHeight: 100, keyGap: const Size(60, 60)),
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.toString(),
            'message',
            contains('"tri"'),
          ),
        ),
      );
    });

    test('validate rejects a polygon that intersects itself', () {
      final layout = _singleSlotLayout(
        'bowtie',
        const KeyShape.polygon([
          Offset(0, 0),
          Offset(1, 1),
          Offset(1, 0),
          Offset(0, 1),
        ]),
      );
      expect(layout.validate, throwsArgumentError);
    });

    test('validate rejects a regular polygon with a NaN rotation', () {
      final layout = _singleSlotLayout(
        'nan',
        const KeyShape.regularPolygon(sides: 6, rotation: double.nan),
      );
      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            allOf(contains('nan'), contains('rotation must be finite')),
          ),
        ),
      );
      expect(
        _singleSlotLayout(
          'inf',
          const KeyShape.regularPolygon(sides: 6, rotation: double.infinity),
        ).validate,
        throwsArgumentError,
      );
    });

    test('validate rejects vertices outside the cell and area-less ones', () {
      expect(
        _singleSlotLayout(
          'out',
          const KeyShape.polygon([Offset(0, 0), Offset(1.2, 0), Offset(0, 1)]),
        ).validate,
        throwsArgumentError,
      );
      expect(
        _singleSlotLayout(
          'flat',
          const KeyShape.polygon([
            Offset(0, 0),
            Offset(0.5, 0),
            Offset(1, 0),
            Offset(0, 1),
          ]),
        ).validate,
        returnsNormally,
      );
      expect(
        _singleSlotLayout(
          'line',
          const KeyShape.polygon([
            Offset(0, 0),
            Offset(0.5, 0.5),
            Offset(1, 1),
          ]),
        ).validate,
        throwsArgumentError,
      );
    });

    test('equal gaps on every shared edge of a triangle grid', () {
      final layout = KeyboardLayout(
        'triangles',
        Tessellations.triangles(rows: 2, columns: 4),
      );
      final geometry = resolveLayout(
        layout,
        _metrics(width: 250, unitHeight: 100),
      );

      // Slanted neighbours in a row, and base-to-base neighbours between
      // rows, all keep one key spacing.
      _expectGap(geometry['t:0:0']!, geometry['t:0:1']!, 10);
      _expectGap(geometry['t:0:1']!, geometry['t:0:2']!, 10);
      _expectGap(geometry['t:0:0']!, geometry['t:1:1']!, 10);
      _expectGap(geometry['t:0:2']!, geometry['t:1:3']!, 10);
    });

    test('equal gaps on every shared edge of a hex grid', () {
      final layout = KeyboardLayout(
        'hexagons',
        Tessellations.hexagons(rows: 2, columns: 3),
      );
      final geometry = resolveLayout(
        layout,
        _metrics(width: 350, unitHeight: 100),
      );

      // Same-row neighbours share a vertical flat; the row below is offset
      // by half a unit and shares slanted edges with both.
      _expectGap(geometry['t:0:0']!, geometry['t:0:1']!, 10);
      _expectGap(geometry['t:0:0']!, geometry['t:1:0']!, 10);
      _expectGap(geometry['t:0:1']!, geometry['t:1:0']!, 10);
      _expectGap(geometry['t:0:1']!, geometry['t:1:1']!, 10);
    });

    test('a rotated polygon keeps its inset outline', () {
      final layout = KeyboardLayout(
        'turned',
        CanvasNode.fitted([
          const CanvasChild(
            KeySlot(
              'tri',
              shape: KeyShape.polygon([
                Offset(0.5, 0),
                Offset(1, 1),
                Offset(0, 1),
              ]),
            ),
            x: 0,
            y: 0,
            width: 1,
            height: 1,
            rotation: 30,
            pivot: Offset(0.5, 0.5),
          ),
        ]),
      );
      final key = resolveLayout(layout, _metrics())['tri']!;

      expect(key.rotation, closeTo(math.pi / 6, 1e-9));
      expect(key.outlineInset, 5);
      expect(key.outlinePath.contains(key.toBody(key.center)), isTrue);
      expect(key.bounds.width, greaterThan(key.hitBounds.width));
      // A point five pixels from the top vertex along its own frame is
      // outside the inset outline, its body point too.
      final local = key.hitBounds.topLeft + const Offset(50, 3);
      expect(key.outlinePath.contains(key.toBody(local)), isFalse);
    });

    test('a floating sensor sits on the shared polygon edge and cuts both', () {
      final resolution = resolveLayoutFully(
        KeyboardLayout(
          'triangles',
          Tessellations.triangles(rows: 1, columns: 2),
          floatingSensors: const [
            FloatingSensor('stick', between: ['t:0:0', 't:0:1']),
          ],
        ),
        _metrics(width: 150, unitHeight: 100),
      );

      final sensor = resolution.sensors['stick']!;
      // The midpoint of the slanted edge the two triangles share, from
      // (50, 0) to (100, 86.6) at this scale.
      expect(sensor.bounds.center.dx, closeTo(75, 1));
      expect(sensor.bounds.center.dy, closeTo(100 * math.sqrt(3) / 4, 1));
      expect(resolution.geometry['t:0:0']!.cutouts, isNotEmpty);
      expect(resolution.geometry['t:0:1']!.cutouts, isNotEmpty);
    });
  });

  group('Tessellations', () {
    test('triangles alternate up and down, one unit at the base', () {
      final canvas = Tessellations.triangles(rows: 2, columns: 3);
      expect(canvas.width, 2);
      expect(canvas.height, closeTo(math.sqrt(3), 1e-12));
      expect(canvas.children, hasLength(6));

      final ids = [
        for (final child in canvas.children) (child.node as KeySlot).id,
      ];
      expect(ids, ['t:0:0', 't:0:1', 't:0:2', 't:1:0', 't:1:1', 't:1:2']);

      final up = (canvas.children[0].node as KeySlot).shape as PolygonKeyShape;
      final down =
          (canvas.children[1].node as KeySlot).shape as PolygonKeyShape;
      expect(up.vertices, [
        const Offset(0.5, 0),
        const Offset(1, 1),
        const Offset(0, 1),
      ]);
      expect(down.vertices, [
        const Offset(0, 0),
        const Offset(1, 0),
        const Offset(0.5, 1),
      ]);
      expect(canvas.children[0].width, 1);
      expect(canvas.children[0].height, closeTo(math.sqrt(3) / 2, 1e-12));
      expect(canvas.children[1].x, 0.5);
      expect(canvas.children[3].y, closeTo(math.sqrt(3) / 2, 1e-12));
    });

    test('hexagons pointy top offset their rows by half a unit', () {
      final canvas = Tessellations.hexagons(rows: 2, columns: 3);
      expect(canvas.width, 3.5);
      expect(
        canvas.height,
        closeTo(2 / math.sqrt(3) + math.sqrt(3) / 2, 1e-12),
      );
      expect(canvas.children[0].x, 0);
      expect(canvas.children[3].x, 0.5);
      expect(canvas.children[3].y, closeTo(math.sqrt(3) / 2, 1e-12));
      expect(canvas.children[0].width, 1);
      expect(canvas.children[0].height, closeTo(2 / math.sqrt(3), 1e-12));

      final shape =
          (canvas.children[0].node as KeySlot).shape as PolygonKeyShape;
      expect(shape.vertices, hasLength(6));
      expect(shape.vertices.first, const Offset(0.5, 0));
    });

    test('hexagons flat top offset their columns by half a unit', () {
      final canvas = Tessellations.hexagons(
        rows: 2,
        columns: 2,
        orientation: HexOrientation.flatTop,
      );
      expect(canvas.height, 2.5);
      expect(canvas.width, closeTo(2 / math.sqrt(3) + math.sqrt(3) / 2, 1e-12));
      // Reading order is still row by row.
      final ids = [
        for (final child in canvas.children) (child.node as KeySlot).id,
      ];
      expect(ids, ['t:0:0', 't:0:1', 't:1:0', 't:1:1']);
      expect(canvas.children[1].y, 0.5);
      expect(canvas.children[2].y, 1);
      expect(canvas.children[0].height, 1);
    });

    test('rhombi lean by their angle and tile', () {
      final canvas = Tessellations.rhombi(rows: 2, columns: 3);
      expect(canvas.width, closeTo(4, 1e-9));
      expect(canvas.height, closeTo(math.sqrt(3), 1e-9));

      final secondRow = canvas.children[3];
      expect(secondRow.x, closeTo(0.5, 1e-9));
      expect(secondRow.y, closeTo(math.sqrt(3) / 2, 1e-9));

      final shape =
          (canvas.children[0].node as KeySlot).shape as PolygonKeyShape;
      expect(shape.vertices[0], const Offset(0, 0));
      expect(shape.vertices[1].dx, closeTo(2 / 3, 1e-9));
      expect(shape.vertices[2], const Offset(1, 1));
      expect(shape.vertices[3].dx, closeTo(1 / 3, 1e-9));
      expect(shape.vertices[3].dy, 1);
    });

    test('rhombi at ninety degrees are squares, past it they lean left', () {
      final squares = Tessellations.rhombi(rows: 2, columns: 2, angle: 90);
      expect(squares.width, closeTo(2, 1e-9));
      expect(squares.height, closeTo(2, 1e-9));
      final shape =
          (squares.children[0].node as KeySlot).shape as PolygonKeyShape;
      expect(shape.vertices, hasLength(4));
      expect(shape.vertices[0], const Offset(0, 0));
      expect(shape.vertices[1].dx, closeTo(1, 1e-9));
      expect(shape.vertices[1].dy, closeTo(0, 1e-9));
      expect(shape.vertices[2].dx, closeTo(1, 1e-9));
      expect(shape.vertices[2].dy, closeTo(1, 1e-9));
      expect(shape.vertices[3].dx, closeTo(0, 1e-9));
      expect(shape.vertices[3].dy, closeTo(1, 1e-9));

      final leaning = Tessellations.rhombi(rows: 2, columns: 2, angle: 120);
      expect(leaning.width, closeTo(3, 1e-9));
      for (final child in leaning.children) {
        expect(child.x, greaterThanOrEqualTo(0));
        expect(child.y, greaterThanOrEqualTo(0));
      }
    });

    test('idOf names the tiles, and grids must be positive', () {
      final canvas = Tessellations.triangles(
        rows: 1,
        columns: 2,
        idOf: (row, column) => 'hex-$row-$column',
      );
      expect((canvas.children[1].node as KeySlot).id, 'hex-0-1');
      expect(
        () => Tessellations.triangles(rows: 0, columns: 1),
        throwsArgumentError,
      );
      expect(
        () => Tessellations.hexagons(rows: 1, columns: 0),
        throwsArgumentError,
      );
      expect(
        () => Tessellations.rhombi(rows: 1, columns: 1, angle: 180),
        throwsArgumentError,
      );
    });
  });
}

Path _rectOutline(Rect cell, double inset) =>
    Path()..addRect(cell.deflate(inset));
