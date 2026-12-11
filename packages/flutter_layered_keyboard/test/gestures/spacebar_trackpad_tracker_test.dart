import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/gestures/spacebar_trackpad_tracker.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  // This proves the pure conversion only: 60/120/240 Hz deltas representing
  // the same px/s normalise to the same 60 Hz-equivalent delta. The widget
  // test in space_bar_bug_test.dart proves the same property end-to-end with
  // timestamped pointer streams.
  group('normalizeTrackpadDeltaTo60Hz', () {
    const frame = Duration(microseconds: 16667);

    test('same px/s at 60, 120 and 240 Hz normalises identically', () {
      expect(
        normalizeTrackpadDeltaTo60Hz(
          deltaX: 10,
          sinceLastMove: const Duration(microseconds: 16667),
          frame: frame,
        ),
        closeTo(10, 0.02),
      );
      expect(
        normalizeTrackpadDeltaTo60Hz(
          deltaX: 5,
          sinceLastMove: const Duration(microseconds: 8333),
          frame: frame,
        ),
        closeTo(10, 0.02),
      );
      expect(
        normalizeTrackpadDeltaTo60Hz(
          deltaX: 2.5,
          sinceLastMove: const Duration(microseconds: 4167),
          frame: frame,
        ),
        closeTo(10, 0.02),
      );
    });

    test('missing intervals fall back to the slow tier', () {
      expect(normalizeTrackpadDeltaTo60Hz(deltaX: 30, sinceLastMove: null), 0);
      expect(
        normalizeTrackpadDeltaTo60Hz(deltaX: 30, sinceLastMove: Duration.zero),
        0,
      );
      final tracker = SpacebarTrackpadTracker()..start(0);
      final decision = tracker.decideMove(
        x: 30,
        velocityX: normalizeTrackpadDeltaTo60Hz(
          deltaX: 30,
          sinceLastMove: null,
        ),
      );
      expect(decision.jumpCount, 1, reason: 'no three-jump first event');
    });
  });

  group('SpacebarTrackpadTracker', () {
    test('exposes the 15px default threshold', () {
      expect(SpacebarTrackpadTracker.defaultThreshold, 15.0);
      expect(SpacebarTrackpadTracker().threshold, 15.0);
    });

    group('activation', () {
      test(
        'is inactive until start() and shouldActivate() crosses threshold',
        () {
          final tracker = SpacebarTrackpadTracker();

          expect(tracker.startX, 0);
          expect(tracker.isActivated, isFalse);

          tracker.start(100);
          expect(tracker.startX, 100);
          expect(tracker.isActivated, isFalse);

          expect(tracker.shouldActivate(114.9), isFalse);
          expect(tracker.shouldActivate(115), isFalse);
          expect(tracker.shouldActivate(115.1), isTrue);
          expect(tracker.shouldActivate(85), isFalse);
          expect(tracker.shouldActivate(84.9), isTrue);
          expect(tracker.shouldActivate(84), isTrue);
        },
      );

      test('activate() latches until start()/reset()', () {
        final tracker = SpacebarTrackpadTracker()..start(10);

        expect(tracker.isActivated, isFalse);
        tracker.activate();
        expect(tracker.isActivated, isTrue);

        tracker.start(50);
        expect(tracker.isActivated, isFalse);
        expect(tracker.startX, 50);

        tracker.activate();
        tracker.reset();
        expect(tracker.isActivated, isFalse);
        expect(tracker.startX, 0);
      });
    });

    group('decideMove velocity tiers', () {
      SpacebarMoveDecision decide({required double velocityX, double x = 200}) {
        final tracker = SpacebarTrackpadTracker()..start(0);
        return tracker.decideMove(x: x, velocityX: velocityX);
      }

      test('slow movement jumps one character', () {
        final decision = decide(velocityX: 0);

        expect(decision.shouldEmit, isTrue);
        expect(decision.jumpCount, 1);
        expect(decision.direction, 1);
      });

      test('velocity exactly 8.0 is still the slow tier', () {
        expect(decide(velocityX: 8.0).jumpCount, 1);
      });

      test('velocity above 8.0 jumps two characters', () {
        final decision = decide(velocityX: 8.01);

        expect(decision.shouldEmit, isTrue);
        expect(decision.jumpCount, 2);
      });

      test('velocity exactly 15.0 is still the medium tier', () {
        expect(decide(velocityX: 15.0).jumpCount, 2);
      });

      test('velocity above 15.0 jumps three characters', () {
        final decision = decide(velocityX: 15.01);

        expect(decision.shouldEmit, isTrue);
        expect(decision.jumpCount, 3);
      });

      test('fast tier raises the effective threshold to 1.5x', () {
        // 20px is past the normal 15px threshold but below 15 * 1.5 = 22.5.
        final slow = decide(velocityX: 0, x: 20);
        final fast = decide(velocityX: 16, x: 20);

        expect(slow.shouldEmit, isTrue);
        expect(slow.jumpCount, 1);

        expect(fast.shouldEmit, isFalse);
        expect(fast.jumpCount, 0);
        expect(fast.direction, 0);

        // Past the raised threshold it emits all three jumps.
        final fastPast = decide(velocityX: 16, x: 23);
        expect(fastPast.shouldEmit, isTrue);
        expect(fastPast.jumpCount, 3);
      });

      test('direction follows the sign of the delta', () {
        final tracker = SpacebarTrackpadTracker()..start(100);

        expect(tracker.decideMove(x: 200, velocityX: 0).direction, 1);
        expect(tracker.decideMove(x: 0, velocityX: 0).direction, -1);
      });

      test('sub-threshold movement emits nothing', () {
        final decision = decide(velocityX: 0, x: 15);

        expect(decision.shouldEmit, isFalse);
        expect(decision.jumpCount, 0);
        expect(decision.direction, 0);
      });

      test('decisions are value-comparable', () {
        final tracker = SpacebarTrackpadTracker()..start(0);

        expect(
          tracker.decideMove(x: 100, velocityX: 0),
          const SpacebarMoveDecision(
            jumpCount: 1,
            direction: 1,
            shouldEmit: true,
          ),
        );
        expect(
          tracker.decideMove(x: 100, velocityX: 0).hashCode,
          const SpacebarMoveDecision(
            jumpCount: 1,
            direction: 1,
            shouldEmit: true,
          ).hashCode,
        );
      });
    });

    group('anchor management', () {
      test('resetAnchor() re-bases subsequent deltas', () {
        final tracker = SpacebarTrackpadTracker()..start(0);

        expect(tracker.startX, 0);
        tracker.resetAnchor(100);
        expect(tracker.startX, 100);

        // Delta is now only 10px, so no move is emitted.
        expect(tracker.decideMove(x: 110, velocityX: 0).shouldEmit, isFalse);
      });
    });
  });

  // The file lock for this decomposition wave does not include a dedicated
  // popup-geometry test file, so the geometry-cache test is here.
  group('PopupGeometry caching in KeyGestureHandler', () {
    Widget wrap({
      required GlobalKey<State<KeyGestureHandler>> key,
      required LayeredKeyboardController controller,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: PopupOverlayManager(
              controller: controller,
              child: KeyGestureHandler(
                key: key,
                definition: const KeyBinding(
                  action: KeyboardAction.character('e'),
                  alternates: [
                    KeyAlternate(
                      action: KeyboardAction.character('é'),
                      label: 'é',
                    ),
                    KeyAlternate(
                      action: KeyboardAction.character('è'),
                      label: 'è',
                    ),
                  ],
                ),
                controller: controller,
                theme: KeyboardThemes.materialLight,
                scaleFactor: 1.0,
                builder: (_, _, _, _, _, _, slideProgress) => Container(
                  key: const Key('geometry-key'),
                  width: 48,
                  height: 48,
                  color: Colors.grey,
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('reuses one PopupGeometry across move updates and clears it '
        'on release', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);

      final key = GlobalKey<State<KeyGestureHandler>>();
      await tester.pumpWidget(wrap(key: key, controller: controller));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(AlternatePopup), findsOneWidget);

      final inspector = key.currentState as KeyGestureHandlerInspector;
      final cached = inspector.cachedPopupGeometry;
      expect(cached, isNotNull);

      await gesture.moveBy(const Offset(4, 0));
      await tester.pump();
      expect(inspector.cachedPopupGeometry, same(cached));

      await gesture.moveBy(const Offset(4, 0));
      await tester.pump();
      expect(inspector.cachedPopupGeometry, same(cached));

      await gesture.up();
      await tester.pump();
      expect(inspector.cachedPopupGeometry, isNull);
    });
  });
}
