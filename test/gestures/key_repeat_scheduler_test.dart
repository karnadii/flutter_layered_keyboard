import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_repeat_scheduler.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_repeat_config.dart';

/// A config with a fixed cadence, so exact tick timing is easy to assert.
///
/// The first tick fires at [KeyboardRepeatConfig.initialDelay]. Every later tick
/// fires `interval` after the previous one, because
/// [KeyboardRepeatConfig.intervalForTick] is constant for this config
/// (`rampTicks = 0`).
KeyboardRepeatConfig _fixedConfig({
  Duration initialDelay = const Duration(milliseconds: 100),
  Duration interval = const Duration(milliseconds: 50),
}) {
  return KeyboardRepeatConfig(
    initialDelay: initialDelay,
    startInterval: interval,
    intervalStep: Duration.zero,
    rampTicks: 0,
    minInterval: interval,
  );
}

void main() {
  group('KeyRepeatScheduler', () {
    test('is idle before start', () {
      final scheduler = KeyRepeatScheduler(_fixedConfig(), () {});

      expect(scheduler.isRunning, isFalse);
      expect(scheduler.tickCount, 0);

      scheduler.dispose();
    });

    test('start() rejects an invalid config', () {
      final scheduler = KeyRepeatScheduler(
        const KeyboardRepeatConfig(initialDelay: Duration.zero),
        () {},
      );

      expect(scheduler.start, throwsAssertionError);
      expect(scheduler.isRunning, isFalse);
      expect(scheduler.tickCount, 0);

      scheduler.dispose();
    });

    test('does nothing until start() is called', () {
      fakeAsync((async) {
        var ticks = 0;
        final scheduler = KeyRepeatScheduler(_fixedConfig(), () => ticks++);

        async.elapse(const Duration(seconds: 5));

        expect(ticks, 0);
        expect(scheduler.isRunning, isFalse);
        expect(scheduler.tickCount, 0);

        scheduler.dispose();
      });
    });

    test('fires the first tick exactly at initialDelay', () {
      fakeAsync((async) {
        final observed = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(
          _fixedConfig(),
          () => observed.add(scheduler.tickCount),
        );

        scheduler.start();
        expect(scheduler.isRunning, isTrue);

        async.elapse(const Duration(milliseconds: 99));
        expect(observed, isEmpty);
        expect(scheduler.tickCount, 0);

        async.elapse(const Duration(milliseconds: 1));
        expect(observed, [1]);
        expect(scheduler.tickCount, 1);

        // The next tick is intervalForTick(1) = 50 ms after the first tick.
        async.elapse(const Duration(milliseconds: 49));
        expect(observed, [1]);
        async.elapse(const Duration(milliseconds: 1));
        expect(observed, [1, 2]);

        scheduler.dispose();
      });
    });

    test('uses intervalForTick for subsequent ticks', () {
      fakeAsync((async) {
        final observed = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(
          _fixedConfig(),
          () => observed.add(scheduler.tickCount),
        );

        scheduler.start();

        async.elapse(const Duration(milliseconds: 100)); // tick 1: initialDelay
        async.elapse(
          const Duration(milliseconds: 50),
        ); // tick 2: intervalForTick(1)
        async.elapse(
          const Duration(milliseconds: 50),
        ); // tick 3: intervalForTick(2)
        expect(observed, [1, 2, 3]);

        // 1 ms short of the next 50ms interval (tick 4).
        async.elapse(const Duration(milliseconds: 49));
        expect(observed, [1, 2, 3]);

        async.elapse(const Duration(milliseconds: 1));
        expect(observed, [1, 2, 3, 4]);

        async.elapse(const Duration(milliseconds: 50));
        expect(observed, [1, 2, 3, 4, 5]);

        scheduler.dispose();
      });
    });

    test('reads the ramp from the provided config', () {
      fakeAsync((async) {
        final observed = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(
          const KeyboardRepeatConfig(
            initialDelay: Duration(milliseconds: 10),
            startInterval: Duration(milliseconds: 80),
            intervalStep: Duration(milliseconds: 5),
            rampTicks: 10,
            minInterval: Duration(milliseconds: 30),
          ),
          () => observed.add(scheduler.tickCount),
        );

        scheduler.start();

        // Tick 1 at initialDelay (10ms). The gap to tick 2 is
        // intervalForTick(1) = 80 - 5 = 75ms, then 70ms, 65ms, ...
        async.elapse(const Duration(milliseconds: 10));
        expect(observed, [1]);
        async.elapse(const Duration(milliseconds: 75));
        expect(observed, [1, 2]);
        async.elapse(const Duration(milliseconds: 70));
        expect(observed, [1, 2, 3]);

        scheduler.dispose();
      });
    });

    test('covers the full default ramp and steady interval', () {
      fakeAsync((async) {
        final times = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(
          const KeyboardRepeatConfig(),
          () => times.add(async.elapsed.inMilliseconds),
        );

        scheduler.start();

        // Tick 1 fires at initialDelay (300ms). The gap from tick N to tick
        // N+1 is intervalForTick(N): 75, 70, 65, ... down to the 30ms floor.
        // Ticks 11+ stay at 30ms (the minInterval).
        const expected = <int>[
          300, // tick 1: initialDelay
          375, // tick 2: +intervalForTick(1) = 75
          445, // tick 3: +70
          510, // tick 4: +65
          570, // tick 5: +60
          625, // tick 6: +55
          675, // tick 7: +50
          720, // tick 8: +45
          760, // tick 9: +40
          795, // tick 10: +35
          825, // tick 11: +30
          855, // tick 12: +30 (minInterval)
          885, // tick 13: +30 (minInterval)
        ];
        for (var i = 0; i < expected.length; i++) {
          final previous = i == 0 ? 0 : expected[i - 1];
          async.elapse(Duration(milliseconds: expected[i] - previous - 1));
          expect(
            times,
            hasLength(i),
            reason: 'no early tick before ${expected[i]}ms',
          );
          async.elapse(const Duration(milliseconds: 1));
          expect(
            times,
            hasLength(i + 1),
            reason: 'tick ${i + 1} at ${expected[i]}ms',
          );
        }
        expect(times, expected);
        expect(scheduler.tickCount, expected.length);

        scheduler.dispose();
      });
    });

    test('stop() cancels the timer and resets the tick count', () {
      fakeAsync((async) {
        var ticks = 0;
        final scheduler = KeyRepeatScheduler(_fixedConfig(), () => ticks++);

        scheduler.start();
        async.elapse(const Duration(milliseconds: 50));
        expect(scheduler.tickCount, 0);

        scheduler.stop();
        expect(scheduler.isRunning, isFalse);
        expect(scheduler.tickCount, 0);

        async.elapse(const Duration(seconds: 10));
        expect(ticks, 0);
      });
    });

    test('stop() from inside onTick prevents later ticks', () {
      fakeAsync((async) {
        final times = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(_fixedConfig(), () {
          times.add(async.elapsed.inMilliseconds);
          if (scheduler.tickCount == 2) scheduler.stop();
        });

        scheduler.start();
        async.elapse(const Duration(seconds: 5));

        expect(times, [100, 150]);
        expect(scheduler.isRunning, isFalse);
        expect(scheduler.tickCount, 0);

        scheduler.dispose();
      });
    });

    test('start() after stop() restarts the sequence from tick 1', () {
      fakeAsync((async) {
        final observed = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(
          _fixedConfig(),
          () => observed.add(scheduler.tickCount),
        );

        scheduler.start();
        async.elapse(const Duration(milliseconds: 250));
        expect(observed, [1, 2, 3, 4]);

        scheduler.stop();
        scheduler.start();
        expect(scheduler.tickCount, 0);

        async.elapse(const Duration(milliseconds: 150));
        expect(observed, [1, 2, 3, 4, 1, 2]);

        scheduler.dispose();
      });
    });

    test('start() while running cancels the in-flight timer', () {
      fakeAsync((async) {
        final times = <int>[];
        late final KeyRepeatScheduler scheduler;
        scheduler = KeyRepeatScheduler(_fixedConfig(), () {
          times.add(async.elapsed.inMilliseconds);
        });

        scheduler.start();
        async.elapse(const Duration(milliseconds: 100)); // tick 1
        expect(times, [100]);

        // Restart 25 ms into the gap after tick 1: the pending timer must be
        // cancelled and the initial delay measured from this call.
        scheduler.start();
        expect(scheduler.tickCount, 0);
        async.elapse(const Duration(milliseconds: 99));
        expect(times, [100]);
        async.elapse(const Duration(milliseconds: 1));
        expect(times, [100, 200]);

        scheduler.dispose();
      });
    });

    test(
      'onTick can read tickCount to drive every-third-tick side effects',
      () {
        fakeAsync((async) {
          final thirdTicks = <int>[];
          late final KeyRepeatScheduler scheduler;
          scheduler = KeyRepeatScheduler(_fixedConfig(), () {
            if (scheduler.tickCount % 3 == 0) {
              thirdTicks.add(scheduler.tickCount);
            }
          });

          scheduler.start();
          async.elapse(const Duration(milliseconds: 100 + 50 * 7));

          expect(thirdTicks, [3, 6]);

          scheduler.dispose();
        });
      },
    );

    test('dispose() cancels an in-flight timer', () {
      fakeAsync((async) {
        var ticks = 0;
        final scheduler = KeyRepeatScheduler(_fixedConfig(), () => ticks++);

        scheduler.start();
        async.elapse(const Duration(milliseconds: 100));
        expect(ticks, 1);

        scheduler.dispose();
        expect(scheduler.isRunning, isFalse);

        async.elapse(const Duration(seconds: 10));
        expect(ticks, 1);
      });
    });

    test('dispose() before the first tick prevents any tick', () {
      fakeAsync((async) {
        var ticks = 0;
        final scheduler = KeyRepeatScheduler(_fixedConfig(), () => ticks++);

        scheduler.start();
        async.elapse(const Duration(milliseconds: 50));
        scheduler.dispose();

        async.elapse(const Duration(seconds: 10));
        expect(ticks, 0);
        expect(scheduler.isRunning, isFalse);
        expect(scheduler.tickCount, 0);
      });
    });
  });
}
