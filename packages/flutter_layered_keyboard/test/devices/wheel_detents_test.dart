import 'package:flutter_layered_keyboard/src/devices/engines/wheel_detents.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WheelDetents', () {
    test('travel accumulates into fractional detents', () {
      final wheel = WheelDetents(detentPixels: 12);
      expect(wheel.add(6), (detents: 0.5, crossed: 0));
      expect(wheel.add(3), (detents: 0.25, crossed: 0));
      expect(wheel.fraction, closeTo(0.75, 1e-9));
      expect(wheel.wholeDetents, 0);
    });

    test('a whole detent is counted when it is crossed', () {
      final wheel = WheelDetents(detentPixels: 12);
      wheel.add(11);
      expect(wheel.add(1).crossed, 1);
      expect(wheel.wholeDetents, 1);
      expect(wheel.fraction, closeTo(0, 1e-9));

      wheel.add(12);
      expect(wheel.wholeDetents, 2);
      expect(wheel.fraction, closeTo(0, 1e-9));
    });

    test('several detents in one move are counted together', () {
      final wheel = WheelDetents(detentPixels: 10);
      expect(wheel.add(35).crossed, 3);
      expect(wheel.add(-45).crossed, -4);
      expect(wheel.wholeDetents, -1);
    });

    test('a direction change without a crossing counts nothing', () {
      final wheel = WheelDetents(detentPixels: 10);
      wheel.add(4);
      expect(wheel.add(-6).crossed, 0);
      expect(wheel.wholeDetents, 0);
      expect(wheel.fraction, closeTo(-0.2, 1e-9));
    });

    test('reset forgets the travel', () {
      final wheel = WheelDetents(detentPixels: 10);
      wheel.add(25);
      wheel.reset();
      expect(wheel.wholeDetents, 0);
      expect(wheel.fraction, 0);
      expect(wheel.add(5).crossed, 0);
    });

    test('ignores non-finite travel without corrupting state', () {
      final wheel = WheelDetents(detentPixels: 10);
      wheel.add(15);
      expect(wheel.add(double.nan), (detents: 0.0, crossed: 0));
      expect(wheel.add(double.infinity), (detents: 0.0, crossed: 0));
      expect(wheel.add(double.negativeInfinity), (detents: 0.0, crossed: 0));
      expect(wheel.wholeDetents, 1);
      expect(wheel.fraction, closeTo(0.5, 1e-9));
    });

    test('validate rejects a non-positive detent size', () {
      expect(WheelDetents(detentPixels: 12).validate, returnsNormally);
      expect(WheelDetents(detentPixels: 0).validate, throwsArgumentError);
      expect(WheelDetents(detentPixels: -1).validate, throwsArgumentError);
    });
  });
}
