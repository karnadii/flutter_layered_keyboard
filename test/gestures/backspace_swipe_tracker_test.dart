import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/gestures/backspace_swipe_tracker.dart';

void main() {
  group('BackspaceWordSwipeTracker', () {
    test('exposes the -30px default threshold', () {
      expect(BackspaceWordSwipeTracker.defaultThreshold, -30.0);
      expect(BackspaceWordSwipeTracker().threshold, -30.0);
    });

    test('starts inactive with the given anchor', () {
      final tracker = BackspaceWordSwipeTracker();

      expect(tracker.startX, 0);
      expect(tracker.isActivated, isFalse);

      tracker.start(120);
      expect(tracker.startX, 120);
      expect(tracker.isActivated, isFalse);
    });

    group('consumeDeleteWord', () {
      test('requires a strictly negative delta past the threshold', () {
        final tracker = BackspaceWordSwipeTracker()..start(100);

        // -29 and exactly -30 are both above threshold.
        expect(tracker.consumeDeleteWord(71), isFalse);
        expect(tracker.consumeDeleteWord(70), isFalse);
        expect(tracker.isActivated, isFalse);
        expect(tracker.startX, 100);

        // -31 crosses the threshold.
        expect(tracker.consumeDeleteWord(69), isTrue);
        expect(tracker.isActivated, isTrue);
        // Anchor was re-based to the consuming position.
        expect(tracker.startX, 69);
      });

      test('re-anchors so repeated swipes each need a fresh delta', () {
        final tracker = BackspaceWordSwipeTracker()..start(100);

        expect(tracker.consumeDeleteWord(69), isTrue); // delta -31, anchor 69
        expect(tracker.consumeDeleteWord(68), isFalse); // delta -1
        expect(tracker.consumeDeleteWord(40), isFalse); // delta -29
        expect(tracker.consumeDeleteWord(39), isFalse); // exactly -30
        expect(tracker.consumeDeleteWord(38), isTrue); // delta -31
      });
    });

    test('reset() clears activation and anchor', () {
      final tracker = BackspaceWordSwipeTracker()
        ..start(100)
        ..consumeDeleteWord(60);

      expect(tracker.isActivated, isTrue);
      expect(tracker.startX, 60);

      tracker.reset();

      expect(tracker.isActivated, isFalse);
      expect(tracker.startX, 0);
    });

    test('start() re-arms after an activation', () {
      final tracker = BackspaceWordSwipeTracker()
        ..start(100)
        ..consumeDeleteWord(60);

      expect(tracker.isActivated, isTrue);

      tracker.start(500);
      expect(tracker.isActivated, isFalse);
      expect(tracker.startX, 500);
      expect(tracker.consumeDeleteWord(469), isTrue);
    });
  });
}
