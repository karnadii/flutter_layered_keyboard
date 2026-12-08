import 'dart:ui';

import 'package:flutter/painting.dart' show Axis, EdgeInsets;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = KeyId('a');
const _b = KeyId('b');
const _trackpad = 'trackpad';

LayoutMetrics _metrics({
  double width = 400,
  double unitHeight = 50,
  double? height,
  double? bodyUnits,
  Size keyGap = Size.zero,
  EdgeInsets padding = EdgeInsets.zero,
}) => LayoutMetrics(
  width: width,
  unitHeight: unitHeight,
  height: height,
  bodyUnits: bodyUnits,
  keyGap: keyGap,
  padding: padding,
);

LayoutResolution _resolve(
  LayoutNode root, {
  LayoutMetrics? metrics,
}) => resolveLayoutFully(
  KeyboardLayout('test', root),
  metrics ?? _metrics(),
);

void main() {
  group('RegionSlot resolution', () {
    test('fills its cell like a key, without a keycap inset', () {
      final resolution = _resolve(
        const RowNode([
          LayoutChild.flex(KeySlot(_a), 1),
          LayoutChild.flex(RegionSlot(_trackpad), 1),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
        metrics: _metrics(keyGap: const Size(10, 10)),
      );

      final region = resolution.regions[_trackpad]!;
      expect(region.bounds, const Rect.fromLTWH(400 / 3, 0, 400 / 3, 50));
      expect(
        resolution.geometry[_b]!.hitBounds.left,
        closeTo(400 * 2 / 3, 1e-9),
      );
      expect(
        region.bounds.width,
        greaterThan(resolution.geometry[_a]!.keycap.width),
        reason: 'a region is not inset by the key gap',
      );
    });

    test('takes no focus order from the keys around it', () {
      final resolution = _resolve(
        const RowNode([
          LayoutChild.flex(RegionSlot(_trackpad), 1),
          LayoutChild.flex(KeySlot(_a), 1),
          LayoutChild.flex(KeySlot(_b), 1),
        ]),
      );

      expect(resolution.geometry[_a]!.focusOrder, 0);
      expect(resolution.geometry[_b]!.focusOrder, 1);
      expect(resolution.regions[_trackpad]!.paintOrder, 0);
      expect(resolution.geometry[_a]!.paintOrder, 1);
    });

    test('resolves in a grid cell', () {
      final resolution = _resolve(
        const GridNode(
          columns: 2,
          rows: 2,
          cells: [
            GridCell(node: RegionSlot(_trackpad), column: 0, row: 1),
            GridCell(node: KeySlot(_a), column: 1, row: 0),
          ],
        ),
        metrics: _metrics(bodyUnits: 2),
      );

      expect(
        resolution.regions[_trackpad]!.bounds,
        const Rect.fromLTWH(0, 50, 200, 50),
      );
    });

    test('stacks in canvas list order, beside the keys', () {
      final resolution = _resolve(
        const CanvasNode(
          width: 4,
          height: 2,
          children: [
            PlacedChild(KeySlot(_a), x: 0, y: 0, width: 1, height: 1),
            PlacedChild(RegionSlot(_trackpad), x: 0, y: 0, width: 2, height: 2),
          ],
        ),
        metrics: _metrics(bodyUnits: 2),
      );

      final key = resolution.geometry[_a]!;
      final region = resolution.regions[_trackpad]!;
      expect(region.bounds, const Rect.fromLTWH(100, 0, 100, 100));
      expect(
        region.paintOrder,
        greaterThan(key.paintOrder),
        reason: 'the region is the later canvas child',
      );
    });

    test('resolves in the pinned root', () {
      final split = resolveLayoutSplit(
        const KeyboardLayout(
          'test',
          RowNode([LayoutChild.flex(KeySlot(_a), 1)]),
          pinnedRoot: RowNode([
            LayoutChild.flex(RegionSlot(_trackpad), 1),
          ]),
        ),
        _metrics(bodyUnits: 2),
      );

      expect(split.pinned.regions[_trackpad]!.bounds.height, 50);
    });

    test('keeps the shape for painting and touching', () {
      final resolution = _resolve(
        const RowNode([
          LayoutChild.flex(
            RegionSlot(_trackpad, shape: KeyShape.ellipse()),
            1,
          ),
        ]),
      );

      final region = resolution.regions[_trackpad]!;
      expect(region.shape, const KeyShape.ellipse());
      expect(region.contains(const Offset(200, 25)), isTrue);
      expect(region.contains(const Offset(1, 1)), isFalse);
    });

    test('a layout without regions has an empty map', () {
      final resolution = _resolve(
        const RowNode([LayoutChild.flex(KeySlot(_a), 1)]),
      );

      expect(resolution.regions, isEmpty);
    });
  });

  group('RegionSlot validation', () {
    test('ids are listed in tree order', () {
      const layout = KeyboardLayout(
        'ids',
        RowNode([
          LayoutChild.flex(RegionSlot('one'), 1),
          LayoutChild.flex(KeySlot(_a), 1),
          LayoutChild.flex(RegionSlot('two'), 1),
        ]),
        pinnedRoot: RowNode([
          LayoutChild.flex(RegionSlot('pinned'), 1),
        ]),
      );

      expect(layout.regionIds, ['one', 'two', 'pinned']);
    });

    test('rejects a duplicate region id across root and pinned', () {
      const layout = KeyboardLayout(
        'duplicate',
        RowNode([LayoutChild.flex(RegionSlot(_trackpad), 1)]),
        pinnedRoot: RowNode([
          LayoutChild.flex(RegionSlot(_trackpad), 1),
        ]),
      );

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('Duplicate region id "trackpad"'),
          ),
        ),
      );
    });

    test('rejects a region id that equals a key id, either order', () {
      for (final root in const [
        RowNode([
          LayoutChild.flex(RegionSlot('shared'), 1),
          LayoutChild.flex(KeySlot(KeyId('shared')), 1),
        ]),
        RowNode([
          LayoutChild.flex(KeySlot(KeyId('shared')), 1),
          LayoutChild.flex(RegionSlot('shared'), 1),
        ]),
      ]) {
        expect(
          KeyboardLayout('clash', root).validate,
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.message,
              'message',
              contains('"shared"'),
            ),
          ),
        );
      }
    });

    test('rejects a region inside a scroll strip', () {
      const layout = KeyboardLayout(
        'strip',
        ScrollNode(
          id: 'operators',
          axis: Axis.vertical,
          visibleUnits: 1,
          children: [KeySlot(_a), RegionSlot(_trackpad)],
        ),
      );

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('Region "trackpad"'),
              contains('scroll strip "operators"'),
            ),
          ),
        ),
      );
    });

    test('a region in a canvas child passes validation', () {
      const layout = KeyboardLayout(
        'canvas',
        CanvasNode(
          width: 2,
          height: 2,
          children: [
            PlacedChild(RegionSlot(_trackpad), x: 0, y: 0, width: 2, height: 2),
          ],
        ),
      );

      expect(layout.validate, returnsNormally);
    });
  });
}
