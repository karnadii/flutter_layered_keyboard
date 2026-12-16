import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/key_cutout.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutResolution _resolve(
  LayoutNode root, {
  double width = 1000,
  double unitHeight = 100,
  double? height,
  double? bodyUnits,
  Size keyGap = Size.zero,
  List<FloatingSensor> floatingSensors = const [],
}) => resolveLayoutFully(
  KeyboardLayout('test', root, floatingSensors: floatingSensors),
  LayoutMetrics(
    width: width,
    unitHeight: unitHeight,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
  ),
);

Offset _point(double x, double y) => Offset(x, y);

void _expectPoint(Offset actual, double x, double y, {double epsilon = 0.1}) {
  expect(actual.dx, closeTo(x, epsilon), reason: 'x of $actual');
  expect(actual.dy, closeTo(y, epsilon), reason: 'y of $actual');
}

void main() {
  group('rotated canvas children', () {
    // A 10 by 10 canvas in a 1000 by 1000 slot: one unit is 100 pixels.
    const cluster = CanvasNode(
      width: 10,
      height: 10,
      children: [
        CanvasChild(
          KeySlot('a'),
          x: 4,
          y: 2,
          width: 1,
          height: 1,
          rotation: 25,
          pivot: Offset(4, 2),
        ),
        CanvasChild(
          KeySlot('b'),
          x: 5,
          y: 2,
          width: 1,
          height: 1,
          rotation: 25,
          pivot: Offset(4, 2),
        ),
      ],
    );

    test('bakes the pivot into the centre and turns about it', () {
      final geometry = _resolve(cluster, bodyUnits: 10).geometry;
      final a = geometry['a']!;

      expect(a.rotation, closeTo(25 * math.pi / 180, 1e-9));
      // Centre (4.5, 2.5) turned about (4, 2) by 25 degrees, in pixels.
      _expectPoint(a.center, 424.19, 266.45);
      // The unrotated frame is centred there, at the key's own size.
      expect(a.hitBounds.size, const Size(100, 100));
      _expectPoint(a.hitBounds.center, a.center.dx, a.center.dy);

      // A's corners after the turn, as a KLE layout's are.
      _expectPoint(a.toBody(a.hitBounds.topLeft), 400, 200);
      _expectPoint(a.toBody(a.hitBounds.topRight), 490.63, 242.26);
      _expectPoint(a.toBody(a.hitBounds.bottomRight), 448.37, 332.89);
      _expectPoint(a.toBody(a.hitBounds.bottomLeft), 357.74, 290.63);

      // B shares the pivot, so the pair turned as one cluster.
      final b = geometry['b']!;
      _expectPoint(b.toBody(b.hitBounds.topLeft), 490.63, 242.26);
      _expectPoint(
        b.center,
        424.19 + 100 * math.cos(25 * math.pi / 180),
        266.45 + 100 * math.sin(25 * math.pi / 180),
      );
    });

    test('bounds is the turned cell’s axis-aligned box', () {
      final a = _resolve(cluster, bodyUnits: 10).geometry['a']!;

      _expectPoint(a.bounds.topLeft, 357.74, 200);
      _expectPoint(a.bounds.bottomRight, 490.63, 332.89);
      expect(a.bounds.center, a.center);
      expect(a.bounds.width, closeTo(132.89, 0.1));
      expect(a.bounds.height, closeTo(132.89, 0.1));
    });

    test('toLocal and toBody are inverses about the centre', () {
      final a = _resolve(cluster, bodyUnits: 10).geometry['a']!;

      for (final point in [
        _point(0, 0),
        _point(400, 200),
        _point(123.4, 987.6),
        a.center,
      ]) {
        _expectPoint(a.toLocal(a.toBody(point)), point.dx, point.dy);
        _expectPoint(a.toBody(a.toLocal(point)), point.dx, point.dy);
      }
      expect(a.toBody(a.center), a.center);
      expect(a.toLocal(a.center), a.center);
    });

    test('an upright key is unchanged by the new getters', () {
      const upright = CanvasNode(
        width: 2,
        height: 1,
        children: [CanvasChild(KeySlot('a'), x: 0, y: 0, width: 2, height: 1)],
      );
      final a = _resolve(
        upright,
        width: 200,
        bodyUnits: 1,
        keyGap: const Size(10, 10),
      ).geometry['a']!;

      expect(a.rotation, 0);
      expect(a.isLabelUpright, isFalse);
      expect(a.bounds, a.hitBounds);
      expect(a.center, a.hitBounds.center);
      expect(a.toBody(_point(3, 4)), _point(3, 4));
      expect(a.toLocal(_point(3, 4)), _point(3, 4));
      expect(a.outlinePath.getBounds(), a.keycap);
    });

    test('the outline path turns with the key', () {
      final a = _resolve(cluster, bodyUnits: 10).geometry['a']!;
      final outline = a.outlinePath;

      expect(outline.contains(a.center), isTrue);
      // A point just inside the turned top-right corner.
      expect(outline.contains(_point(470, 250)), isTrue);
      // The unrotated frame's top-left corner is outside the turn.
      expect(outline.contains(a.hitBounds.topLeft), isFalse);
      final outlineBounds = outline.getBounds();
      expect(outlineBounds.left, closeTo(a.bounds.left, 0.1));
      expect(outlineBounds.top, closeTo(a.bounds.top, 0.1));
      expect(outlineBounds.right, closeTo(a.bounds.right, 0.1));
      expect(outlineBounds.bottom, closeTo(a.bounds.bottom, 0.1));
    });

    test('a turned container turns the keys inside it', () {
      const turned = CanvasNode(
        width: 3,
        height: 3,
        children: [
          CanvasChild(
            RowNode([
              LayoutChild.flex(KeySlot('a'), 1),
              LayoutChild.flex(KeySlot('b'), 1),
            ]),
            x: 0.5,
            y: 1,
            width: 2,
            height: 1,
            rotation: 90,
          ),
        ],
      );
      final geometry = _resolve(turned, width: 300, bodyUnits: 3).geometry;

      expect(geometry['a']!.rotation, closeTo(math.pi / 2, 1e-9));
      expect(geometry['b']!.rotation, closeTo(math.pi / 2, 1e-9));
      // The row's centre is its canvas centre (150, 150); a was left of
      // it, now above.
      _expectPoint(geometry['a']!.center, 150, 100);
      _expectPoint(geometry['b']!.center, 150, 200);
      expect(geometry['a']!.hitBounds.size, const Size(100, 100));
    });

    test('focus follows the turned centres, not the list order', () {
      const fan = CanvasNode(
        width: 3,
        height: 4,
        children: [
          CanvasChild(
            KeySlot('c'),
            x: 2,
            y: 0,
            width: 1,
            height: 1,
            rotation: 90,
            pivot: Offset(0, 1),
          ),
          CanvasChild(
            KeySlot('b'),
            x: 1,
            y: 0,
            width: 1,
            height: 1,
            rotation: 90,
            pivot: Offset(0, 1),
          ),
          CanvasChild(
            KeySlot('a'),
            x: 0,
            y: 0,
            width: 1,
            height: 1,
            rotation: 90,
            pivot: Offset(0, 1),
          ),
        ],
      );
      final geometry = _resolve(fan, width: 300, bodyUnits: 4).geometry;

      // Turned about (0, 1), the row becomes a column a above b above c.
      _expectPoint(geometry['a']!.center, 50, 150);
      _expectPoint(geometry['b']!.center, 50, 250);
      _expectPoint(geometry['c']!.center, 50, 350);
      expect(geometry['a']!.focusOrder, 0);
      expect(geometry['b']!.focusOrder, 1);
      expect(geometry['c']!.focusOrder, 2);
      expect(geometry['c']!.paintOrder, 0, reason: 'stacking keeps list order');
    });

    test('a sensor slot turns with its child', () {
      const turned = CanvasNode(
        width: 3,
        height: 3,
        children: [
          CanvasChild(
            SensorSlot('stick'),
            x: 1,
            y: 1,
            width: 2,
            height: 1,
            rotation: 90,
          ),
        ],
      );
      final sensor = _resolve(
        turned,
        width: 300,
        bodyUnits: 3,
      ).sensors['stick']!;

      expect(sensor.rotation, closeTo(math.pi / 2, 1e-9));
      _expectPoint(sensor.center, 200, 150);
      // The slot is 200 by 100 turned: its bounds swap.
      expect(sensor.rotatedBounds.size, const Size(100, 200));
      expect(sensor.rotatedBounds.center, sensor.center);
      // A point in the turned top arm is inside; the unrotated frame's
      // top-left corner is not.
      expect(sensor.contains(_point(200, 60)), isTrue);
      expect(sensor.contains(sensor.bounds.topLeft), isFalse);
      _expectPoint(sensor.toBody(sensor.bounds.topLeft), 250, 50);
      _expectPoint(sensor.toLocal(_point(250, 50)), 100, 100);
    });

    test('compares by value, rotation included', () {
      const one = CanvasChild(
        KeySlot('a'),
        x: 0,
        y: 0,
        width: 1,
        height: 1,
        rotation: 30,
        pivot: Offset(0, 0),
        isLabelUpright: true,
      );
      const same = CanvasChild(
        KeySlot('a'),
        x: 0,
        y: 0,
        width: 1,
        height: 1,
        rotation: 30,
        pivot: Offset(0, 0),
        isLabelUpright: true,
      );
      const other = CanvasChild(
        KeySlot('a'),
        x: 0,
        y: 0,
        width: 1,
        height: 1,
        rotation: 31,
        pivot: Offset(0, 0),
        isLabelUpright: true,
      );

      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(other));
      expect(one.isLabelUpright, isTrue);
    });
  });

  group('CanvasNode.fitted', () {
    test('fits rotated bounds and moves children by the padding', () {
      final fitted = CanvasNode.fitted(const [
        CanvasChild(
          KeySlot('a'),
          x: 0,
          y: 0,
          width: 2,
          height: 1,
          rotation: 90,
        ),
        CanvasChild(
          KeySlot('b'),
          x: 3,
          y: 0,
          width: 1,
          height: 1,
          rotation: 90,
          pivot: Offset(3, 0),
        ),
      ], padding: 0.25);

      // a's turned bounds are (0.5, -0.5) to (1.5, 1.5); b's are (2, 0)
      // to (3, 1) after its pivot moves its centre to (2.5, 0.5).
      expect(fitted.width, closeTo(3, 1e-9));
      expect(fitted.height, closeTo(2.5, 1e-9));
      final a = fitted.children[0];
      final b = fitted.children[1];
      expect(a.x, closeTo(-0.25, 1e-9));
      expect(a.y, closeTo(0.75, 1e-9));
      expect(a.pivot, isNull);
      expect(b.x, closeTo(2.75, 1e-9));
      expect(b.y, closeTo(0.75, 1e-9));
      _expectPoint(b.pivot!, 2.75, 0.75, epsilon: 1e-9);
      expect(
        KeyboardLayout('fitted', fitted).validate,
        returnsNormally,
        reason: 'the fitted canvas holds its turned children',
      );
    });

    test('fits upright children as a plain bounding box', () {
      final fitted = CanvasNode.fitted(const [
        CanvasChild(KeySlot('a'), x: 2, y: 3, width: 1, height: 1),
        CanvasChild(KeySlot('b'), x: 3, y: 3, width: 1, height: 1),
      ], padding: 0.5);

      expect(fitted.width, 3);
      expect(fitted.height, 2);
      expect(fitted.children[0].x, 0.5);
      expect(fitted.children[0].y, 0.5);
      expect(fitted.children[1].x, 1.5);
      expect(fitted.children[1].y, 0.5);
      expect(fitted.fit, CanvasFit.contain);
    });
  });

  group('rotated validation', () {
    void expectInvalid(LayoutNode root) {
      expect(() => KeyboardLayout('bad', root).validate(), throwsArgumentError);
    }

    test('rejects a turned child whose bounds pass the canvas', () {
      expectInvalid(
        const CanvasNode(
          width: 2,
          height: 2,
          children: [
            CanvasChild(
              KeySlot('a'),
              x: 0,
              y: 0,
              width: 1,
              height: 1,
              rotation: 45,
              pivot: Offset(0, 0),
            ),
          ],
        ),
      );
    });

    test('accepts a child that starts outside but turns inside', () {
      // Centre (0.3, 0.9) turned 90 degrees about (0.3, 1.4) lands at
      // (0.8, 0.9): inside, though x starts negative.
      const layout = KeyboardLayout(
        'ok',
        CanvasNode(
          width: 2,
          height: 2,
          children: [
            CanvasChild(
              KeySlot('a'),
              x: -0.2,
              y: 0.4,
              width: 1,
              height: 1,
              rotation: 90,
              pivot: Offset(0.3, 1.4),
            ),
          ],
        ),
      );

      expect(layout.validate, returnsNormally);
    });

    test('rejects a non-finite rotation or pivot', () {
      for (final child in [
        const CanvasChild(
          KeySlot('a'),
          x: 0,
          y: 0,
          width: 1,
          height: 1,
          rotation: double.nan,
        ),
        const CanvasChild(
          KeySlot('a'),
          x: 0,
          y: 0,
          width: 1,
          height: 1,
          rotation: 45,
          pivot: Offset(double.infinity, 0),
        ),
      ]) {
        expectInvalid(CanvasNode(width: 2, height: 2, children: [child]));
      }
    });
  });

  group('floating sensor over turned keys', () {
    // Four keys turned 25 degrees about the corner they share.
    const keys = CanvasNode(
      width: 4,
      height: 4,
      children: [
        CanvasChild(
          KeySlot('a'),
          x: 1,
          y: 1,
          width: 1,
          height: 1,
          rotation: 25,
          pivot: Offset(2, 2),
        ),
        CanvasChild(
          KeySlot('b'),
          x: 2,
          y: 1,
          width: 1,
          height: 1,
          rotation: 25,
          pivot: Offset(2, 2),
        ),
        CanvasChild(
          KeySlot('c'),
          x: 1,
          y: 2,
          width: 1,
          height: 1,
          rotation: 25,
          pivot: Offset(2, 2),
        ),
        CanvasChild(
          KeySlot('d'),
          x: 2,
          y: 2,
          width: 1,
          height: 1,
          rotation: 25,
          pivot: Offset(2, 2),
        ),
      ],
    );

    LayoutResolution resolve() => _resolve(
      keys,
      width: 400,
      bodyUnits: 4,
      keyGap: const Size(10, 10),
      floatingSensors: const [
        FloatingSensor('stick', between: ['a', 'b', 'c', 'd']),
      ],
    );

    test('sits on the shared corner and cuts all four keycaps', () {
      final resolution = resolve();

      // The shared corner is the pivot (2, 2) units, and stays through
      // the turn: 200 pixels in a 400 by 400 slot.
      final sensor = resolution.sensors['stick']!;
      _expectPoint(sensor.bounds.center, 200, 200, epsilon: 1);
      expect(sensor.bounds.width, closeTo(55, 1));

      for (final id in ['a', 'b', 'c', 'd']) {
        final key = resolution.geometry[id]!;
        expect(key.cutouts, hasLength(1), reason: 'key $id is cut');
        expect(key.cutouts.single.center, sensor.bounds.center);
        expect(key.cutouts.single.radius, closeTo(37.5, 0.1));
      }
    });

    test('the cut takes the bite out of the turned outline', () {
      final resolution = resolve();
      final a = resolution.geometry['a']!;
      final centre = resolution.sensors['stick']!.bounds.center;
      // A point just inside a, towards its centre from the shared corner.
      final inside = centre + (a.center - centre) * 0.2;

      expect(a.outlinePath.contains(inside), isTrue);
      final cut = cutKeycap(a.outlinePath, a.keycap, a.cutouts);
      expect(
        cut.contains(inside),
        isFalse,
        reason: 'the sensor’s outline is taken out in body coordinates',
      );
      // The touch area is untouched: the point is still in a in its frame.
      expect(a.hitBounds.contains(a.toLocal(inside)), isTrue);
    });
  });
}
