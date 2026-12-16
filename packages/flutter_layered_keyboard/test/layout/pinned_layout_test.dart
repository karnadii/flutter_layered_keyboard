import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _b = KeyBinding(action: KeyboardAction.character('b'), label: 'b');
const _c = KeyBinding(action: KeyboardAction.character('c'), label: 'c');

KeyboardLayout _layout({LayoutNode? pinned}) => KeyboardLayout(
  'test',
  const ColumnNode([
    LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot('a'), 1)]), 1),
    LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot('b'), 1)]), 1),
    LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot('c'), 1)]), 1),
  ]),
  pinnedRoot: pinned,
);

LayoutSplitResolution _split(
  KeyboardLayout layout, {
  double width = 100,
  double unitHeight = 50,
  double? height,
  double? bodyUnits,
}) => resolveLayoutSplit(
  layout,
  LayoutMetrics(
    width: width,
    unitHeight: unitHeight,
    height: height,
    bodyUnits: bodyUnits,
  ),
);

void main() {
  group('pinned layout model', () {
    test('rows pin their trailing rows and keep slot ids', () {
      final layer = KeyboardLayer.rows('default', const [
        [_a],
        [_b],
        [_c],
      ], pinnedRowCount: 1);

      final layout = layer.layout!;
      expect(layout.intrinsicUnits, 2);
      expect(layout.pinnedUnits, 1);
      expect(layout.pinnedRoot, isNotNull);
      expect(layer.bindings.keys.map((id) => id), [
        'auto:0:0',
        'auto:1:0',
        'auto:2:0',
      ], reason: 'the pinned row keeps its position in the whole layer');
    });

    test('no pinned rows keeps the old layout', () {
      final layer = KeyboardLayer.rows('default', const [
        [_a],
      ]);
      expect(layer.layout!.pinnedRoot, isNull);
      expect(layer.layout!.pinnedUnits, 0);
    });

    test('key ids cover both parts', () {
      final layout = _layout(
        pinned: const RowNode([LayoutChild.flex(KeySlot('d'), 1)]),
      );
      expect(layout.keyIds.map((id) => id), ['a', 'b', 'c', 'd']);
    });

    test('validation rejects a duplicate id across the parts', () {
      final layout = _layout(
        pinned: const RowNode([LayoutChild.flex(KeySlot('b'), 1)]),
      );
      expect(layout.validate, throwsArgumentError);
    });

    test('equality includes the pinned part', () {
      expect(_layout(), isNot(_layout(pinned: const RowNode([]))));
      expect(
        _layout(pinned: const RowNode([])),
        _layout(pinned: const RowNode([])),
      );
    });

    test('a keymap counts the pinned units in its body height', () {
      final keymap = Keymap(
        name: 'pinned',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', const [
            [_a],
            [_b],
          ], pinnedRowCount: 1),
        ],
      );
      expect(keymap.bodyUnits, 2);
    });
  });

  group('resolveLayoutSplit', () {
    final layout = _layout(
      pinned: const RowNode([LayoutChild.flex(KeySlot('d'), 1)]),
    );

    test('pins the last row and scrolls the rest when squeezed', () {
      final split = _split(layout, height: 150);

      expect(split.scrollingViewportHeight, 100);
      // The scrolling part keeps its natural unit instead of shrinking.
      expect(split.scrolling.size.height, 150);
      expect(split.scrolling.geometry['a']!.hitBounds.height, 50);
      expect(split.pinned.size.height, 50);
      expect(split.pinned.geometry['d']!.hitBounds.height, 50);
      expect(split.pinned.geometry['d']!.hitBounds.top, 0);
    });

    test('stretches the grid when there is room', () {
      final split = _split(layout, height: 250);

      expect(split.scrollingViewportHeight, 200);
      expect(split.scrolling.size.height, 200);
      expect(
        split.scrolling.geometry['a']!.hitBounds.height,
        closeTo(200 / 3, 1e-9),
      );
      expect(split.pinned.size.height, 50);
    });

    test('bodyUnits bounds the whole body', () {
      final split = _split(layout, bodyUnits: 3);

      expect(split.scrollingViewportHeight, 100);
      expect(split.scrolling.size.height, 150);
      expect(split.pinned.size.height, 50);
    });

    test('without a height nothing scrolls', () {
      final split = _split(layout);

      expect(split.scrollingViewportHeight, 150);
      expect(split.scrolling.size.height, 150);
      expect(split.pinned.size.height, 50);
    });

    test('clamps the pinned part to the body', () {
      final split = _split(layout, height: 40);
      expect(split.pinned.size.height, 40);
      expect(split.scrollingViewportHeight, 0);
    });

    test('applies horizontal padding to both parts', () {
      final split = resolveLayoutSplit(
        layout,
        const LayoutMetrics(
          width: 100,
          unitHeight: 50,
          height: 150,
          padding: EdgeInsets.symmetric(horizontal: 10),
        ),
      );
      expect(split.scrolling.geometry['a']!.hitBounds.left, 10);
      expect(split.pinned.geometry['d']!.hitBounds.left, 10);
    });

    test('partitions physical keys across root and pinnedRoot', () {
      final withPhysical = KeyboardLayout(
        'test',
        layout.root,
        pinnedRoot: layout.pinnedRoot,
        physicalKeys: const {
          'a': PhysicalKeyboardKey.keyA,
          'd': PhysicalKeyboardKey.keyD,
        },
      );
      final split = _split(withPhysical, height: 150);
      expect(split.scrolling.geometry.keys, contains('a'));
      expect(split.pinned.geometry.keys, contains('d'));
    });

    test('validates combined layout across root and pinnedRoot', () {
      final duplicateAcrossHalves = _layout(
        pinned: const RowNode([LayoutChild.flex(KeySlot('a'), 1)]),
      );
      expect(
        () => _split(duplicateAcrossHalves, height: 150),
        throwsArgumentError,
      );

      final sensorAcrossHalves = KeyboardLayout(
        'test',
        layout.root,
        pinnedRoot: layout.pinnedRoot,
        floatingSensors: const [
          FloatingSensor('s', between: ['a', 'd'], size: 0.5),
        ],
      );
      expect(
        () => _split(sensorAcrossHalves, height: 150),
        throwsArgumentError,
      );
    });
  });
}
