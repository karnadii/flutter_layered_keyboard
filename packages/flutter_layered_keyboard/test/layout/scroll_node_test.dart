import 'dart:ui';

import 'package:flutter/painting.dart' show Axis;
import 'package:flutter_layered_keyboard/src/layout/keyboard_layout.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_node.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = 'a';
const _b = 'b';
const _c = 'c';
const _d = 'd';

LayoutResolution _resolve(
  LayoutNode root, {
  double width = 100,
  double unitHeight = 50,
  double? height,
  double? bodyUnits,
}) => resolveLayoutFully(
  KeyboardLayout('test', root),
  LayoutMetrics(
    width: width,
    unitHeight: unitHeight,
    height: height,
    bodyUnits: bodyUnits,
  ),
);

void main() {
  group('ScrollNode', () {
    test('lays a vertical strip out top to bottom inside its viewport', () {
      final resolution = _resolve(
        const ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'ops',
              axis: Axis.vertical,
              visibleUnits: 2,
              children: [KeySlot(_a), KeySlot(_b), KeySlot(_c)],
            ),
            2,
          ),
        ]),
      );

      final strip = resolution.strips.single;
      expect(strip.id, 'ops');
      expect(strip.axis, Axis.vertical);
      expect(strip.viewport, const Rect.fromLTWH(0, 0, 100, 100));
      expect(strip.contentExtent, 150);
      expect(strip.visibleExtent, 100);
      expect(strip.canScroll, isTrue);
      expect(strip.keyIds, [_a, _b, _c]);

      expect(
        resolution.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(0, 0, 100, 50),
      );
      expect(
        resolution.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(0, 50, 100, 50),
      );
      expect(
        resolution.geometry[_c]!.hitBounds,
        const Rect.fromLTWH(0, 100, 100, 50),
        reason: 'hidden keys keep content coordinates',
      );
      expect([_a, _b, _c].map((id) => resolution.geometry[id]!.focusOrder), [
        0,
        1,
        2,
      ]);
    });

    test('lays a horizontal strip out left to right inside its viewport', () {
      final resolution = _resolve(
        const ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'symbols',
              axis: Axis.horizontal,
              visibleUnits: 2,
              children: [KeySlot(_a), KeySlot(_b), KeySlot(_c)],
            ),
            1,
          ),
        ]),
      );

      final strip = resolution.strips.single;
      expect(strip.viewport, const Rect.fromLTWH(0, 0, 100, 50));
      expect(strip.contentExtent, 150);
      expect(
        resolution.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(0, 0, 50, 50),
      );
      expect(
        resolution.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(50, 0, 50, 50),
      );
      expect(
        resolution.geometry[_c]!.hitBounds,
        const Rect.fromLTWH(100, 0, 50, 50),
      );
    });

    test('fills the slot it is given', () {
      final shorter = _resolve(
        const ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'ops',
              axis: Axis.vertical,
              visibleUnits: 4,
              children: [KeySlot(_a), KeySlot(_b)],
            ),
            1,
          ),
        ]),
        bodyUnits: 1,
      );
      expect(
        shorter.strips.single.viewport.height,
        50,
        reason: 'the slot is only one unit tall',
      );

      final wider = _resolve(
        const RowNode([
          LayoutChild.flex(
            ScrollNode(
              id: 'symbols',
              axis: Axis.horizontal,
              visibleUnits: 1,
              children: [KeySlot(_a), KeySlot(_b)],
            ),
            1,
          ),
        ]),
      );
      expect(
        wider.strips.single.viewport.width,
        100,
        reason: 'the strip fills its slot on the cross axis and the main axis',
      );
    });

    test('a horizontal strip of ten units matches a plain ten-key row', () {
      final ids = [for (var i = 0; i < 10; i++) 'k$i'];
      final strip = _resolve(
        ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'symbols',
              axis: Axis.horizontal,
              visibleUnits: 10,
              children: [for (final id in ids) KeySlot(id), const KeySlot(_d)],
            ),
            1,
          ),
        ]),
      );
      final plain = _resolve(
        ColumnNode([
          LayoutChild.fixed(
            RowNode([for (final id in ids) LayoutChild.flex(KeySlot(id), 1)]),
            1,
          ),
        ]),
      );

      for (final id in ids) {
        expect(
          strip.geometry[id]!.hitBounds.width,
          moreOrLessEquals(plain.geometry[id]!.hitBounds.width, epsilon: 1e-9),
          reason: '$id is as wide as in a plain row',
        );
      }
      expect(strip.strips.single.contentExtent, 110);
    });

    test('a vertical strip scales its keys to the slot', () {
      final taller = _resolve(
        const ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'ops',
              axis: Axis.vertical,
              visibleUnits: 2,
              children: [KeySlot(_a), KeySlot(_b), KeySlot(_c)],
            ),
            4,
          ),
        ]),
        bodyUnits: 4,
      );
      expect(
        taller.geometry[_a]!.hitBounds.height,
        100,
        reason: 'two keys share a four-unit slot',
      );
      expect(taller.geometry[_b]!.hitBounds.top, 100);

      final shorter = _resolve(
        const ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'ops',
              axis: Axis.vertical,
              visibleUnits: 2,
              children: [KeySlot(_a), KeySlot(_b)],
            ),
            1,
          ),
        ]),
        bodyUnits: 1,
      );
      expect(
        shorter.geometry[_a]!.hitBounds.height,
        25,
        reason: 'two keys share a one-unit slot',
      );
    });

    test('counts only the visible units as its intrinsic height', () {
      final layout = const KeyboardLayout(
        'tall',
        ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'ops',
              axis: Axis.vertical,
              visibleUnits: 2,
              children: [KeySlot(_a), KeySlot(_b), KeySlot(_c), KeySlot(_d)],
            ),
            2,
          ),
        ]),
      );

      expect(layout.intrinsicUnits, 2);
    });

    test('a horizontal strip is as tall as its tallest child', () {
      final layout = const KeyboardLayout(
        'symbols',
        ScrollNode(
          id: 'symbols',
          axis: Axis.horizontal,
          visibleUnits: 2,
          children: [
            KeySlot(_a),
            ColumnNode([
              LayoutChild.flex(KeySlot(_b), 1),
              LayoutChild.flex(KeySlot(_c), 1),
            ]),
          ],
        ),
      );

      expect(layout.intrinsicUnits, 2);
    });

    test('nests a strip in a strip and keeps keys with their own strip', () {
      final resolution = _resolve(
        const ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'outer',
              axis: Axis.vertical,
              visibleUnits: 2,
              children: [
                KeySlot(_a),
                ScrollNode(
                  id: 'inner',
                  axis: Axis.horizontal,
                  visibleUnits: 1,
                  children: [KeySlot(_b), KeySlot(_c)],
                ),
              ],
            ),
            2,
          ),
        ]),
      );

      final outer = resolution.strips.singleWhere(
        (strip) => strip.id == 'outer',
      );
      final inner = resolution.strips.singleWhere(
        (strip) => strip.id == 'inner',
      );
      expect(outer.parentId, isNull);
      expect(outer.keyIds, [_a]);
      expect(outer.contentExtent, 100);
      expect(inner.parentId, 'outer');
      expect(inner.keyIds, [_b, _c]);
      expect(inner.viewport, const Rect.fromLTWH(0, 50, 100, 50));
      expect(
        resolution.geometry[_c]!.hitBounds,
        const Rect.fromLTWH(100, 50, 100, 50),
        reason:
            'the inner strip is one unit wide, so its unit is the full '
            'viewport width',
      );
    });

    test('walks the keys of a strip in content order', () {
      const layout = ColumnNode([
        LayoutChild.fixed(
          ScrollNode(
            id: 'ops',
            axis: Axis.vertical,
            visibleUnits: 1,
            children: [KeySlot(_b), KeySlot(_a)],
          ),
          1,
        ),
        LayoutChild.fixed(KeySlot(_c), 1),
      ]);

      expect(walkLayout(layout).whereType<KeySlot>().map((slot) => slot.id), [
        _b,
        _a,
        _c,
      ]);
    });

    test('rejects duplicate strip ids and invalid visible units', () {
      const duplicate = ColumnNode([
        LayoutChild.fixed(
          ScrollNode(
            id: 'same',
            axis: Axis.vertical,
            visibleUnits: 1,
            children: [KeySlot(_a)],
          ),
          1,
        ),
        LayoutChild.fixed(
          ScrollNode(
            id: 'same',
            axis: Axis.horizontal,
            visibleUnits: 1,
            children: [KeySlot(_b)],
          ),
          1,
        ),
      ]);
      expect(
        () => const KeyboardLayout('dup', duplicate).validate(),
        throwsArgumentError,
      );

      for (final units in [0.0, -1.0, double.infinity, double.nan]) {
        final layout = KeyboardLayout(
          'bad',
          ColumnNode([
            LayoutChild.fixed(
              ScrollNode(
                id: 'ops',
                axis: Axis.vertical,
                visibleUnits: units,
                children: const [KeySlot(_a)],
              ),
              1,
            ),
          ]),
        );
        expect(
          layout.validate,
          throwsArgumentError,
          reason: 'visibleUnits $units',
        );
      }
    });

    test('compares by value', () {
      const one = ScrollNode(
        id: 'ops',
        axis: Axis.vertical,
        visibleUnits: 1,
        children: [KeySlot(_a)],
      );
      const same = ScrollNode(
        id: 'ops',
        axis: Axis.vertical,
        visibleUnits: 1,
        children: [KeySlot(_a)],
      );
      const other = ScrollNode(
        id: 'ops',
        axis: Axis.vertical,
        visibleUnits: 2,
        children: [KeySlot(_a)],
      );

      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(other));
    });

    test('horizontal strip measures RowNode flex children and empty ColumnNode '
        'consistently with widthUnits', () {
      const row = RowNode([
        LayoutChild.flex(KeySlot(_a), 1),
        LayoutChild.flex(KeySlot(_b), 3),
      ]);
      const emptyCol = ColumnNode([]);
      const stripLayout = KeyboardLayout(
        'strip',
        ColumnNode([
          LayoutChild.fixed(
            ScrollNode(
              id: 'ops',
              axis: Axis.horizontal,
              visibleUnits: 2,
              children: [row, emptyCol],
            ),
            1,
          ),
        ]),
      );
      expect(const KeyboardLayout('row', row).widthUnits, 4);
      expect(const KeyboardLayout('empty', emptyCol).widthUnits, 0);
      final resolution = resolveLayoutFully(
        stripLayout,
        const LayoutMetrics(width: 200, unitHeight: 50),
      );
      // 2 visible units in 200px => 100px per unit; row is 4 units (400px)
      // and emptyCol is 0 units.
      expect(resolution.strips.single.contentExtent, 400);
    });
  });
}
