import 'package:flutter_layered_keyboard/src/devices/engines/scroll_axis_lock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScrollAxisLock', () {
    test('locks to the first dominant axis and drops the other', () {
      final lock = ScrollAxisLock();
      expect(lock.axis, isNull);
      final first = lock.filter(0, -6);
      expect(lock.axis, ScrollAxis.vertical);
      expect(first, (x: 0.0, y: -6.0));
      // Sideways wobble is dropped once the axis is locked.
      expect(lock.filter(3, 0), (x: 0.0, y: 0.0));
    });

    test('small motion before the lock is dropped', () {
      final lock = ScrollAxisLock();
      expect(lock.filter(0.4, 0), (x: 0.0, y: 0.0));
      expect(lock.axis, isNull);
      expect(lock.filter(0, 1), (x: 0.0, y: 1.0));
      expect(lock.axis, ScrollAxis.vertical);
    });

    test('a clear change of direction switches axis', () {
      final lock = ScrollAxisLock();
      lock.filter(0, -24);
      expect(lock.axis, ScrollAxis.vertical);
      // The other axis must clearly dominate: twice the locked travel plus
      // the reversal margin.
      lock.filter(10, 0);
      expect(lock.axis, ScrollAxis.vertical);
      final switched = lock.filter(100, 0);
      expect(lock.axis, ScrollAxis.horizontal);
      expect(switched, (x: 100.0, y: 0.0));
    });

    test('a reversal unlocks so the next motion picks again', () {
      final lock = ScrollAxisLock();
      lock.filter(0, -10);
      expect(lock.axis, ScrollAxis.vertical);
      // Coming back past the hysteresis clears the lock.
      lock.filter(0, 9);
      expect(lock.axis, isNull);
      lock.filter(6, 0);
      expect(lock.axis, ScrollAxis.horizontal);
    });

    test('reset forgets the lock', () {
      final lock = ScrollAxisLock();
      lock.filter(0, -20);
      lock.reset();
      expect(lock.axis, isNull);
      lock.filter(20, 0);
      expect(lock.axis, ScrollAxis.horizontal);
    });
  });
}
