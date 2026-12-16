import 'package:flutter_layered_keyboard/src/devices/engines/pointer_acceleration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PointerAccelerationCurve', () {
    const curve = PointerAccelerationCurve(threshold: 100, maxGain: 2);

    test('gains nothing below the threshold', () {
      expect(curve.gainFor(0), 1);
      expect(curve.gainFor(100), 1);
    });

    test('rises linearly to the maximum at twice the threshold', () {
      expect(curve.gainFor(150), closeTo(1.5, 1e-9));
      expect(curve.gainFor(200), closeTo(2, 1e-9));
      expect(curve.gainFor(1000), closeTo(2, 1e-9));
    });

    test('a zero threshold reaches the maximum at any speed', () {
      const instant = PointerAccelerationCurve(threshold: 0, maxGain: 3);
      expect(instant.gainFor(0), 1);
      expect(instant.gainFor(50), 3);
    });

    test('handles non-finite speeds safely', () {
      expect(curve.gainFor(double.nan), 1);
      expect(curve.gainFor(double.negativeInfinity), 1);
      expect(curve.gainFor(double.infinity), 2);
    });

    test('validates its options', () {
      expect(curve.validate, returnsNormally);
      expect(
        const PointerAccelerationCurve(threshold: -1, maxGain: 2).validate,
        throwsArgumentError,
      );
      expect(
        const PointerAccelerationCurve(threshold: 1, maxGain: 0.5).validate,
        throwsArgumentError,
      );
      expect(
        const PointerAccelerationCurve(
          threshold: double.nan,
          maxGain: 2,
        ).validate,
        throwsArgumentError,
      );
    });
  });
}
