import 'package:flutter_layered_keyboard/src/layout/keyboard_layout.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_node.dart';
import 'package:flutter_layered_keyboard/src/models/key_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardLayout', () {
    test('is structurally equal and const-constructible', () {
      const a = KeyboardLayout(
        'letters',
        RowNode([LayoutChild.flex(KeySlot(KeyId('a')), 1)]),
      );
      const b = KeyboardLayout(
        'letters',
        RowNode([LayoutChild.flex(KeySlot(KeyId('a')), 1)]),
      );
      const c = KeyboardLayout(
        'letters',
        RowNode([LayoutChild.flex(KeySlot(KeyId('b')), 1)]),
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });

    test('lists key ids in tree order', () {
      const layout = KeyboardLayout(
        'order',
        ColumnNode([
          LayoutChild.flex(
            RowNode([
              LayoutChild.flex(KeySlot(KeyId('a')), 1),
              LayoutChild.flex(Gap(), 1),
              LayoutChild.flex(KeySlot(KeyId('b')), 2),
            ]),
            1,
          ),
          LayoutChild.flex(
            RowNode([LayoutChild.flex(KeySlot(KeyId('c')), 1)]),
            1,
          ),
        ]),
      );

      expect(layout.keyIds.map((id) => id.value), ['a', 'b', 'c']);
      expect(layout.intrinsicUnits, 2);
    });

    test('rejects a duplicate key id', () {
      const layout = KeyboardLayout(
        'duplicate',
        RowNode([
          LayoutChild.flex(KeySlot(KeyId('a')), 1),
          LayoutChild.flex(KeySlot(KeyId('a')), 1),
        ]),
      );

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            'Duplicate key id "a"',
          ),
        ),
      );
      expect(
        () => KeyboardLayout.validated('duplicate', layout.root),
        throwsArgumentError,
      );
    });

    test('rejects a grid cell outside its grid', () {
      const layout = KeyboardLayout(
        'outside',
        GridNode(
          columns: 2,
          rows: 2,
          cells: [
            GridCell(
              node: KeySlot(KeyId('a')),
              column: 1,
              row: 0,
              columnSpan: 2,
            ),
          ],
        ),
      );

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('outside'),
          ),
        ),
      );
    });

    test('rejects overlapping grid cells', () {
      const layout = KeyboardLayout(
        'overlap',
        GridNode(
          columns: 2,
          rows: 2,
          cells: [
            GridCell(
              node: KeySlot(KeyId('a')),
              column: 0,
              row: 0,
              columnSpan: 2,
            ),
            GridCell(node: KeySlot(KeyId('b')), column: 1, row: 0),
          ],
        ),
      );

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('overlaps'),
          ),
        ),
      );
    });

    test('rejects a non-positive flex', () {
      const layout = KeyboardLayout(
        'flex',
        RowNode([LayoutChild.flex(KeySlot(KeyId('a')), 0)]),
      );

      expect(layout.validate, throwsArgumentError);
    });

    test('rejects non-finite flex and units', () {
      for (final child in <LayoutChild>[
        const LayoutChild.flex(KeySlot(KeyId('a')), double.infinity),
        const LayoutChild.flex(KeySlot(KeyId('a')), double.nan),
        const LayoutChild.fixed(KeySlot(KeyId('a')), double.infinity),
        const LayoutChild.fixed(KeySlot(KeyId('a')), double.nan),
      ]) {
        final layout = KeyboardLayout('non-finite', RowNode([child]));
        expect(layout.validate, throwsArgumentError, reason: '$child');
      }
    });

    test('accepts very large finite flex and units', () {
      const layout = KeyboardLayout(
        'large',
        RowNode([
          LayoutChild.flex(KeySlot(KeyId('a')), 1e300),
          LayoutChild.fixed(KeySlot(KeyId('b')), 1e300),
        ]),
      );

      expect(layout.validate, returnsNormally);
    });
  });

  group('LayoutNode', () {
    test('equal trees have equal hashes', () {
      const a = ColumnNode([
        LayoutChild.fixed(Gap(), 1),
        LayoutChild.flex(KeySlot(KeyId('a')), 0.5),
      ]);
      const b = ColumnNode([
        LayoutChild.fixed(Gap(), 1),
        LayoutChild.flex(KeySlot(KeyId('a')), 0.5),
      ]);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.intrinsicUnits, 2);
    });

    test('a row takes its tallest child and a grid its row count', () {
      const row = RowNode([
        LayoutChild.flex(
          ColumnNode([
            LayoutChild.flex(KeySlot(KeyId('a')), 1),
            LayoutChild.flex(KeySlot(KeyId('b')), 1),
          ]),
          1,
        ),
      ]);
      const grid = GridNode(columns: 1, rows: 3, cells: []);

      expect(row.intrinsicUnits, 2);
      expect(grid.intrinsicUnits, 3);
    });
  });
}
