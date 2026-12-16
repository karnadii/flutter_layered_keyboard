import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

LayoutResolution _resolve(
  LayoutNode root, {
  double width = 300,
  double unitHeight = 50,
  double? height,
  Size keyGap = const Size(10, 10),
  double keyCornerRadius = 6,
}) => resolveLayoutFully(
  KeyboardLayout('test', root),
  LayoutMetrics(
    width: width,
    unitHeight: unitHeight,
    height: height,
    keyGap: keyGap,
    keyCornerRadius: keyCornerRadius,
  ),
);

KeyGroupNode _crossArms({
  KeyGroupOutline outline = const KeyGroupOutline.union(padding: 0.08),
}) => KeyGroupNode(
  id: 'arrows',
  width: 3,
  height: 3,
  outline: outline,
  members: const [
    CanvasChild(KeySlot('up'), x: 1, y: 0, width: 1, height: 1),
    CanvasChild(KeySlot('right'), x: 2, y: 1, width: 1, height: 1),
    CanvasChild(KeySlot('down'), x: 1, y: 2, width: 1, height: 1),
    CanvasChild(KeySlot('left'), x: 0, y: 1, width: 1, height: 1),
  ],
);

double _distanceToPath(Path path, Offset point) {
  var best = double.infinity;
  for (final metric in path.computeMetrics()) {
    final length = metric.length;
    if (length <= 0) continue;
    final steps = (length / 0.5).ceil().clamp(16, 4000);
    Offset? previous;
    for (var step = 0; step <= steps; step++) {
      final current = metric
          .getTangentForOffset(length * step / steps)
          ?.position;
      if (current == null) continue;
      if (previous == null) {
        best = math.min(best, (point - current).distance);
      } else {
        best = math.min(best, _distanceToSegment(point, previous, current));
      }
      previous = current;
    }
  }
  return best;
}

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.distanceSquared;
  if (lengthSquared == 0) return (point - a).distance;
  final t = ((point - a).dx * ab.dx + (point - a).dy * ab.dy) / lengthSquared;
  return (point - (a + ab * t.clamp(0.0, 1.0))).distance;
}

Offset _direction(double degreesClockwiseFromUp) {
  final radians = degreesClockwiseFromUp * math.pi / 180;
  return Offset(math.sin(radians), -math.cos(radians));
}

void main() {
  group('fitting', () {
    test('a group in a wide cell fits its frame and centres it', () {
      final resolution = _resolve(
        RowNode([
          LayoutChild.flex(
            KeyGroups.diamond(
              id: 'face',
              top: 'y',
              right: 'b',
              bottom: 'a',
              left: 'x',
            ),
            1,
          ),
          const LayoutChild.flex(KeySlot('plain'), 1),
        ]),
        width: 400,
      );
      final group = resolution.groups.single;
      // The cell is 200 by 50; the one-unit frame fits at 50px, centred.
      expect(group.cell, const Rect.fromLTWH(75, 0, 50, 50));
      expect(group.memberIds, ['y', 'b', 'a', 'x']);
      expect(group.center, const Offset(100, 25));
      expect(resolution.geometry['y']!.groupId, 'face');
      expect(resolution.geometry['plain']!.groupId, isNull);
      // The top button sits at the frame's top centre.
      expect(
        resolution.geometry['y']!.hitBounds,
        const Rect.fromLTWH(91, 0, 18, 18),
      );
    });

    test('a group in a tall cell fits its frame and centres it', () {
      final resolution = _resolve(
        ColumnNode([
          LayoutChild.fixed(
            KeyGroups.diamond(
              id: 'face',
              top: 'y',
              right: 'b',
              bottom: 'a',
              left: 'x',
            ),
            4,
          ),
        ]),
        width: 400,
      );
      final group = resolution.groups.single;
      // The cell is 400 by 200; the frame fits at 200px, centred.
      expect(group.cell, const Rect.fromLTWH(100, 0, 200, 200));
      expect(group.toLocal(const Offset(200, 100)), const Offset(0.5, 0.5));
      final rightLocal = group.toLocal(resolution.geometry['b']!.center);
      expect(rightLocal.dx, closeTo(0.82, 0.01));
      expect(rightLocal.dy, closeTo(0.5, 0.01));
    });

    test('a group in a square cell fills it', () {
      final resolution = _resolve(
        _crossArms(outline: const KeyGroupOutline.none()),
        width: 150,
        unitHeight: 50,
      );
      final group = resolution.groups.single;
      expect(group.cell, const Rect.fromLTWH(0, 0, 150, 150));
      expect(group.platePath, isNull);
      expect(group.bounds, group.cell);
      expect(
        resolution.geometry['up']!.hitBounds,
        const Rect.fromLTWH(50, 0, 50, 50),
      );
    });

    test('the group is its height in units and its width wide', () {
      const group = KeyGroupNode(
        id: 'g',
        width: 2.5,
        height: 3,
        members: [CanvasChild(KeySlot('a'), x: 0, y: 0, width: 1, height: 1)],
      );
      expect(group.intrinsicUnits, 3);
      final layout = const KeyboardLayout(
        'test',
        RowNode([
          LayoutChild.flex(group, 2),
          LayoutChild.flex(KeySlot('b'), 1),
        ]),
      );
      // A flex factor reads as units wide, so the row is three wide.
      expect(layout.widthUnits, 3);
      expect(layout.heightUnits, 3);
      expect(layout.keyIds, ['a', 'b']);
    });
  });

  group('plate outlines', () {
    test('the hull of the inverted-T cuts its corners', () {
      final resolution = _resolve(
        KeyGroups.invertedT(
          id: 'arrows',
          outline: const KeyGroupOutline.hull(),
        ),
      );
      final group = resolution.groups.single;
      final plate = group.platePath!;
      // Members' keycaps grown by the default padding (0.1 units, 5px).
      expect(plate.getBounds(), const Rect.fromLTWH(75, 0, 150, 100));
      expect(plate.contains(const Offset(150, 25)), isTrue);
      // The notch between the up and left arms is outside the hull.
      expect(plate.contains(const Offset(84, 11)), isFalse);
      expect(group.bounds, plate.getBounds());
    });

    test('the union of the cross arms takes their shape', () {
      final resolution = _resolve(_crossArms());
      final group = resolution.groups.single;
      final plate = group.platePath!;
      final bounds = plate.getBounds();
      expect(bounds.left, closeTo(76, 1.5));
      expect(bounds.right, closeTo(224, 1.5));
      expect(bounds.top, closeTo(1, 1.5));
      expect(bounds.bottom, closeTo(149, 1.5));
      // Arm tips are in and the notches are out; the middle cell holds no
      // member, so it is out too, corners grown together aside.
      expect(plate.contains(const Offset(150, 20)), isTrue);
      expect(plate.contains(const Offset(200, 75)), isTrue);
      expect(plate.contains(const Offset(150, 75)), isFalse);
      expect(plate.contains(const Offset(122, 8)), isFalse);
      expect(plate.contains(const Offset(178, 8)), isFalse);
    });

    test('a plate shape is grown by its padding', () {
      final group = const KeyGroupNode(
        id: 'face',
        width: 2,
        height: 2,
        outline: KeyGroupOutline.plate(KeyShape.ellipse(), padding: 0.25),
        members: [
          CanvasChild(KeySlot('a'), x: 0.5, y: 0.5, width: 1, height: 1),
        ],
      );
      final resolution = _resolve(group, width: 200);
      final plate = resolution.groups.single.platePath!;
      // The 100px frame grown by 0.25 units (12.5px) on every side.
      expect(plate.getBounds(), const Rect.fromLTWH(37.5, -12.5, 125, 125));
    });

    test('the theme default padding grows a hull', () {
      final resolution = resolveLayoutFully(
        KeyboardLayout(
          'test',
          KeyGroups.invertedT(
            id: 'arrows',
            outline: const KeyGroupOutline.hull(),
          ),
        ),
        const LayoutMetrics(
          width: 300,
          unitHeight: 50,
          keyGap: Size(10, 10),
          groupDefaultPadding: 0.2,
        ),
      );
      final bounds = resolution.groups.single.platePath!.getBounds();
      // 0.2 units is 10px: wider than the 0.1 default's 5px growth.
      expect(bounds.width, closeTo(160, 1.5));
    });
  });

  group('partitioned slices', () {
    test('four sectors of a circle are quarter slices', () {
      final resolution = _resolve(
        const KeyGroupNode.partitioned(
          id: 'hat',
          sectorIds: ['up', 'right', 'down', 'left'],
        ),
        width: 200,
        unitHeight: 100,
      );
      final group = resolution.groups.single;
      expect(group.cell, const Rect.fromLTWH(50, 0, 100, 100));
      expect(group.memberIds, ['up', 'right', 'down', 'left']);
      final up = resolution.geometry['up']!;
      // The up slice's box: the top half, its widest at the centre's
      // height on the boundary rays.
      expect(up.hitBounds.left, closeTo(50 + 50 - 35.36, 0.5));
      expect(up.hitBounds.right, closeTo(50 + 50 + 35.36, 0.5));
      expect(up.hitBounds.top, closeTo(0, 0.5));
      expect(up.hitBounds.bottom, 50);
      expect(up.shape, isA<CustomKeyShape>());
      expect(up.groupId, 'hat');
      expect(up.outlinePath.contains(const Offset(100, 10)), isTrue);
      expect(
        resolution.geometry['right']!.outlinePath.contains(
          const Offset(100, 10),
        ),
        isFalse,
      );
      expect(
        resolution.geometry['right']!.outlinePath.contains(
          const Offset(140, 50),
        ),
        isTrue,
      );
    });

    test('eight sectors with a centre button leave a disc', () {
      final resolution = _resolve(
        const KeyGroupNode.partitioned(
          id: 'hat',
          startAngle: -22.5,
          centerRadius: 0.3,
          centerId: 'press',
          sectorIds: ['n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw'],
          touch: KeyGroupTouch.roll,
        ),
        width: 200,
        unitHeight: 100,
      );
      final group = resolution.groups.single;
      expect(group.memberIds, [
        'n',
        'ne',
        'e',
        'se',
        's',
        'sw',
        'w',
        'nw',
        'press',
      ]);
      final press = resolution.geometry['press']!;
      // The disc is 0.3 of the 50px inscribed radius, each way.
      expect(press.hitBounds, const Rect.fromLTWH(85, 35, 30, 30));
      expect(press.center, const Offset(100, 50));
      expect(press.outlinePath.contains(const Offset(100, 50)), isTrue);
      // The north slice reaches from the disc to the rim.
      final north = resolution.geometry['n']!.outlinePath;
      expect(north.contains(const Offset(100, 15)), isTrue);
      expect(north.contains(const Offset(100, 40)), isFalse);
    });

    test('sectors of a cross polygon stay inside the cross', () {
      final resolution = _resolve(
        KeyGroups.cross(id: 'x'),
        width: 100,
        unitHeight: 100,
      );
      final group = resolution.groups.single;
      final plate = group.platePath!;
      expect(plate.getBounds(), const Rect.fromLTWH(0, 0, 100, 100));
      // Arm tips are in, notches out.
      expect(plate.contains(const Offset(50, 4)), isTrue);
      expect(plate.contains(const Offset(10, 10)), isFalse);
      final up = resolution.geometry['x.up']!.outlinePath;
      expect(up.contains(const Offset(50, 12)), isTrue);
      // The up slice does not reach into the top-right notch.
      expect(up.contains(const Offset(84, 16)), isFalse);
    });

    test('neighbouring slices keep exactly one spacing between them', () {
      for (final (sectors, startAngle) in [(4, -45.0), (8, -22.5)]) {
        final resolution = _resolve(
          KeyGroupNode.partitioned(
            id: 'hat',
            startAngle: startAngle,
            centerRadius: 0.2,
            centerId: 'press',
            sectorIds: [for (var i = 0; i < sectors; i++) 's$i'],
          ),
          width: 200,
          unitHeight: 100,
        );
        final group = resolution.groups.single;
        final center = group.center;
        // Midway along the first boundary ray, 35px out: half the 10px
        // gap from each neighbour's outline.
        final boundary = startAngle;
        final point = center + _direction(boundary) * 35;
        final before = resolution.geometry['s${sectors - 1}']!.outlinePath;
        final after = resolution.geometry['s0']!.outlinePath;
        final first = _distanceToPath(before, point);
        final second = _distanceToPath(after, point);
        expect(first, closeTo(5, 1), reason: '$sectors sectors, before');
        expect(second, closeTo(5, 1), reason: '$sectors sectors, after');
        expect(
          (first - second).abs(),
          lessThan(0.6),
          reason: '$sectors sectors are evenly spaced',
        );
      }
    });

    test('a dead centre hole belongs to the plate, not the slices', () {
      final resolution = _resolve(
        const KeyGroupNode.partitioned(
          id: 'hat',
          centerRadius: 0.3,
          sectorIds: ['up', 'right', 'down', 'left'],
        ),
        width: 200,
        unitHeight: 100,
      );
      final group = resolution.groups.single;
      expect(group.memberIds, ['up', 'right', 'down', 'left']);
      for (final id in group.memberIds) {
        expect(
          resolution.geometry[id]!.outlinePath.contains(group.center),
          isFalse,
          reason: id,
        );
      }
      expect(group.platePath!.contains(group.center), isTrue);
    });
  });

  group('rotation', () {
    test('member geometry inside a rotated group follows the turn', () {
      final resolution = _resolve(
        const CanvasNode(
          width: 4,
          height: 4,
          children: [
            CanvasChild(
              KeyGroupNode(
                id: 'pair',
                width: 2,
                height: 2,
                outline: KeyGroupOutline.plate(KeyShape.ellipse()),
                members: [
                  CanvasChild(
                    KeySlot('left'),
                    x: 0,
                    y: 0.5,
                    width: 1,
                    height: 1,
                  ),
                  CanvasChild(
                    KeySlot('right'),
                    x: 1,
                    y: 0.5,
                    width: 1,
                    height: 1,
                  ),
                ],
              ),
              x: 1,
              y: 1,
              width: 2,
              height: 2,
              rotation: 90,
              isLabelUpright: true,
            ),
          ],
        ),
        width: 400,
      );
      final group = resolution.groups.single;
      expect(group.center, const Offset(200, 100));
      expect(group.rotation, closeTo(math.pi / 2, 1e-9));
      final left = resolution.geometry['left']!;
      expect(left.center, const Offset(200, 75));
      expect(left.rotation, closeTo(math.pi / 2, 1e-9));
      expect(left.isLabelUpright, isTrue);
      expect(left.groupId, 'pair');
      expect(resolution.geometry['right']!.center, const Offset(200, 125));
      // Local coordinates undo the turn.
      final local = group.toLocal(left.center);
      expect(local.dx, closeTo(0.5, 1e-9));
      expect(local.dy, closeTo(1, 1e-9));
      final roundTrip = group.toLocal(group.toBody(const Offset(0.25, 1.75)));
      expect(roundTrip.dx, closeTo(0.25, 1e-9));
      expect(roundTrip.dy, closeTo(1.75, 1e-9));
      // The turned plate is still the ellipse on the group.
      expect(group.platePath!.contains(const Offset(200, 55)), isTrue);
      expect(group.platePath!.contains(const Offset(155, 100)), isTrue);
    });

    test('a turned member keeps its own turn inside the group', () {
      final resolution = _resolve(
        const KeyGroupNode(
          id: 'g',
          width: 2,
          height: 2,
          outline: KeyGroupOutline.none(),
          members: [
            CanvasChild(
              KeySlot('a'),
              x: 0.5,
              y: 0.5,
              width: 1,
              height: 1,
              rotation: 30,
              isLabelUpright: true,
            ),
          ],
        ),
        width: 200,
      );
      final a = resolution.geometry['a']!;
      expect(a.rotation, closeTo(30 * math.pi / 180, 1e-9));
      expect(a.isLabelUpright, isTrue);
      expect(a.groupId, 'g');
      // The member's centre is its placed centre, turn or not.
      expect(a.center, const Offset(100, 50));
    });
  });

  group('carried values', () {
    test('plate style, label and touch come from the node', () {
      const style = KeyStyle(color: Color(0xFF112233));
      final resolution = _resolve(
        const KeyGroupNode(
          id: 'g',
          width: 1,
          height: 1,
          semanticLabel: 'Cluster',
          plateStyle: style,
          outline: KeyGroupOutline.plate(KeyShape.ellipse()),
          members: [CanvasChild(KeySlot('a'), x: 0, y: 0, width: 1, height: 1)],
        ),
        width: 100,
        unitHeight: 100,
      );
      final group = resolution.groups.single;
      expect(group.plateStyle, style);
      expect(group.semanticLabel, 'Cluster');
    });

    test('a floating sensor cuts the plate like a keycap', () {
      final layout = KeyboardLayout(
        'test',
        KeyGroups.diamond(
          id: 'face',
          top: 'y',
          right: 'b',
          bottom: 'a',
          left: 'x',
        ),
        floatingSensors: const [
          FloatingSensor('stick', between: ['y', 'b'], size: 0.6),
        ],
      );
      final resolution = resolveLayoutFully(
        layout,
        const LayoutMetrics(width: 200, unitHeight: 100, keyGap: Size(10, 10)),
      );
      final group = resolution.groups.single;
      expect(group.cutouts, hasLength(1));
      final sharedCenter = resolution.geometry['y']!.hitBounds
          .intersect(resolution.geometry['b']!.hitBounds)
          .center;
      expect(group.platePath!.contains(sharedCenter), isFalse);
      expect(resolution.geometry['y']!.cutouts, isNotEmpty);
    });

    test('a floating sensor over a group plate cuts the plate even without '
        'hitting a member keycap', () {
      final layout = const KeyboardLayout(
        'test',
        KeyGroupNode(
          id: 'g',
          width: 3,
          height: 1,
          outline: KeyGroupOutline.plate(KeyShape.rectangle()),
          members: [
            CanvasChild(KeySlot('a'), x: 0, y: 0, width: 1, height: 1),
            CanvasChild(KeySlot('b'), x: 2, y: 0, width: 1, height: 1),
          ],
        ),
        floatingSensors: [
          FloatingSensor('mid', between: ['a', 'b'], size: 0.2),
        ],
      );
      final resolution = resolveLayoutFully(
        layout,
        const LayoutMetrics(width: 300, unitHeight: 100, keyGap: Size(4, 4)),
      );
      final group = resolution.groups.single;
      expect(resolution.geometry['a']!.cutouts, isEmpty);
      expect(resolution.geometry['b']!.cutouts, isEmpty);
      expect(group.cutouts, hasLength(1));
      expect(group.platePath!.contains(group.center), isFalse);
    });

    test('two-sector partitioned group with centre radius cuts the centre disc '
        'from both slices', () {
      final layout = const KeyboardLayout(
        'test',
        KeyGroupNode.partitioned(
          id: 'half',
          sectorIds: ['right', 'left'],
          startAngle: 0,
          centerRadius: 0.35,
          centerId: 'ok',
        ),
      );
      final resolution = resolveLayoutFully(
        layout,
        const LayoutMetrics(width: 200, unitHeight: 200, keyGap: Size(6, 6)),
      );
      final group = resolution.groups.single;
      final right = resolution.geometry['right']!;
      final left = resolution.geometry['left']!;
      final ok = resolution.geometry['ok']!;
      expect(ok.outlinePath.contains(group.center), isTrue);
      expect(right.outlinePath.contains(group.center), isFalse);
      expect(left.outlinePath.contains(group.center), isFalse);
      // Points well inside the centre disc stay clear of both slices.
      expect(
        right.outlinePath.contains(group.center + const Offset(15, 0)),
        isFalse,
      );
      expect(
        left.outlinePath.contains(group.center + const Offset(-15, 0)),
        isFalse,
      );
      // Outer halves of each slice remain intact.
      expect(
        right.outlinePath.contains(group.center + const Offset(65, 0)),
        isTrue,
      );
      expect(
        left.outlinePath.contains(group.center + const Offset(-65, 0)),
        isTrue,
      );
    });

    test('KeyGroups.invertedT resolves roll and chord touches', () {
      for (final touch in [KeyGroupTouch.roll, KeyGroupTouch.chord]) {
        final layout = KeyboardLayout(
          'test',
          KeyGroups.invertedT(id: 'arrows', touch: touch),
        );
        final resolution = resolveLayoutFully(
          layout,
          const LayoutMetrics(width: 300, unitHeight: 200),
        );
        final group = resolution.groups.single;
        expect(group.centreMemberId, isNull);
        expect(group.resolveGroupMembers(resolution.geometry['up']!.center), [
          'up',
        ]);
        expect(group.resolveGroupMembers(resolution.geometry['down']!.center), [
          'down',
        ]);
        expect(group.resolveGroupMembers(resolution.geometry['left']!.center), [
          'left',
        ]);
        expect(
          group.resolveGroupMembers(resolution.geometry['right']!.center),
          ['right'],
        );
      }
    });

    test(
      'coincident member angles do not chord on the opposite side of a group',
      () {
        final layout = const KeyboardLayout(
          'test',
          KeyGroupNode(
            id: 'g',
            width: 3,
            height: 3,
            touch: KeyGroupTouch.chord,
            chordAngle: 0,
            members: [
              CanvasChild(KeySlot('top1'), x: 1, y: 0, width: 1, height: 0.4),
              CanvasChild(KeySlot('top2'), x: 1, y: 0.5, width: 1, height: 0.4),
              CanvasChild(KeySlot('bot'), x: 1, y: 2, width: 1, height: 1),
            ],
          ),
        );
        final resolution = resolveLayoutFully(
          layout,
          const LayoutMetrics(width: 300, unitHeight: 300),
        );
        final group = resolution.groups.single;
        expect(group.resolveGroupMembers(resolution.geometry['bot']!.center), [
          'bot',
        ]);
      },
    );

    test('presets name their members as documented', () {
      expect(KeyGroups.dPad(id: 'd').memberIds, [
        'd.up',
        'd.right',
        'd.down',
        'd.left',
      ]);
      expect(KeyGroups.dPad(id: 'd', center: 'ok').memberIds, [
        'd.up',
        'd.right',
        'd.down',
        'd.left',
        'ok',
      ]);
      expect(KeyGroups.dPad(id: 'd').semanticLabel, 'D-pad');
      expect(KeyGroups.cross(id: 'd').memberIds, [
        'd.up',
        'd.right',
        'd.down',
        'd.left',
      ]);
      final diamond = KeyGroups.diamond(
        id: 'f',
        top: 'y',
        right: 'b',
        bottom: 'a',
        left: 'x',
      );
      expect(diamond.memberIds, ['y', 'b', 'a', 'x']);
      expect(diamond.width, 1);
      final inverted = KeyGroups.invertedT(id: 'arrows');
      expect(inverted.memberIds, ['up', 'left', 'down', 'right']);
      expect(inverted.width, 3);
      expect(inverted.height, 2);
    });
  });
}
