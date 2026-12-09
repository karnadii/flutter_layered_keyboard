import 'package:flutter_layered_keyboard/src/devices/engines/swipe_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SwipeDetector', () {
    test('reports the mean travel direction once', () {
      final detector = SwipeDetector(threshold: 48)
        ..start(1, 0, 0)
        ..start(2, 10, 0);
      expect(detector.fingerCount, 2);

      detector
        ..move(1, 0, -50)
        ..move(2, 10, -50);
      expect(detector.update(), SwipeDirection.up);
      expect(detector.hasFired, isTrue);

      detector
        ..move(1, 0, -60)
        ..move(2, 10, -60);
      expect(detector.update(), isNull);
    });

    test('fingers that spread apart do not swipe', () {
      final detector = SwipeDetector(threshold: 48)
        ..start(1, 0, 0)
        ..start(2, 100, 0);
      detector
        ..move(1, -100, 0)
        ..move(2, 200, 0);
      expect(detector.update(), isNull);
    });

    test('picks the dominant axis', () {
      final detector = SwipeDetector(threshold: 48)..start(1, 0, 0);
      detector.move(1, 60, 20);
      expect(detector.update(), SwipeDirection.right);
    });

    test('reports each direction', () {
      for (final (dx, dy, expected) in [
        (0.0, -60.0, SwipeDirection.up),
        (0.0, 60.0, SwipeDirection.down),
        (-60.0, 0.0, SwipeDirection.left),
        (60.0, 0.0, SwipeDirection.right),
      ]) {
        final detector = SwipeDetector(threshold: 48)..start(1, 0, 0);
        detector.move(1, dx, dy);
        expect(detector.update(), expected);
      }
    });

    test('reset starts a new gesture', () {
      final detector = SwipeDetector(threshold: 10)..start(1, 0, 0);
      detector.move(1, 20, 0);
      expect(detector.update(), SwipeDirection.right);
      detector.reset();
      expect(detector.hasFired, isFalse);
      detector.start(2, 0, 0);
      detector.move(2, 0, -20);
      expect(detector.update(), SwipeDirection.up);
    });

    test('an ended finger no longer counts', () {
      final detector = SwipeDetector(threshold: 48)
        ..start(1, 0, 0)
        ..start(2, 100, 0);
      detector.end(2);
      detector.move(1, 0, -60);
      expect(detector.update(), SwipeDirection.up);
    });
  });
}
