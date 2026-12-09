import 'dart:math' as math;

import 'package:flutter_layered_keyboard/src/devices/engines/pointing_stick_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PointingStickCurve', () {
    test('nothing moves inside the dead zone', () {
      const curve = PointingStickCurve();
      expect(curve.speedFor(0), 0);
      expect(curve.speedFor(1), 0);
      expect(curve.speedFor(1.5), 0, reason: 'the edge is still no motion');
      expect(curve.speedFor(1.6), 60);
    });

    test('the plateau is constant speed', () {
      const curve = PointingStickCurve();
      expect(curve.speedFor(2), 60);
      expect(curve.speedFor(4), 60);
      expect(curve.speedFor(6), 60);
    });

    test('the ramp follows the exponent up to the cap', () {
      const curve = PointingStickCurve();
      final t = (23 - 6) / (40 - 6);
      expect(
        curve.speedFor(23),
        closeTo(60 + (1500 - 60) * math.pow(t, 1.6), 1e-9),
      );
      expect(curve.speedFor(40), 1500);
      expect(curve.speedFor(400), 1500, reason: 'the cap holds');
    });

    test('speed never decreases with force', () {
      const curve = PointingStickCurve();
      var previous = 0.0;
      for (var force = 0.0; force <= 80; force += 0.25) {
        final speed = curve.speedFor(force);
        expect(speed, greaterThanOrEqualTo(previous), reason: 'at $force');
        previous = speed;
      }
    });

    test('a negative force has the speed of its length', () {
      const curve = PointingStickCurve();
      expect(curve.speedFor(-10), curve.speedFor(10));
    });

    test('the presets are ordered from precise to fast', () {
      for (final force in const [0.0, 1.0, 3.0, 5.0, 10.0, 20.0, 40.0, 100.0]) {
        expect(
          PointingStickCurve.precise.speedFor(force),
          lessThanOrEqualTo(PointingStickCurve.standard.speedFor(force)),
          reason: 'precise at $force',
        );
        expect(
          PointingStickCurve.standard.speedFor(force),
          lessThanOrEqualTo(PointingStickCurve.fast.speedFor(force)),
          reason: 'fast at $force',
        );
      }
    });

    test('presets compare by value', () {
      expect(const PointingStickCurve(), PointingStickCurve.standard);
      expect(PointingStickCurve.precise, isNot(PointingStickCurve.standard));
      expect(
        const PointingStickCurve(maxSpeed: 900).hashCode,
        const PointingStickCurve(maxSpeed: 900).hashCode,
      );
    });

    test('validate rejects out-of-range options', () {
      expect(const PointingStickCurve().validate, returnsNormally);
      expect(
        const PointingStickCurve(deadZone: -1).validate,
        throwsArgumentError,
      );
      expect(
        const PointingStickCurve(plateauEnd: 1).validate,
        throwsArgumentError,
      );
      expect(
        const PointingStickCurve(rampEnd: 2).validate,
        throwsArgumentError,
      );
      expect(
        const PointingStickCurve(rampExponent: 0).validate,
        throwsArgumentError,
      );
      expect(
        const PointingStickCurve(maxSpeed: 1).validate,
        throwsArgumentError,
      );
      expect(
        const PointingStickCurve(plateauSpeed: -1).validate,
        throwsArgumentError,
      );
    });
  });

  group('NegativeInertiaFilter', () {
    test('a factor of 0 is the identity', () {
      final filter = NegativeInertiaFilter();
      expect(filter.apply(3, -4, const Duration(milliseconds: 8)), (
        x: 3.0,
        y: -4.0,
      ));
      expect(filter.apply(10, 0, const Duration(milliseconds: 8)), (
        x: 10.0,
        y: 0.0,
      ));
    });

    test('a rising force is boosted and a falling one braked', () {
      final filter = NegativeInertiaFilter(factor: 0.01);
      filter.apply(10, 0, const Duration(milliseconds: 8));
      final rising = filter.apply(20, 0, const Duration(milliseconds: 8));
      expect(rising.x, greaterThan(20));

      final falling = filter.apply(10, 0, const Duration(milliseconds: 8));
      expect(falling.x, lessThan(10));
    });

    test('the output never flips sign against the filtered force', () {
      final filter = NegativeInertiaFilter(factor: 1);
      filter.apply(10, 10, const Duration(milliseconds: 8));
      for (var i = 0; i < 5; i++) {
        final sample = filter.apply(0, 0, const Duration(milliseconds: 8));
        expect(sample.x, greaterThanOrEqualTo(0));
        expect(sample.y, greaterThanOrEqualTo(0));
      }

      final negative = NegativeInertiaFilter(factor: 1);
      negative.apply(-10, -10, const Duration(milliseconds: 8));
      for (var i = 0; i < 5; i++) {
        final sample = negative.apply(0, 0, const Duration(milliseconds: 8));
        expect(sample.x, lessThanOrEqualTo(0));
        expect(sample.y, lessThanOrEqualTo(0));
      }
    });

    test('reset forgets the samples', () {
      final filter = NegativeInertiaFilter(factor: 0.01);
      filter.apply(10, 0, const Duration(milliseconds: 8));
      filter.reset();
      expect(filter.apply(5, 0, const Duration(milliseconds: 8)), (
        x: 5.0,
        y: 0.0,
      ));
    });

    test('validate rejects out-of-range options', () {
      expect(NegativeInertiaFilter().validate, returnsNormally);
      expect(NegativeInertiaFilter(factor: -1).validate, throwsArgumentError);
      expect(NegativeInertiaFilter(smoothing: 0).validate, throwsArgumentError);
      expect(NegativeInertiaFilter(smoothing: 2).validate, throwsArgumentError);
    });
  });
}
