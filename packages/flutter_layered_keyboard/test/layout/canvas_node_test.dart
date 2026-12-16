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
  double width = 400,
  double unitHeight = 50,
  double? height,
  double? bodyUnits,
  Size keyGap = Size.zero,
}) => resolveLayoutFully(
  KeyboardLayout('test', root),
  LayoutMetrics(
    width: width,
    unitHeight: unitHeight,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
  ),
);

const _corners = CanvasNode(
  width: 4,
  height: 2,
  children: [
    CanvasChild(KeySlot(_a), x: 0, y: 0, width: 2, height: 1),
    CanvasChild(KeySlot(_b), x: 2, y: 1, width: 2, height: 1),
  ],
);

void main() {
  group('CanvasNode', () {
    test('stretches its units over the slot', () {
      const stretched = CanvasNode(
        width: 4,
        height: 2,
        fit: CanvasFit.stretch,
        children: [
          CanvasChild(KeySlot(_a), x: 0, y: 0, width: 2, height: 1),
          CanvasChild(KeySlot(_b), x: 2, y: 1, width: 2, height: 1),
        ],
      );

      final wide = _resolve(stretched, width: 400, bodyUnits: 2);
      expect(wide.geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 200, 50));
      expect(
        wide.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(200, 50, 200, 50),
      );

      final tall = _resolve(stretched, width: 400, height: 200, bodyUnits: 2);
      expect(tall.size, const Size(400, 200));
      expect(tall.geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 200, 100));
      expect(
        tall.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(200, 100, 200, 100),
      );
    });

    test('keeps the aspect ratio and centres by default', () {
      // 4 x 2 units in a 400 x 100 slot: one unit is 50 pixels, the content is
      // 200 wide and sits at x = 100.
      final wide = _resolve(_corners, width: 400, bodyUnits: 2);
      expect(
        wide.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(100, 0, 100, 50),
      );
      expect(
        wide.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(200, 50, 100, 50),
      );

      // 4 x 2 units in a 400 x 200 slot: one unit is 100 pixels and the content
      // fills the slot.
      final tall = _resolve(_corners, width: 400, height: 200, bodyUnits: 2);
      expect(tall.geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 200, 100));
      expect(
        tall.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(200, 100, 200, 100),
      );

      // A slot narrower than the aspect ratio centres vertically instead.
      final narrow = _resolve(_corners, width: 200, height: 200, bodyUnits: 2);
      expect(
        narrow.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(0, 50, 100, 50),
      );
    });

    test('keeps a square child square when contained', () {
      const square = CanvasNode(
        width: 2,
        height: 1,
        children: [CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1)],
      );

      final geometry = _resolve(
        square,
        width: 200,
        height: 200,
        bodyUnits: 1,
      ).geometry;
      expect(geometry[_a]!.hitBounds.width, 100);
      expect(geometry[_a]!.hitBounds.height, 100);
    });

    test('takes its height as intrinsic units', () {
      const layout = KeyboardLayout(
        'canvas',
        ColumnNode([
          LayoutChild.fixed(
            CanvasNode(
              width: 4,
              height: 3,
              children: [
                CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1),
              ],
            ),
            3,
          ),
        ]),
      );

      expect(layout.intrinsicUnits, 3);
      expect(layout.keyIds, [_a]);
    });

    test('applies the key gap inside each placed key', () {
      final geometry = _resolve(
        const CanvasNode(
          width: 1,
          height: 1,
          children: [CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1)],
        ),
        width: 100,
        height: 100,
        bodyUnits: 1,
        keyGap: const Size(10, 20),
      ).geometry;

      expect(geometry[_a]!.hitBounds, const Rect.fromLTWH(0, 0, 100, 100));
      expect(geometry[_a]!.keycap, const Rect.fromLTWH(5, 10, 90, 80));
    });

    test('numbers focus in reading order and stacks in list order', () {
      final geometry = _resolve(
        const CanvasNode(
          width: 3,
          height: 3,
          children: [
            CanvasChild(KeySlot(_a), x: 2, y: 1, width: 1, height: 1),
            CanvasChild(KeySlot(_b), x: 1, y: 0, width: 1, height: 1),
            CanvasChild(KeySlot(_c), x: 0, y: 1, width: 1, height: 1),
            CanvasChild(KeySlot(_d), x: 1, y: 2, width: 1, height: 1),
          ],
        ),
        width: 300,
        bodyUnits: 3,
      ).geometry;

      expect(geometry[_b]!.focusOrder, 0, reason: 'up is highest');
      expect(geometry[_c]!.focusOrder, 1, reason: 'then left');
      expect(geometry[_a]!.focusOrder, 2, reason: 'then right');
      expect(geometry[_d]!.focusOrder, 3, reason: 'then down');

      expect(geometry[_a]!.paintOrder, 0);
      expect(geometry[_b]!.paintOrder, 1);
      expect(geometry[_c]!.paintOrder, 2);
      expect(geometry[_d]!.paintOrder, 3);
    });

    test('nests rows, grids and strips in a placed child', () {
      final resolution = _resolve(
        const CanvasNode(
          width: 2,
          height: 1,
          children: [
            CanvasChild(
              RowNode([
                LayoutChild.flex(KeySlot(_a), 1),
                LayoutChild.flex(
                  GridNode(
                    columns: 1,
                    rows: 2,
                    cells: [
                      GridCell(node: KeySlot(_b), column: 0, row: 0),
                      GridCell(node: KeySlot(_c), column: 0, row: 1),
                    ],
                  ),
                  1,
                ),
              ]),
              x: 0,
              y: 0,
              width: 2,
              height: 1,
            ),
          ],
        ),
        width: 200,
        height: 100,
        bodyUnits: 1,
      );

      expect(
        resolution.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(0, 0, 100, 100),
      );
      expect(
        resolution.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(100, 0, 100, 50),
      );
      expect(
        resolution.geometry[_c]!.hitBounds,
        const Rect.fromLTWH(100, 50, 100, 50),
      );
      expect(resolution.geometry[_a]!.focusOrder, 0);
      expect(resolution.geometry[_b]!.focusOrder, 1);
      expect(resolution.geometry[_c]!.focusOrder, 2);
    });

    test('holds a scroll strip in a placed child', () {
      final resolution = _resolve(
        const CanvasNode(
          width: 4,
          height: 2,
          fit: CanvasFit.stretch,
          children: [
            CanvasChild(
              ScrollNode(
                id: 'ops',
                axis: Axis.vertical,
                visibleUnits: 2,
                children: [KeySlot(_a), KeySlot(_b), KeySlot(_c)],
              ),
              x: 1,
              y: 0,
              width: 2,
              height: 2,
            ),
          ],
        ),
        width: 400,
        bodyUnits: 2,
      );

      final strip = resolution.strips.single;
      expect(strip.viewport, const Rect.fromLTWH(100, 0, 200, 100));
      expect(strip.visibleExtent, 100);
      expect(strip.contentExtent, 150);
      expect(strip.keyIds, [_a, _b, _c]);
      expect(
        resolution.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(100, 0, 200, 50),
      );
      expect(
        resolution.geometry[_c]!.hitBounds,
        const Rect.fromLTWH(100, 100, 200, 50),
      );
    });

    test('resolves inside a pinned layout', () {
      const layout = KeyboardLayout(
        'pinned',
        ColumnNode([LayoutChild.flex(KeySlot(_a), 1)]),
        pinnedRoot: CanvasNode(
          width: 2,
          height: 1,
          fit: CanvasFit.stretch,
          children: [
            CanvasChild(KeySlot(_b), x: 0, y: 0, width: 1, height: 1),
            CanvasChild(KeySlot(_c), x: 1, y: 0, width: 1, height: 1),
          ],
        ),
      );
      final split = resolveLayoutSplit(
        layout,
        const LayoutMetrics(width: 200, unitHeight: 50),
      );

      expect(
        split.scrolling.geometry[_a]!.hitBounds,
        const Rect.fromLTWH(0, 0, 200, 50),
      );
      expect(
        split.pinned.geometry[_b]!.hitBounds,
        const Rect.fromLTWH(0, 0, 100, 50),
      );
      expect(
        split.pinned.geometry[_c]!.hitBounds,
        const Rect.fromLTWH(100, 0, 100, 50),
      );
    });

    test('walks its children in stacking order', () {
      const canvas = CanvasNode(
        width: 2,
        height: 1,
        children: [
          CanvasChild(KeySlot(_b), x: 1, y: 0, width: 1, height: 1),
          CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1),
        ],
      );

      expect(walkLayout(canvas).whereType<KeySlot>().map((slot) => slot.id), [
        _b,
        _a,
      ]);
    });

    test('compares by value', () {
      const one = CanvasNode(
        width: 2,
        height: 1,
        children: [CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1)],
      );
      const same = CanvasNode(
        width: 2,
        height: 1,
        children: [CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1)],
      );
      const other = CanvasNode(
        width: 2,
        height: 1,
        fit: CanvasFit.stretch,
        children: [CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1)],
      );

      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(other));
      expect(
        const CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1),
        const CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1),
      );
    });
  });

  group('CanvasNode validation', () {
    void expectInvalid(LayoutNode root, {String? reason}) {
      expect(
        () => KeyboardLayout('bad', root).validate(),
        throwsArgumentError,
        reason: reason,
      );
    }

    test('accepts children on the canvas edge', () {
      const layout = KeyboardLayout(
        'edge',
        CanvasNode(
          width: 2,
          height: 1,
          children: [
            CanvasChild(KeySlot(_a), x: 0, y: 0, width: 2, height: 1),
            CanvasChild(KeySlot(_b), x: 1, y: 0, width: 1, height: 1),
          ],
        ),
      );

      expect(layout.validate, returnsNormally);
    });

    test('accepts fractional children whose sum rounds past the edge', () {
      // 0.1 + 0.2 is 0.30000000000000004 in floating point.
      const layout = KeyboardLayout(
        'fractions',
        CanvasNode(
          width: 0.3,
          height: 0.3,
          children: [
            CanvasChild(KeySlot(_a), x: 0.1, y: 0.1, width: 0.2, height: 0.2),
          ],
        ),
      );

      expect(layout.validate, returnsNormally);
    });

    test('rejects a non-positive or non-finite canvas size', () {
      for (final size in [0.0, -1.0, double.infinity, double.nan]) {
        expectInvalid(
          CanvasNode(width: size, height: 1, children: const []),
          reason: 'width $size',
        );
        expectInvalid(
          CanvasNode(width: 1, height: size, children: const []),
          reason: 'height $size',
        );
      }
    });

    test('rejects a non-positive or non-finite child size', () {
      for (final size in [0.0, -1.0, double.infinity, double.nan]) {
        expectInvalid(
          CanvasNode(
            width: 2,
            height: 2,
            children: [
              CanvasChild(
                const KeySlot(_a),
                x: 0,
                y: 0,
                width: size,
                height: 1,
              ),
            ],
          ),
          reason: 'width $size',
        );
        expectInvalid(
          CanvasNode(
            width: 2,
            height: 2,
            children: [
              CanvasChild(
                const KeySlot(_a),
                x: 0,
                y: 0,
                width: 1,
                height: size,
              ),
            ],
          ),
          reason: 'height $size',
        );
      }
    });

    test('rejects a child outside the canvas', () {
      for (final child in const [
        CanvasChild(KeySlot(_a), x: -0.5, y: 0, width: 1, height: 1),
        CanvasChild(KeySlot(_a), x: 0, y: -0.5, width: 1, height: 1),
        CanvasChild(KeySlot(_a), x: 1.5, y: 0, width: 1, height: 1),
        CanvasChild(KeySlot(_a), x: 0, y: 1.5, width: 1, height: 1),
      ]) {
        expectInvalid(
          CanvasNode(width: 2, height: 2, children: [child]),
          reason: '$child',
        );
      }
    });

    test('rejects a non-finite child position', () {
      for (final position in [double.infinity, double.nan]) {
        expectInvalid(
          CanvasNode(
            width: 2,
            height: 2,
            children: [
              CanvasChild(
                const KeySlot(_a),
                x: position,
                y: 0,
                width: 1,
                height: 1,
              ),
            ],
          ),
          reason: 'x $position',
        );
        expectInvalid(
          CanvasNode(
            width: 2,
            height: 2,
            children: [
              CanvasChild(
                const KeySlot(_a),
                x: 0,
                y: position,
                width: 1,
                height: 1,
              ),
            ],
          ),
          reason: 'y $position',
        );
      }
    });

    test('still rejects duplicate key ids across placed children', () {
      expectInvalid(
        const CanvasNode(
          width: 2,
          height: 1,
          children: [
            CanvasChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1),
            CanvasChild(KeySlot(_a), x: 1, y: 0, width: 1, height: 1),
          ],
        ),
      );
    });

    test('rejects invalid nodes nested in a placed child', () {
      expectInvalid(
        const CanvasNode(
          width: 2,
          height: 1,
          children: [
            CanvasChild(
              GridNode(
                columns: 1,
                rows: 1,
                cells: [GridCell(node: KeySlot(_a), column: 1, row: 0)],
              ),
              x: 0,
              y: 0,
              width: 1,
              height: 1,
            ),
          ],
        ),
      );
    });

    test('allows tiny negative rounding residuals on upright children', () {
      expect(
        () => const KeyboardLayout(
          'ok',
          CanvasNode(
            width: 2,
            height: 1,
            children: [
              CanvasChild(
                KeySlot(_a),
                x: -1e-16,
                y: -1e-16,
                width: 1,
                height: 1,
              ),
            ],
          ),
        ).validate(),
        returnsNormally,
      );
    });
  });
}
