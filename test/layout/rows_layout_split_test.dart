import 'dart:ui' show Rect, Size;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_layered_keyboard/src/layout/rows_layout_builder.dart';
import 'package:flutter_test/flutter_test.dart';

KeyBinding _key(String value) => KeyBinding.char(value);

LayoutMetrics _metrics({double width = 300}) =>
    LayoutMetrics(width: width, unitHeight: 50, keyGap: const Size(4, 4));

void main() {
  group('rows with splits', () {
    test('parts get their own ids and the other keys keep theirs', () {
      final rows = buildRowsLayout('arrows', [
        [
          _key('a'),
          RowSplit.vertical([_key('b'), _key('c')]),
          _key('d'),
        ],
      ]);

      expect(rows.layout.keyIds.map((id) => id.value), [
        'auto:0:0',
        'auto:0:1:0',
        'auto:0:1:1',
        'auto:0:2',
      ]);
      expect(rows.bindings, hasLength(4));
      expect(rows.bindings[const KeyId('auto:0:1:0')]!.label, 'b');
      expect(rows.bindings[const KeyId('auto:0:1:1')]!.label, 'c');
    });

    test('horizontal parts are numbered left to right', () {
      final rows = buildRowsLayout('arrows', [
        [
          RowSplit.horizontal([_key('a'), _key('b')]),
          _key('c'),
        ],
      ]);

      expect(rows.layout.keyIds.map((id) => id.value), [
        'auto:0:0:0',
        'auto:0:0:1',
        'auto:0:1',
      ]);
    });

    test('a part keeps its binding id', () {
      const key = KeyBinding(
        action: KeyboardAction.character('a'),
        id: KeyId('letter-a'),
      );
      final rows = buildRowsLayout('arrows', [
        [
          const RowSplit.vertical([key]),
        ],
      ]);

      expect(
        rows.bindings[const KeyId('auto:0:0:0')]!.id,
        const KeyId('letter-a'),
      );
    });

    test('a split cell takes its units', () {
      final rows = buildRowsLayout('arrows', [
        [
          RowSplit.horizontal([_key('a'), _key('b')], units: 2),
          _key('c'),
        ],
      ]);

      final row =
          (rows.layout.root as ColumnNode).children.single.node as RowNode;
      expect(row.children.map((child) => child.flex), [2, 1]);
    });

    test('a stacked split keeps its row one unit tall', () {
      final rows = buildRowsLayout('arrows', [
        [
          _key('a'),
          RowSplit.vertical([_key('b'), _key('c')]),
        ],
        [_key('d')],
      ]);

      expect(rows.layout.intrinsicUnits, 2);
      final firstRow =
          (rows.layout.root as ColumnNode).children.first.node as RowNode;
      expect(firstRow.intrinsicUnits, 1);
    });

    test('an empty split is rejected', () {
      expect(
        () => buildRowsLayout('arrows', [
          [const RowSplit.vertical([])],
        ]),
        throwsArgumentError,
      );
      expect(
        () => buildRowsLayout('arrows', [
          [const RowSplit.horizontal([])],
        ]),
        throwsArgumentError,
      );
    });

    test('rows reject non-finite split widths', () {
      expect(
        () => buildRowsLayout('arrows', [
          [
            RowSplit.vertical([_key('a')], units: double.infinity),
          ],
        ]),
        throwsArgumentError,
      );
    });
  });

  group('split geometry', () {
    test('a stacked pair shares the cell height', () {
      for (final width in [320.0, 800.0]) {
        final rows = buildRowsLayout('arrows', [
          [
            RowSplit.vertical([_key('b'), _key('c')]),
          ],
        ]);
        final geometry = resolveLayout(rows.layout, _metrics(width: width));

        final top = geometry[const KeyId('auto:0:0:0')]!;
        final bottom = geometry[const KeyId('auto:0:0:1')]!;
        expect(top.hitBounds, Rect.fromLTWH(0, 0, width, 25));
        expect(bottom.hitBounds, Rect.fromLTWH(0, 25, width, 25));
        expect(top.keycap.bottom, 23);
        expect(bottom.keycap.top, 27);
        expect(top.focusOrder, 0);
        expect(bottom.focusOrder, 1);
      }
    });

    test('a side-by-side pair shares the cell width', () {
      for (final width in [320.0, 800.0]) {
        final rows = buildRowsLayout('arrows', [
          [
            RowSplit.horizontal([_key('b'), _key('c')]),
          ],
        ]);
        final geometry = resolveLayout(rows.layout, _metrics(width: width));

        final left = geometry[const KeyId('auto:0:0:0')]!;
        final right = geometry[const KeyId('auto:0:0:1')]!;
        expect(left.hitBounds, Rect.fromLTWH(0, 0, width / 2, 50));
        expect(right.hitBounds, Rect.fromLTWH(width / 2, 0, width / 2, 50));
        expect(left.keycap.right, width / 2 - 2);
        expect(right.keycap.left, width / 2 + 2);
        expect(left.focusOrder, 0);
        expect(right.focusOrder, 1);
      }
    });

    test('focus follows reading order around a split', () {
      final rows = buildRowsLayout('arrows', [
        [
          _key('a'),
          RowSplit.vertical([_key('b'), _key('c')]),
          RowSplit.horizontal([_key('d'), _key('e')]),
          _key('f'),
        ],
      ]);
      final geometry = resolveLayout(rows.layout, _metrics());

      final byFocus = geometry.entries.toList()
        ..sort((a, b) => a.value.focusOrder.compareTo(b.value.focusOrder));
      expect(byFocus.map((entry) => entry.key.value), [
        'auto:0:0',
        'auto:0:1:0',
        'auto:0:1:1',
        'auto:0:2:0',
        'auto:0:2:1',
        'auto:0:3',
      ]);
    });

    test('a split cell is as wide as its units', () {
      final rows = buildRowsLayout('arrows', [
        [
          RowSplit.horizontal([_key('a'), _key('b')], units: 2),
          _key('c'),
        ],
      ]);
      final geometry = resolveLayout(rows.layout, _metrics());

      expect(geometry[const KeyId('auto:0:0:0')]!.hitBounds.width, 100);
      expect(geometry[const KeyId('auto:0:0:1')]!.hitBounds.width, 100);
      expect(geometry[const KeyId('auto:0:1')]!.hitBounds.width, 100);
    });
  });
}
