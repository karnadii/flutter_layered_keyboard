import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_layered_keyboard/src/layout/key_geometry.dart';
import 'package:flutter_layered_keyboard/src/layout/keyboard_layout.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_node.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_layered_keyboard/src/models/key_id.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = KeyId('a');
const _b = KeyId('b');
const _c = KeyId('c');
const _d = KeyId('d');

Map<KeyId, KeyGeometry> _resolve(
  LayoutNode root, {
  double width = 400,
  double unitHeight = 50,
  double? height,
  double? bodyUnits,
  Size keyGap = Size.zero,
  EdgeInsets padding = EdgeInsets.zero,
}) => resolveLayout(
  KeyboardLayout('test', root),
  LayoutMetrics(
    width: width,
    unitHeight: unitHeight,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
    padding: padding,
  ),
);

void main() {
  group('resolveLayout', () {
    test('places spanning grid cells on their tracks', () {
      final geometry = _resolve(
        const GridNode(
          columns: 4,
          rows: 2,
          cells: [
            GridCell(node: KeySlot(_a), column: 0, row: 0, columnSpan: 2),
            GridCell(
              node: KeySlot(_b),
              column: 2,
              row: 0,
              columnSpan: 2,
              rowSpan: 2,
            ),
            GridCell(node: KeySlot(_c), column: 0, row: 1, columnSpan: 2),
          ],
        ),
        width: 400,
        bodyUnits: 2,
      );

      expect(geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 200, 50));
      expect(geometry[_b]!.hitBounds, const Rect.fromLTWH(200, 0, 200, 100));
      expect(geometry[_c]!.hitBounds, const Rect.fromLTWH(0, 50, 200, 50));
    });

    test('numbers grid focus in reading order, not cell order', () {
      final geometry = _resolve(
        const GridNode(
          columns: 2,
          rows: 2,
          cells: [
            GridCell(node: KeySlot(_c), column: 0, row: 1),
            GridCell(node: KeySlot(_a), column: 0, row: 0),
            GridCell(node: KeySlot(_d), column: 1, row: 1),
            GridCell(node: KeySlot(_b), column: 1, row: 0),
          ],
        ),
        bodyUnits: 2,
      );

      expect(geometry[_a]!.focusOrder, 0);
      expect(geometry[_b]!.focusOrder, 1);
      expect(geometry[_c]!.focusOrder, 2);
      expect(geometry[_d]!.focusOrder, 3);
    });

    test('nests a column inside a row', () {
      final geometry = _resolve(
        const RowNode([
          LayoutChild.flex(
            ColumnNode([
              LayoutChild.flex(KeySlot(_a), 1),
              LayoutChild.flex(KeySlot(_b), 1),
            ]),
            1,
          ),
          LayoutChild.flex(KeySlot(_c), 1),
        ]),
        width: 200,
        unitHeight: 100,
      );

      expect(geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 100, 100));
      expect(geometry[_b]!.hitBounds, const Rect.fromLTWH(0, 100, 100, 100));
      expect(geometry[_c]!.hitBounds, const Rect.fromLTWH(100, 0, 100, 200));
    });

    test('keeps the ratio of large flex weights', () {
      final geometry = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), 20),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
        width: 210,
      );

      expect(geometry[_a]!.hitBounds.width, closeTo(200, 1e-9));
      expect(geometry[_b]!.hitBounds.width, closeTo(10, 1e-9));
    });

    test('resolves very large finite flex weights', () {
      final geometry = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), 1e300),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
        width: 400,
      );

      expect(geometry[_a]!.hitBounds.width, closeTo(400, 1e-9));
      expect(geometry[_b]!.hitBounds.width, greaterThanOrEqualTo(0));
    });

    test('resolves flex weights at the top of the double range', () {
      final geometry = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), double.maxFinite),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
        width: 400,
      );

      expect(geometry[_a]!.hitBounds.width, closeTo(400, 1e-9));
      expect(geometry[_b]!.hitBounds.width, greaterThanOrEqualTo(0));
    });

    test('mixes fixed units with flex', () {
      final geometry = _resolve(
        const RowNode([
          LayoutChild.fixed(KeySlot(_a), 1),
          LayoutChild.flex(KeySlot(_b), 1),
          LayoutChild.flex(KeySlot(_c), 1),
        ]),
        width: 300,
        unitHeight: 50,
      );

      expect(geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 50, 50));
      expect(geometry[_b]!.hitBounds, const Rect.fromLTWH(50, 0, 125, 50));
      expect(geometry[_c]!.hitBounds, const Rect.fromLTWH(175, 0, 125, 50));
    });

    test('keeps rows left to right, independent of text direction', () {
      // The resolver takes no text direction, so the physical order is always
      // the child order, left to right.
      final geometry = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), 1),
          LayoutChild.flex(KeySlot(_b), 1),
          LayoutChild.flex(KeySlot(_c), 1),
        ]),
        width: 300,
      );

      expect(
        geometry[_a]!.hitBounds.left,
        lessThan(geometry[_b]!.hitBounds.left),
      );
      expect(
        geometry[_b]!.hitBounds.left,
        lessThan(geometry[_c]!.hitBounds.left),
      );
      expect(geometry[_a]!.focusOrder, 0);
      expect(geometry[_b]!.focusOrder, 1);
      expect(geometry[_c]!.focusOrder, 2);
    });

    test('handles zero and very narrow widths', () {
      final zero = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), 1),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
        width: 0,
        keyGap: const Size(20, 20),
        padding: const EdgeInsets.all(4),
      );
      expect(zero[_a]!.hitBounds.width, 0);
      expect(zero[_a]!.keycap.width, 0);
      expect(zero[_b]!.hitBounds.left, 4);

      final narrow = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), 1),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
        width: 10,
        keyGap: const Size(20, 20),
        padding: const EdgeInsets.all(4),
      );
      for (final key in [_a, _b]) {
        final geometry = narrow[key]!;
        expect(geometry.keycap.width, greaterThanOrEqualTo(0));
        expect(geometry.keycap.height, greaterThanOrEqualTo(0));
        expect(geometry.hitBounds.contains(geometry.keycap.topLeft), isTrue);
      }
    });

    test('tiles the body with hit bounds and no overlaps', () {
      const padding = EdgeInsets.symmetric(horizontal: 5);
      const gap = Size(5, 9);
      final geometry = _resolve(
        const ColumnNode([
          LayoutChild.flex(
            RowNode([
              LayoutChild.flex(KeySlot(_a), 1),
              LayoutChild.flex(KeySlot(_b), 2),
              LayoutChild.flex(KeySlot(_c), 1),
            ]),
            1,
          ),
          LayoutChild.flex(
            RowNode([
              LayoutChild.flex(KeySlot(_d), 1),
              LayoutChild.flex(Gap(), 3),
            ]),
            1,
          ),
        ]),
        width: 320,
        unitHeight: 40,
        keyGap: gap,
        padding: padding,
      );

      final rects = [
        _a,
        _b,
        _c,
        _d,
      ].map((id) => geometry[id]!.hitBounds).toList();
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse);
        }
      }

      final firstRow =
          [_a, _b, _c].map((id) => geometry[id]!.hitBounds).toList()
            ..sort((x, y) => x.left.compareTo(y.left));
      expect(firstRow.first.left, closeTo(padding.left, 1e-9));
      expect(firstRow.last.right, closeTo(320 - padding.right, 1e-9));
      for (var i = 0; i < firstRow.length - 1; i++) {
        expect(firstRow[i].right, closeTo(firstRow[i + 1].left, 1e-9));
      }

      expect(geometry[_a]!.hitBounds.top, closeTo(padding.top, 1e-9));
      expect(geometry[_d]!.hitBounds.top, closeTo(padding.top + 40, 1e-9));
    });

    test('bodyUnits fixes the height across layouts', () {
      final geometry = _resolve(
        const ColumnNode([
          LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot(_a), 1)]), 1),
          LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot(_b), 1)]), 1),
        ]),
        width: 100,
        unitHeight: 40,
        bodyUnits: 4,
      );

      expect(geometry[_a]!.hitBounds.height, 80);
      expect(geometry[_b]!.hitBounds.top, 80);
    });

    test('an explicit height sets the unit', () {
      final geometry = _resolve(
        const ColumnNode([
          LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot(_a), 1)]), 1),
          LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot(_b), 1)]), 1),
        ]),
        width: 100,
        unitHeight: 40,
        height: 200,
      );

      expect(geometry[_a]!.hitBounds.height, 100);
      expect(geometry[_b]!.hitBounds.top, 100);
    });
  });
}
