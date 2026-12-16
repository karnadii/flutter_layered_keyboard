import 'dart:ui';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void expectInvalid(LayoutNode root, String message, {LayoutNode? pinnedRoot}) {
  expect(
    () => KeyboardLayout.validated('test', root, pinnedRoot: pinnedRoot),
    throwsA(
      isA<ArgumentError>().having(
        (error) => error.message,
        'message',
        contains(message),
      ),
    ),
    reason: message,
  );
}

KeyGroupNode freeGroup({
  String id = 'g',
  List<CanvasChild> members = const [
    CanvasChild(KeySlot('a'), x: 0, y: 0, width: 1, height: 1),
  ],
  KeyGroupOutline outline = const KeyGroupOutline.none(),
  KeyGroupTouch touch = KeyGroupTouch.independent,
  double chordAngle = 30,
  double width = 2,
  double height = 2,
}) => KeyGroupNode(
  id: id,
  width: width,
  height: height,
  outline: outline,
  touch: touch,
  chordAngle: chordAngle,
  members: members,
);

void main() {
  group('key group validation', () {
    test('a member that is not a key slot is rejected', () {
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(SensorSlot('s'), x: 0, y: 0, width: 1, height: 1),
          ],
        ),
        'members must be key slots',
      );
      expectInvalid(
        freeGroup(
          members: const [CanvasChild(Gap(), x: 0, y: 0, width: 1, height: 1)],
        ),
        'members must be key slots',
      );
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(
              RowNode([LayoutChild.flex(KeySlot('a'), 1)]),
              x: 0,
              y: 0,
              width: 1,
              height: 1,
            ),
          ],
        ),
        'members must be key slots',
      );
    });

    test('a group nested in a group is rejected', () {
      expectInvalid(
        freeGroup(
          members: [
            CanvasChild(
              freeGroup(id: 'inner'),
              x: 0,
              y: 0,
              width: 1,
              height: 1,
            ),
          ],
        ),
        'cannot contain another key group',
      );
    });

    test('a member outside the frame is rejected, turned or not', () {
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(KeySlot('a'), x: 1.5, y: 0, width: 1, height: 1),
          ],
        ),
        'outside the 2.0 x 2.0 group frame',
      );
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(KeySlot('a'), x: -0.5, y: 0, width: 1, height: 1),
          ],
        ),
        'outside the 2.0 x 2.0 group frame',
      );
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(
              KeySlot('a'),
              x: 0,
              y: 0,
              width: 1,
              height: 1,
              rotation: 45,
            ),
          ],
          height: 1,
          width: 1,
        ),
        'outside the 1.0 x 1.0 group frame',
      );
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(KeySlot('a'), x: 0, y: 0, width: 0, height: 1),
          ],
        ),
        'Placed child width and height must be finite and positive',
      );
    });

    test('duplicate ids are rejected, group ids included', () {
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(KeySlot('a'), x: 0, y: 0, width: 1, height: 1),
            CanvasChild(KeySlot('a'), x: 1, y: 0, width: 1, height: 1),
          ],
        ),
        'Duplicate key id "a"',
      );
      expectInvalid(
        freeGroup(
          members: const [
            CanvasChild(KeySlot('g'), x: 0, y: 0, width: 1, height: 1),
          ],
        ),
        'Key id "g" is also a key group id',
      );
      expectInvalid(
        RowNode([
          const LayoutChild.flex(KeySlot('g'), 1),
          LayoutChild.flex(freeGroup(id: 'g'), 1),
        ]),
        'Key group id "g" is also a key id',
      );
      expectInvalid(
        RowNode([
          LayoutChild.flex(freeGroup(id: 'g'), 1),
          const LayoutChild.flex(KeySlot('g'), 1),
        ]),
        'Key id "g" is also a key group id',
      );
      expectInvalid(
        RowNode([
          LayoutChild.flex(freeGroup(id: 'g'), 1),
          LayoutChild.flex(freeGroup(id: 'g'), 1),
        ]),
        'Duplicate key group id "g"',
      );
      expectInvalid(
        RowNode([
          LayoutChild.flex(freeGroup(id: 'g'), 1),
          const LayoutChild.flex(SensorSlot('g'), 1),
        ]),
        'Sensor id "g" is also a key group id',
      );
      expectInvalid(
        RowNode([
          const LayoutChild.flex(SensorSlot('s'), 1),
          LayoutChild.flex(freeGroup(id: 's'), 1),
        ]),
        'Key group id "s" is also a sensor id',
      );
    });

    test('a floating sensor id may not be a group id', () {
      expect(
        () => KeyboardLayout.validated(
          'test',
          freeGroup(id: 'g'),
          floatingSensors: const [
            FloatingSensor('g', between: ['a'], size: 0.5),
          ],
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('also a key group id'),
          ),
        ),
      );
    });

    test('a group without a positive frame or members is rejected', () {
      expectInvalid(freeGroup(width: 0), 'width and height must be finite');
      expectInvalid(freeGroup(height: -1), 'width and height must be finite');
      expectInvalid(freeGroup(members: const []), 'needs at least one member');
    });

    test('a negative outline padding is rejected', () {
      expectInvalid(
        freeGroup(
          outline: const KeyGroupOutline.plate(
            KeyShape.ellipse(),
            padding: -0.5,
          ),
        ),
        'outline padding must be finite and not negative',
      );
      expectInvalid(
        freeGroup(outline: const KeyGroupOutline.hull(padding: -1)),
        'outline padding must be finite and not negative',
      );
      expectInvalid(
        freeGroup(outline: const KeyGroupOutline.union(padding: -1)),
        'outline padding must be finite and not negative',
      );
    });

    test('a plate polygon is validated like a slot polygon', () {
      expectInvalid(
        freeGroup(
          outline: const KeyGroupOutline.plate(
            KeyShape.polygon([
              Offset(0, 0),
              Offset(1, 1),
              Offset(1, 0),
              Offset(0, 1),
            ]),
          ),
        ),
        'Slot "g": a polygon needs some area',
      );
      expectInvalid(
        freeGroup(
          outline: const KeyGroupOutline.plate(
            KeyShape.regularPolygon(sides: 6, rotation: double.nan),
          ),
        ),
        'rotation must be finite',
      );
    });

    test('roll and chord are supported on a free-form group', () {
      expect(
        () => KeyboardLayout.validated(
          'test',
          freeGroup(touch: KeyGroupTouch.roll),
        ),
        returnsNormally,
      );
      expect(
        () => KeyboardLayout.validated(
          'test',
          freeGroup(touch: KeyGroupTouch.chord),
        ),
        returnsNormally,
      );
    });

    test('a chord angle out of range is rejected', () {
      // A partitioned four-way group: neighbour gap 90, so the band may
      // be at most 45 degrees wide.
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b', 'c', 'd'],
          touch: KeyGroupTouch.chord,
          chordAngle: 46,
        ),
        'chord angle must be from 0 to half the narrowest gap',
      );
      expect(
        () => KeyboardLayout.validated(
          'test',
          const KeyGroupNode.partitioned(
            id: 'p',
            sectorIds: ['a', 'b', 'c', 'd'],
            touch: KeyGroupTouch.chord,
            chordAngle: 45,
          ),
        ),
        returnsNormally,
      );
      // Eight sectors: gap 45, so at most 22.5.
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
          touch: KeyGroupTouch.chord,
          chordAngle: 23,
        ),
        'chord angle must be from 0 to half the narrowest gap',
      );
      expectInvalid(
        freeGroup(touch: KeyGroupTouch.chord, chordAngle: -1),
        'chord angle must be finite and not negative',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b'],
          touch: KeyGroupTouch.roll,
          chordAngle: double.nan,
        ),
        'chord angle must be finite and not negative',
      );
    });

    test('a free-form chord angle follows the neighbour gaps', () {
      // Four arms of a cross: centres 90 degrees apart, so 46 is too wide.
      KeyGroupNode cross(double chordAngle) => KeyGroupNode(
        id: 'arrows',
        width: 3,
        height: 3,
        touch: KeyGroupTouch.chord,
        chordAngle: chordAngle,
        members: const [
          CanvasChild(KeySlot('up'), x: 1, y: 0, width: 1, height: 1),
          CanvasChild(KeySlot('right'), x: 2, y: 1, width: 1, height: 1),
          CanvasChild(KeySlot('down'), x: 1, y: 2, width: 1, height: 1),
          CanvasChild(KeySlot('left'), x: 0, y: 1, width: 1, height: 1),
        ],
      );
      expectInvalid(cross(46), 'chord angle must be from 0 to half');
      expect(
        () => KeyboardLayout.validated('test', cross(45)),
        returnsNormally,
      );
      // Two members opposite each other: gaps of 180, so a band of 90
      // still fits, and presses the two together at the sides.
      KeyGroupNode pair(double chordAngle) => KeyGroupNode(
        id: 'pair',
        width: 3,
        height: 1,
        touch: KeyGroupTouch.chord,
        chordAngle: chordAngle,
        members: const [
          CanvasChild(KeySlot('left'), x: 0, y: 0, width: 1, height: 1),
          CanvasChild(KeySlot('right'), x: 2, y: 0, width: 1, height: 1),
        ],
      );
      expect(() => KeyboardLayout.validated('test', pair(90)), returnsNormally);
      expectInvalid(pair(91), 'chord angle must be from 0 to half');
    });

    test('a roll or chord group has at most one centre member', () {
      KeyGroupNode twoCentres(KeyGroupTouch touch) => KeyGroupNode(
        id: 'g',
        width: 3,
        height: 3,
        touch: touch,
        members: const [
          CanvasChild(KeySlot('a'), x: 1, y: 1, width: 1, height: 1),
          CanvasChild(KeySlot('b'), x: 1.25, y: 1.25, width: 0.5, height: 0.5),
        ],
      );
      expectInvalid(twoCentres(KeyGroupTouch.roll), 'more than one centre');
      expectInvalid(twoCentres(KeyGroupTouch.chord), 'more than one centre');
      // Independent groups do not care: nothing resolves by radius.
      expect(
        () => KeyboardLayout.validated(
          'test',
          twoCentres(KeyGroupTouch.independent),
        ),
        returnsNormally,
      );
    });

    test('partitioned groups check sectors, centre and touch', () {
      expectInvalid(
        const KeyGroupNode.partitioned(id: 'p', sectorIds: ['only']),
        'needs at least two sectors',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(id: 'p', sectorIds: []),
        'needs at least two sectors',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b'],
          centerRadius: -0.1,
        ),
        'centre radius must be from 0 to 0.8',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b'],
          centerRadius: 0.9,
        ),
        'centre radius must be from 0 to 0.8',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b'],
          touch: KeyGroupTouch.independent,
        ),
        'touch must be roll or chord, not independent',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b'],
          startAngle: double.nan,
        ),
        'start angle must be finite',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(id: 'p', sectorIds: ['p', 'b']),
        'Key id "p" is also a key group id',
      );
      expectInvalid(
        const KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b'],
          centerId: 'a',
        ),
        'Duplicate key id "a"',
      );
    });

    test('roll and chord partitioned groups validate', () {
      expect(
        () => KeyboardLayout.validated(
          'test',
          const KeyGroupNode.partitioned(
            id: 'p',
            sectorIds: ['a', 'b', 'c'],
            touch: KeyGroupTouch.roll,
          ),
        ),
        returnsNormally,
      );
      expect(
        () => KeyboardLayout.validated(
          'test',
          const KeyGroupNode.partitioned(
            id: 'p',
            sectorIds: ['a', 'b', 'c'],
            touch: KeyGroupTouch.chord,
          ),
        ),
        returnsNormally,
      );
      expect(
        () => KeyboardLayout.validated('test', freeGroup()),
        returnsNormally,
      );
    });

    test('KeyGroups.invertedT validates with roll and chord touch', () {
      expect(
        () => KeyboardLayout.validated(
          'test',
          KeyGroups.invertedT(id: 'arrows', touch: KeyGroupTouch.roll),
        ),
        returnsNormally,
      );
      expect(
        () => KeyboardLayout.validated(
          'test',
          KeyGroups.invertedT(id: 'arrows', touch: KeyGroupTouch.chord),
        ),
        returnsNormally,
      );
    });

    test('coincident member angles reject positive chordAngle', () {
      KeyGroupNode coincident(double chordAngle) => KeyGroupNode(
        id: 'g',
        width: 3,
        height: 3,
        touch: KeyGroupTouch.chord,
        chordAngle: chordAngle,
        members: const [
          CanvasChild(KeySlot('top1'), x: 1, y: 0, width: 1, height: 0.4),
          CanvasChild(KeySlot('top2'), x: 1, y: 0.5, width: 1, height: 0.4),
          CanvasChild(KeySlot('bot'), x: 1, y: 2, width: 1, height: 1),
        ],
      );
      expectInvalid(coincident(1), 'chord angle must be from 0 to half');
      expect(
        () => KeyboardLayout.validated('test', coincident(0)),
        returnsNormally,
      );
    });

    test('free-form roll or chord validates member nodes and bounds before '
        'geometry checks', () {
      expectInvalid(
        freeGroup(
          touch: KeyGroupTouch.chord,
          members: const [
            CanvasChild(KeySlot('a'), x: double.nan, y: 0, width: 1, height: 1),
            CanvasChild(KeySlot('b'), x: 1, y: 0, width: 1, height: 1),
          ],
        ),
        'outside the 2.0 x 2.0 group frame',
      );
      expectInvalid(
        freeGroup(
          touch: KeyGroupTouch.roll,
          members: const [
            CanvasChild(SensorSlot('s'), x: 0, y: 0, width: 1, height: 1),
          ],
        ),
        'members must be key slots',
      );
    });

    test('a slice that collapses at the spacing is reported on resolve', () {
      final layout = const KeyboardLayout(
        'test',
        KeyGroupNode.partitioned(
          id: 'p',
          sectorIds: ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
        ),
      );
      expect(
        () => resolveLayoutFully(
          layout,
          const LayoutMetrics(
            width: 100,
            unitHeight: 100,
            keyGap: Size(60, 60),
          ),
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('collapses'),
          ),
        ),
      );
    });

    test('a centre member with no centre radius collapses on resolve', () {
      final layout = const KeyboardLayout(
        'test',
        KeyGroupNode.partitioned(id: 'p', sectorIds: ['a', 'b'], centerId: 'c'),
      );
      expect(
        () => resolveLayoutFully(
          layout,
          const LayoutMetrics(width: 100, unitHeight: 100),
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('collapses'),
          ),
        ),
      );
    });
  });
}
