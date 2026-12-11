import 'dart:ui';

import 'package:flutter/painting.dart' show Axis;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/key_cutout.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

KeySlot _slot(String id) => KeySlot(KeyId(id));

RowNode _row(String ids) =>
    RowNode([for (final id in ids.split('')) LayoutChild.flex(_slot(id), 1)]);

final _grid = ColumnNode([
  for (final ids in ['abc', 'def', 'ghi']) LayoutChild.flex(_row(ids), 1),
]);

FloatingRegion _stick(String keys, {double size = 0.5}) => FloatingRegion(
  'stick',
  between: [for (final id in keys.split('')) KeyId(id)],
  size: size,
);

/// Three rows of three cells of 100 by 50, with keycaps 10 apart.
LayoutResolution _resolve(FloatingRegion region) => resolveLayoutFully(
  KeyboardLayout.validated('test', _grid, floatingRegions: [region]),
  const LayoutMetrics(width: 300, unitHeight: 50, keyGap: Size(10, 10)),
);

Set<String> _cutKeys(LayoutResolution resolution) => {
  for (final MapEntry(:key, :value) in resolution.geometry.entries)
    if (value.cutouts.isNotEmpty) key.value,
};

void main() {
  group('FloatingRegion placement', () {
    test('sits on the corner four keys share and cuts those four', () {
      final resolution = _resolve(_stick('abde'));
      final region = resolution.regions['stick']!;

      expect(
        region.bounds,
        Rect.fromCircle(center: const Offset(100, 50), radius: 12.5),
      );
      expect(region.isFloating, isTrue);
      expect(_cutKeys(resolution), {'a', 'b', 'd', 'e'});
    });

    test('sits on the edge two keys share and cuts only those two', () {
      final resolution = _resolve(_stick('be'));

      expect(resolution.regions['stick']!.bounds.center, const Offset(150, 50));
      expect(_cutKeys(resolution), {'b', 'e'});
    });

    test('cuts a key it reaches even when that key is not named', () {
      expect(_cutKeys(_resolve(_stick('ae'))), {'a', 'b', 'd', 'e'});
    });

    Offset centerOf(LayoutNode root, List<String> keys) => resolveLayoutFully(
      KeyboardLayout.validated(
        'test',
        root,
        floatingRegions: [
          FloatingRegion('stick', between: [for (final id in keys) KeyId(id)]),
        ],
      ),
      const LayoutMetrics(width: 400, unitHeight: 100),
    ).regions['stick']!.bounds.center;

    RowNode row(Map<String, double> keys) => RowNode([
      for (final MapEntry(:key, :value) in keys.entries)
        LayoutChild.flex(_slot(key), value),
    ]);

    test('stays on the corner of three staggered keys', () {
      final bricks = ColumnNode([
        LayoutChild.flex(row({'a': 1, 'b': 1}), 1),
        LayoutChild.flex(row({'c': 1, 'd': 2, 'e': 1}), 1),
      ]);

      expect(centerOf(bricks, ['a', 'b', 'd']), const Offset(200, 100));
    });

    test('stays on the corner of keys of different sizes', () {
      final uneven = ColumnNode([
        LayoutChild.flex(row({'a': 3, 'b': 1}), 1),
        LayoutChild.flex(row({'c': 3, 'd': 1}), 1),
      ]);

      expect(centerOf(uneven, ['a', 'b', 'c', 'd']), const Offset(300, 100));
    });

    test('sits in the space between keys that do not touch', () {
      final canvas = CanvasNode(
        width: 4,
        height: 2,
        children: [
          PlacedChild(_slot('a'), x: 0, y: 0, width: 1, height: 2),
          PlacedChild(_slot('b'), x: 2, y: 0, width: 2, height: 2),
        ],
      );

      expect(centerOf(canvas, ['a', 'b']).dx, 150);
    });

    test('sits in the middle of a single key', () {
      expect(centerOf(row({'a': 1, 'b': 3}), ['b']), const Offset(250, 50));
    });

    test('moves and resizes no key', () {
      final plain = resolveLayoutFully(
        KeyboardLayout('test', _grid),
        const LayoutMetrics(width: 300, unitHeight: 50, keyGap: Size(10, 10)),
      );
      final cut = _resolve(_stick('abde'));

      for (final MapEntry(:key, :value) in plain.geometry.entries) {
        expect(cut.geometry[key]!.keycap, value.keycap);
        expect(cut.geometry[key]!.hitBounds, value.hitBounds);
      }
    });

    test('leaves the key gap between the region and the keycaps', () {
      final resolution = _resolve(_stick('abde'));
      final cutout = resolution.geometry[const KeyId('a')]!.cutouts.single;

      expect(cutout, const KeyCutout(center: Offset(100, 50), radius: 22.5));
    });

    test('lands in the pinned part when its keys are there', () {
      final resolution = resolveLayoutSplit(
        KeyboardLayout.validated(
          'test',
          _row('xyz'),
          pinnedRoot: _grid,
          floatingRegions: [_stick('abde')],
        ),
        const LayoutMetrics(width: 300, unitHeight: 50),
      );

      expect(resolution.scrolling.regions, isEmpty);
      expect(resolution.pinned.regions.keys, ['stick']);
    });
  });

  group('FloatingRegion validation', () {
    void expectInvalid(KeyboardLayout layout, String message) => expect(
      layout.validate,
      throwsA(
        isArgumentError.having((e) => '${e.message}', 'message', message),
      ),
    );

    KeyboardLayout layout(List<FloatingRegion> regions) =>
        KeyboardLayout('test', _grid, floatingRegions: regions);

    test('rejects no keys, unknown keys and a bad size', () {
      const unplaced =
          'The keys of a floating region must be in one part of the layout, '
          'outside its scroll strips';
      expectInvalid(
        layout([const FloatingRegion('stick', between: [])]),
        'A floating region needs at least one key',
      );
      expectInvalid(layout([_stick('az')]), unplaced);
      for (final size in [0.0, -1.0, double.nan, double.infinity]) {
        expectInvalid(
          layout([_stick('ab', size: size)]),
          'Floating region size must be finite and positive',
        );
      }
    });

    test('rejects an id another region or a key has', () {
      expectInvalid(
        layout([_stick('ab'), _stick('de')]),
        'Duplicate region id "stick"',
      );
      expectInvalid(
        layout([
          const FloatingRegion('a', between: [KeyId('b')]),
        ]),
        'Region id "a" is also a key id',
      );
    });

    test('rejects keys of a scroll strip', () {
      expect(
        KeyboardLayout(
          'test',
          ScrollNode(
            id: 'strip',
            visibleUnits: 2,
            axis: Axis.horizontal,
            children: [
              for (final id in ['a', 'b', 'c']) _slot(id),
            ],
          ),
          floatingRegions: [_stick('ab')],
        ).validate,
        throwsArgumentError,
      );
    });
  });

  test('layouts compare their floating regions', () {
    KeyboardLayout layout(String keys) =>
        KeyboardLayout('test', _grid, floatingRegions: [_stick(keys)]);

    expect(layout('ab'), layout('ab'));
    expect(layout('ab').hashCode, layout('ab').hashCode);
    expect(layout('ab'), isNot(layout('de')));
    expect(layout('ab').regionIds, ['stick']);
  });

  group('cutKeycap', () {
    const keycap = Rect.fromLTWH(0, 0, 40, 40);

    test('takes the bite out and keeps the rest', () {
      final path = cutKeycap(Path()..addRect(keycap), keycap, const [
        KeyCutout(center: Offset(40, 40), radius: 12),
      ]);

      expect(path.contains(const Offset(36, 36)), isFalse);
      expect(path.contains(const Offset(20, 20)), isTrue);
      expect(path.contains(const Offset(2, 38)), isTrue);
    });

    test('only takes the bite out of a round keycap', () {
      const cutout = KeyCutout(center: Offset(40, 40), radius: 24);
      final oval = Path()..addOval(keycap);
      final path = cutKeycap(oval, keycap, const [
        cutout,
      ], isRectangular: false);

      for (var x = 0.5; x < 40; x++) {
        for (var y = 0.5; y < 40; y++) {
          final point = Offset(x, y);
          final distance = (point - cutout.center).distance;
          if ((distance - cutout.radius).abs() < 0.5) continue;
          expect(
            path.contains(point),
            oval.contains(point) && distance > cutout.radius,
            reason: '$point',
          );
        }
      }
    });

    test('rounds the corner where the bite meets an edge', () {
      final path = cutKeycap(Path()..addRect(keycap), keycap, const [
        KeyCutout(center: Offset(40, 40), radius: 12),
      ]);

      // Just outside the circle, at the tip it leaves on the bottom edge.
      expect(path.contains(const Offset(27.6, 39.8)), isFalse);
    });
  });
}
