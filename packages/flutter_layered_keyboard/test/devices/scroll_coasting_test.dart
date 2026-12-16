import 'package:flutter_layered_keyboard/src/devices/engines/scroll_coasting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScrollCoasting', () {
    test('keeps moving and slows down each tick', () {
      final coasting = ScrollCoasting(decay: 0.5, stopSpeed: 1);
      coasting.start(velocityX: 1000, velocityY: 0);
      expect(coasting.isActive, isTrue);

      final first = coasting.step();
      final second = coasting.step();
      expect(first.x, greaterThan(0));
      expect(second.x, lessThan(first.x));
      expect(coasting.speed, lessThan(1000));
    });

    test('stops under the stop speed', () {
      final coasting = ScrollCoasting(decay: 0.5, stopSpeed: 100);
      coasting.start(velocityX: 120, velocityY: 0);
      // 120 * 0.5 = 60, under the stop speed.
      coasting.step();
      expect(coasting.isActive, isFalse);
      expect(coasting.step(), (x: 0.0, y: 0.0));
    });

    test('a start under the stop speed does nothing', () {
      final coasting = ScrollCoasting(stopSpeed: 100);
      coasting.start(velocityX: 10, velocityY: 0);
      expect(coasting.isActive, isFalse);
    });

    test('stop ends it at once', () {
      final coasting = ScrollCoasting();
      coasting.start(velocityX: 1000, velocityY: 500);
      expect(coasting.isActive, isTrue);
      coasting.stop();
      expect(coasting.isActive, isFalse);
      expect(coasting.step(), (x: 0.0, y: 0.0));
    });

    test('ignores non-finite or overflow velocities on start', () {
      final coasting = ScrollCoasting();
      coasting.start(velocityX: double.nan, velocityY: 100);
      expect(coasting.isActive, isFalse);

      coasting.start(velocityX: double.infinity, velocityY: 0);
      expect(coasting.isActive, isFalse);

      coasting.start(velocityX: 1e200, velocityY: 1e200);
      expect(coasting.isActive, isFalse);
    });

    test('validates its options', () {
      expect(ScrollCoasting().validate, returnsNormally);
      expect(ScrollCoasting(decay: 1).validate, throwsArgumentError);
      expect(ScrollCoasting(decay: -0.1).validate, throwsArgumentError);
      expect(ScrollCoasting(stopSpeed: -1).validate, throwsArgumentError);
      expect(ScrollCoasting(tick: Duration.zero).validate, throwsArgumentError);
    });
  });
}
