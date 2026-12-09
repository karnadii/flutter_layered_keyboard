import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FakeEmulationScheduler', () {
    test('starts at the given time and advances by hand', () {
      final fake = FakeEmulationScheduler(start: const Duration(seconds: 1));
      expect(fake.now, const Duration(seconds: 1));

      fake.advance(const Duration(milliseconds: 250));

      expect(fake.now, const Duration(seconds: 1, milliseconds: 250));
    });

    test('fires due callbacks in time order', () {
      final fake = FakeEmulationScheduler();
      final fired = <String>[];
      fake.schedule(const Duration(milliseconds: 20), () => fired.add('b'));
      fake.schedule(const Duration(milliseconds: 10), () => fired.add('a'));
      fake.schedule(const Duration(milliseconds: 20), () => fired.add('c'));

      fake.advance(const Duration(milliseconds: 15));
      expect(fired, ['a']);

      fake.advance(const Duration(milliseconds: 5));
      expect(fired, ['a', 'b', 'c']);
    });

    test('fires callbacks scheduled while advancing when they are due', () {
      final fake = FakeEmulationScheduler();
      final fired = <String>[];
      fake.schedule(const Duration(milliseconds: 10), () {
        fired.add('outer');
        fake.schedule(Duration.zero, () => fired.add('now'));
        fake.schedule(
          const Duration(milliseconds: 5),
          () => fired.add('later'),
        );
      });

      fake.advance(const Duration(milliseconds: 10));
      expect(fired, ['outer', 'now']);

      fake.advance(const Duration(milliseconds: 5));
      expect(fired, ['outer', 'now', 'later']);
    });

    test('cancelled callbacks do not fire', () {
      final fake = FakeEmulationScheduler();
      var fired = false;
      final timer = fake.schedule(
        const Duration(milliseconds: 10),
        () => fired = true,
      );

      expect(timer.isActive, isTrue);
      timer.cancel();
      expect(timer.isActive, isFalse);
      fake.advance(const Duration(milliseconds: 20));

      expect(fired, isFalse);
    });

    test('now is the due time while a callback runs', () {
      final fake = FakeEmulationScheduler();
      final seen = <Duration>[];
      fake.schedule(const Duration(milliseconds: 10), () => seen.add(fake.now));
      fake.schedule(const Duration(milliseconds: 20), () => seen.add(fake.now));

      fake.advance(const Duration(milliseconds: 30));

      expect(seen, [
        const Duration(milliseconds: 10),
        const Duration(milliseconds: 20),
      ]);
      expect(fake.now, const Duration(milliseconds: 30));
    });

    test('rejects a negative advance', () {
      final fake = FakeEmulationScheduler();
      expect(
        () => fake.advance(const Duration(milliseconds: -1)),
        throwsArgumentError,
      );
    });
  });
}
