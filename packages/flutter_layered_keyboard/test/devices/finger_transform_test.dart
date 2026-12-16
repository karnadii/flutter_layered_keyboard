import 'dart:math' as math;

import 'package:flutter_layered_keyboard/src/devices/engines/finger_transform.dart';
import 'package:flutter_test/flutter_test.dart';

FingerTransform _twoFingers() =>
    FingerTransform()..start({1: (x: 0, y: 0), 2: (x: 100, y: 0)});

void main() {
  group('FingerTransform', () {
    test('measures travel without spread or rotation', () {
      final fingers = _twoFingers()
        ..move(1, 10, 20)
        ..move(2, 110, 20);
      expect(fingers.travel, (x: 10, y: 20));
      expect(fingers.scale, closeTo(1, 1e-9));
      expect(fingers.spread, closeTo(0, 1e-9));
      expect(fingers.rotation, closeTo(0, 1e-9));
    });

    test('measures scale and spread', () {
      final fingers = _twoFingers()
        ..move(1, -50, 0)
        ..move(2, 150, 0);
      expect(fingers.scale, closeTo(2, 1e-9));
      expect(fingers.spread, closeTo(100, 1e-9));
      expect(fingers.travel, (x: 0, y: 0));
    });

    test('adds up a clockwise turn past half a turn', () {
      final fingers = FingerTransform()
        ..start({1: (x: -50, y: 0), 2: (x: 50, y: 0)});
      for (var step = 1; step <= 27; step++) {
        final angle = step * 10 * math.pi / 180;
        final x = 50 * math.cos(angle);
        final y = 50 * math.sin(angle);
        fingers
          ..move(1, -x, -y)
          ..move(2, x, y);
      }
      expect(fingers.rotation, closeTo(1.5 * math.pi, 1e-6));
    });

    test('fingers in one spot keep the scale at 1', () {
      final fingers = FingerTransform()
        ..start({1: (x: 5, y: 5), 2: (x: 5, y: 5)})
        ..move(2, 50, 5);
      expect(fingers.scale, 1);
    });

    test('ignores a finger it does not measure', () {
      final fingers = _twoFingers()..move(9, 500, 500);
      expect(fingers.travel, (x: 0, y: 0));
      expect(fingers.fingerCount, 2);
    });

    test('handles non-finite coordinates without hanging', () {
      final fingers = _twoFingers()
        ..move(1, double.infinity, 0)
        ..move(2, double.nan, double.negativeInfinity);
      expect(fingers.rotation.isFinite, isTrue);
    });
  });

  group('classifyTwoFingers', () {
    test('is undecided within the slop', () {
      final fingers = _twoFingers()
        ..move(1, -4, 0)
        ..move(2, 104, 0);
      expect(classifyTwoFingers(fingers, slop: 18), isNull);
    });

    test('fingers that move one after the other scroll', () {
      final fingers = _twoFingers()..move(1, 24, 0);
      expect(classifyTwoFingers(fingers, slop: 18), isNull);
      fingers.move(2, 124, 0);
      expect(classifyTwoFingers(fingers, slop: 18), TwoFingerMotion.scroll);
    });

    test('fingers that move apart pinch', () {
      final fingers = _twoFingers()
        ..move(1, -12, 0)
        ..move(2, 112, 0);
      expect(classifyTwoFingers(fingers, slop: 18), TwoFingerMotion.pinch);
    });

    test('one finger pinches against a resting one after some moves', () {
      final fingers = _twoFingers();
      for (var step = 1; step <= 3; step++) {
        fingers.move(2, 100 + step * 10, 0);
        expect(classifyTwoFingers(fingers, slop: 18), isNull);
      }
      fingers.move(2, 140, 0);
      expect(classifyTwoFingers(fingers, slop: 18), TwoFingerMotion.pinch);
    });

    test('fingers that turn around each other rotate', () {
      final fingers = _twoFingers()
        ..move(1, 2, -14)
        ..move(2, 98, 14);
      expect(classifyTwoFingers(fingers, slop: 18), TwoFingerMotion.rotate);
    });
  });
}
