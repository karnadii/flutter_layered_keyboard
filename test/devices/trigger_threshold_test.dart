import 'package:flutter_layered_keyboard/src/devices/engines/trigger_threshold.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TriggerThreshold', () {
    test('presses at the threshold and releases below the band', () {
      const threshold = TriggerThreshold(threshold: 0.5, hysteresis: 0.05);
      expect(threshold.resolve(0.49, wasPressed: false), isFalse);
      expect(threshold.resolve(0.5, wasPressed: false), isTrue);

      // In the hysteresis band, the previous state holds.
      expect(threshold.resolve(0.47, wasPressed: true), isTrue);
      expect(threshold.resolve(0.45, wasPressed: true), isTrue);
      expect(threshold.resolve(0.44, wasPressed: true), isFalse);
    });

    test('without hysteresis it switches at the threshold', () {
      const threshold = TriggerThreshold(threshold: 0.3, hysteresis: 0);
      expect(threshold.resolve(0.3, wasPressed: false), isTrue);
      expect(threshold.resolve(0.29, wasPressed: true), isFalse);
    });

    test('validate rejects out-of-range options', () {
      expect(const TriggerThreshold().validate, returnsNormally);
      expect(
        const TriggerThreshold(threshold: 1.5).validate,
        throwsArgumentError,
      );
      expect(
        const TriggerThreshold(hysteresis: -0.1).validate,
        throwsArgumentError,
      );
    });
  });
}
