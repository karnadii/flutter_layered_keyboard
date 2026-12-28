import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads an outline only through the public subclass fields, so it stops
/// compiling if one of them goes away.
String _describe(KeyGroupOutline outline) => switch (outline) {
  NoneKeyGroupOutline() => 'none',
  PlateKeyGroupOutline(:final shape, :final padding) =>
    'plate ${shape.runtimeType} $padding',
  HullKeyGroupOutline(:final padding) => 'hull $padding',
  UnionKeyGroupOutline(:final padding) => 'union $padding',
  _ => 'another outline',
};

void main() {
  group('KeyGroupOutline', () {
    test('can be pattern matched', () {
      const outlines = <KeyGroupOutline>[
        KeyGroupOutline.none(),
        KeyGroupOutline.plate(KeyShape.ellipse(), padding: 0.25),
        KeyGroupOutline.hull(),
        KeyGroupOutline.union(padding: 0.08),
      ];

      expect(outlines.map(_describe), [
        'none',
        'plate EllipseKeyShape 0.25',
        'hull null',
        'union 0.08',
      ]);
    });

    test('exposes the shape and padding of each variant', () {
      const outline = KeyGroupOutline.plate(
        KeyShape.roundedRectangle(radius: 0.4),
        padding: 0.1,
      );
      final matched = switch (outline) {
        PlateKeyGroupOutline(:final shape, :final padding) => (shape, padding),
        _ => fail('the plate outline matched another variant'),
      };
      expect(matched.$1, const KeyShape.roundedRectangle(radius: 0.4));
      expect(matched.$2, 0.1);
    });

    test('constructs each public subclass directly', () {
      const outlines = <KeyGroupOutline>[
        NoneKeyGroupOutline(),
        PlateKeyGroupOutline(KeyShape.stadium()),
        HullKeyGroupOutline(padding: 0.05),
        UnionKeyGroupOutline(),
      ];

      expect(outlines.map(_describe), [
        'none',
        'plate StadiumKeyShape 0.0',
        'hull 0.05',
        'union null',
      ]);
    });

    test('keeps value equality and the factory constructors', () {
      expect(const KeyGroupOutline.none(), const KeyGroupOutline.none());
      expect(const KeyGroupOutline.hull(), const KeyGroupOutline.hull());
      expect(
        const KeyGroupOutline.union(padding: 0.08),
        const KeyGroupOutline.union(padding: 0.08),
      );
      expect(
        const KeyGroupOutline.plate(KeyShape.ellipse()),
        isNot(const KeyGroupOutline.plate(KeyShape.ellipse(), padding: 0.1)),
      );
      expect(
        const KeyGroupOutline.plate(KeyShape.ellipse()),
        isNot(const KeyGroupOutline.none()),
      );
      expect(
        const KeyGroupOutline.hull(padding: 0.1),
        isNot(const KeyGroupOutline.union(padding: 0.1)),
      );
    });
  });
}
