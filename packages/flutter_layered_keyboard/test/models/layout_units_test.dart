import 'package:flutter/painting.dart' show Axis;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardLayout units', () {
    test('rows layouts are their widest row by their row count', () {
      final layer = KeyboardLayer.rows('base', [
        [
          KeyBinding.character('a'),
          KeyBinding.character('b'),
          const RowSpan(KeyBinding.space(), 6.25),
        ],
        [
          const RowSpan(KeyBinding.shift(), 1.5),
          KeyBinding.character('c'),
          const RowGap(flex: 0.25),
          const RowSpan(KeyBinding.enter(), 2.25),
        ],
        [KeyBinding.character('d')],
      ]);

      expect(layer.layout!.widthUnits, 8.25);
      expect(layer.layout!.heightUnits, 3);
    });

    test('a split shares its cell width in a row', () {
      final layer = KeyboardLayer.rows('base', [
        [
          const RowSplit.vertical([
            KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
            KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
          ], units: 1.5),
          KeyBinding.character('a'),
        ],
      ]);

      expect(layer.layout!.widthUnits, 2.5);
      expect(layer.layout!.heightUnits, 1);
    });

    test('pinned rows count in the height and at most in the width', () {
      final layer = KeyboardLayer.rows('base', [
        [KeyBinding.character('a'), KeyBinding.character('b')],
        [KeyBinding.character('c')],
        [
          KeyBinding.character('d'),
          KeyBinding.character('e'),
          KeyBinding.character('f'),
        ],
      ], pinnedRowCount: 1);

      expect(layer.layout!.widthUnits, 3);
      expect(layer.layout!.heightUnits, 3);
      expect(layer.layout!.pinnedUnits, 1);
    });

    test('a grid is its columns by its rows', () {
      const layout = KeyboardLayout(
        'grid',
        GridNode(
          columns: 4,
          rows: 3,
          cells: [
            GridCell(node: KeySlot('a'), column: 0, row: 0, columnSpan: 2),
            GridCell(node: KeySlot('b'), column: 2, row: 0),
          ],
        ),
      );

      expect(layout.widthUnits, 4);
      expect(layout.heightUnits, 3);
    });

    test('a canvas is its own width and height', () {
      const layout = KeyboardLayout(
        'canvas',
        CanvasNode(
          width: 8,
          height: 6,
          children: [
            CanvasChild(KeySlot('a'), x: 1, y: 1, width: 2, height: 1),
          ],
        ),
      );

      expect(layout.widthUnits, 8);
      expect(layout.heightUnits, 6);
    });

    test('nested flex reads row flex factors as units', () {
      const layout = KeyboardLayout(
        'nested',
        ColumnNode([
          LayoutChild.flex(
            RowNode([
              LayoutChild.flex(
                RowNode([
                  LayoutChild.flex(KeySlot('a'), 1),
                  LayoutChild.flex(KeySlot('b'), 1),
                ]),
                2,
              ),
              LayoutChild.flex(KeySlot('c'), 1),
            ]),
            1,
          ),
          LayoutChild.flex(
            RowNode([
              LayoutChild.flex(KeySlot('d'), 1),
              LayoutChild.flex(KeySlot('e'), 1),
              LayoutChild.flex(KeySlot('f'), 1),
            ]),
            1,
          ),
        ]),
      );

      expect(layout.widthUnits, 3);
      expect(layout.heightUnits, 2);
    });

    test('a nested column is as tall as its rows and as wide as widest', () {
      const layout = KeyboardLayout(
        'nested',
        RowNode([
          LayoutChild.flex(
            ColumnNode([
              LayoutChild.flex(KeySlot('up'), 1),
              LayoutChild.flex(KeySlot('down'), 1),
            ]),
            1.5,
          ),
          LayoutChild.flex(KeySlot('a'), 1),
        ]),
      );

      expect(layout.widthUnits, 2.5);
      expect(layout.heightUnits, 2);
    });

    test('scroll strips count their visible units along their axis', () {
      const horizontal = KeyboardLayout(
        'strip',
        ScrollNode(
          id: 'strip',
          axis: Axis.horizontal,
          visibleUnits: 5,
          children: [KeySlot('a'), KeySlot('b')],
        ),
      );
      const vertical = KeyboardLayout(
        'column',
        ScrollNode(
          id: 'column',
          axis: Axis.vertical,
          visibleUnits: 3,
          children: [KeySlot('a'), KeySlot('b'), KeySlot('c')],
        ),
      );

      expect(horizontal.widthUnits, 5);
      expect(horizontal.heightUnits, 1);
      expect(vertical.widthUnits, 1);
      expect(vertical.heightUnits, 3);
    });

    test('units are the same on every read of one layout', () {
      final layer = KeyboardLayer.rows('base', [
        [KeyBinding.character('a')],
      ]);
      final layout = layer.layout!;

      expect(layout.widthUnits, layout.widthUnits);
      expect(layout.heightUnits, layout.heightUnits);
    });
  });

  group('Keymap units', () {
    test('they are the largest over the layouts, so layers do not resize', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'wide',
        layers: [
          KeyboardLayer.rows('wide', [
            [for (var i = 0; i < 15; i++) KeyBinding.character('a')],
            [KeyBinding.character('b')],
            [KeyBinding.character('c')],
          ]),
          KeyboardLayer.rows('narrow-tall', [
            [KeyBinding.character('a'), KeyBinding.character('b')],
            [KeyBinding.character('c'), KeyBinding.character('d')],
            [KeyBinding.character('e'), KeyBinding.character('f')],
            [KeyBinding.character('g'), KeyBinding.character('h')],
            [KeyBinding.character('i'), KeyBinding.character('j')],
          ]),
        ],
      );

      expect(keymap.widthUnits, 15);
      expect(keymap.heightUnits, 5);
      expect(keymap.bodyUnits, keymap.heightUnits);
    });
  });
}
