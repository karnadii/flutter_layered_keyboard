import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

// The mode split is a compile-time property: `KeyboardSizing.stretched`
// takes no unit parameters and `KeyboardSizing.units` takes no stretched
// parameters, and neither concrete type has the other mode's fields or
// copyWith arguments. There is no shared constructor left to pass them
// to, so mixing the modes does not compile instead of being ignored.
void main() {
  group('StretchedKeyboardSizing', () {
    test('the factory makes a stretched sizing with the defaults', () {
      const StretchedKeyboardSizing sizing = StretchedKeyboardSizing();
      expect(const KeyboardSizing.stretched(), sizing);
      expect(sizing, isA<StretchedKeyboardSizing>());
      expect(sizing, isNot(isA<UnitKeyboardSizing>()));
      expect(sizing.width, isNull);
      expect(sizing.height, isNull);
      expect(sizing.bodyUnits, isNull);
      expect(sizing.minWidth, 320);
      expect(sizing.maxWidth, 960);
      expect(sizing.baseWidth, 400);
      expect(sizing.minScale, 0.85);
      expect(sizing.maxScale, 1.4);
      expect(sizing, const StretchedKeyboardSizing());
    });

    test('equality and hash code follow every field', () {
      const sizing = StretchedKeyboardSizing(
        width: 500,
        height: 200,
        bodyUnits: 4,
        minWidth: 300,
        maxWidth: 800,
        baseWidth: 450,
        minScale: 0.9,
        maxScale: 1.2,
      );
      expect(
        sizing,
        const KeyboardSizing.stretched(
          width: 500,
          height: 200,
          bodyUnits: 4,
          minWidth: 300,
          maxWidth: 800,
          baseWidth: 450,
          minScale: 0.9,
          maxScale: 1.2,
        ),
      );
      expect(sizing.hashCode, sizing.copyWith().hashCode);
      expect(sizing.copyWith(width: 501), isNot(sizing));
      expect(sizing.copyWith(height: 201), isNot(sizing));
      expect(sizing.copyWith(bodyUnits: 5), isNot(sizing));
      expect(sizing.copyWith(minWidth: 301), isNot(sizing));
      expect(sizing.copyWith(maxWidth: 801), isNot(sizing));
      expect(sizing.copyWith(baseWidth: 451), isNot(sizing));
      expect(sizing.copyWith(minScale: 0.91), isNot(sizing));
      expect(sizing.copyWith(maxScale: 1.21), isNot(sizing));
    });

    test('copyWith replaces, keeps and clears', () {
      const sizing = StretchedKeyboardSizing(
        width: 500,
        height: 200,
        bodyUnits: 4,
      );
      expect(sizing.copyWith(), sizing);
      expect(sizing.copyWith(width: 600).width, 600);
      expect(sizing.copyWith(width: 600).height, 200);
      expect(sizing.copyWith(width: null).width, isNull);
      expect(sizing.copyWith(height: null).height, isNull);
      expect(sizing.copyWith(bodyUnits: null).bodyUnits, isNull);
      expect(sizing.copyWith(minWidth: 300).minWidth, 300);
      expect(sizing.copyWith(minScale: 1).minScale, 1);
    });

    test('invalid sizes assert', () {
      expect(() => StretchedKeyboardSizing(bodyUnits: 0), throwsAssertionError);
      expect(() => StretchedKeyboardSizing(height: -1), throwsAssertionError);
    });
  });

  group('UnitKeyboardSizing', () {
    test('the factory makes a unit sizing with the defaults', () {
      const UnitKeyboardSizing sizing = UnitKeyboardSizing();
      expect(const KeyboardSizing.units(), sizing);
      expect(sizing, isA<UnitKeyboardSizing>());
      expect(sizing, isNot(isA<StretchedKeyboardSizing>()));
      expect(sizing.unitSize, isNull);
      expect(sizing.minUnitSize, 24);
      expect(sizing.maxUnitSize, 64);
      expect(sizing.unitAspectRatio, 1);
      expect(sizing.spacing, 0.05);
      expect(sizing.overflow, KeyboardUnitOverflow.scale);
      expect(sizing, const UnitKeyboardSizing());
    });

    test('equality and hash code follow every field', () {
      const sizing = UnitKeyboardSizing(
        unitSize: 40,
        minUnitSize: 20,
        maxUnitSize: 48,
        unitAspectRatio: 0.95,
        spacing: 0.1,
        overflow: KeyboardUnitOverflow.scroll,
      );
      expect(
        sizing,
        const KeyboardSizing.units(
          unitSize: 40,
          minUnitSize: 20,
          maxUnitSize: 48,
          unitAspectRatio: 0.95,
          spacing: 0.1,
          overflow: KeyboardUnitOverflow.scroll,
        ),
      );
      expect(sizing.hashCode, sizing.copyWith().hashCode);
      expect(sizing.copyWith(unitSize: 41), isNot(sizing));
      expect(sizing.copyWith(minUnitSize: 21), isNot(sizing));
      expect(sizing.copyWith(maxUnitSize: 49), isNot(sizing));
      expect(sizing.copyWith(unitAspectRatio: 0.96), isNot(sizing));
      expect(sizing.copyWith(spacing: 0.11), isNot(sizing));
      expect(
        sizing.copyWith(overflow: KeyboardUnitOverflow.scale),
        isNot(sizing),
      );
    });

    test('copyWith replaces, keeps and clears', () {
      const sizing = UnitKeyboardSizing(unitSize: 40, spacing: 0.1);
      expect(sizing.copyWith(), sizing);
      expect(sizing.copyWith(unitSize: 48).unitSize, 48);
      expect(sizing.copyWith(unitSize: 48).spacing, 0.1);
      expect(sizing.copyWith(unitSize: null).unitSize, isNull);
      expect(
        sizing.copyWith(unitSize: null).overflow,
        KeyboardUnitOverflow.scale,
      );
      expect(sizing.copyWith(minUnitSize: 20).minUnitSize, 20);
      expect(
        sizing.copyWith(overflow: KeyboardUnitOverflow.scroll).overflow,
        KeyboardUnitOverflow.scroll,
      );
    });

    test('invalid sizes assert', () {
      expect(() => UnitKeyboardSizing(unitSize: 0), throwsAssertionError);
      expect(() => UnitKeyboardSizing(minUnitSize: 0), throwsAssertionError);
      expect(
        () => UnitKeyboardSizing(minUnitSize: 48, maxUnitSize: 24),
        throwsAssertionError,
      );
      expect(
        () => UnitKeyboardSizing(unitAspectRatio: 0),
        throwsAssertionError,
      );
      expect(() => UnitKeyboardSizing(spacing: -0.1), throwsAssertionError);
    });
  });

  test('the two modes are never equal', () {
    expect(
      const KeyboardSizing.stretched(),
      isNot(const KeyboardSizing.units()),
    );
    expect(
      const KeyboardSizing.stretched(width: 500),
      isNot(const KeyboardSizing.units(unitSize: 500)),
    );
    // Switching on the type is exhaustive over the two modes.
    String describe(KeyboardSizing sizing) => switch (sizing) {
      StretchedKeyboardSizing() => 'stretched',
      UnitKeyboardSizing() => 'units',
    };
    expect(describe(const KeyboardSizing.stretched()), 'stretched');
    expect(describe(const KeyboardSizing.units()), 'units');
  });
}
