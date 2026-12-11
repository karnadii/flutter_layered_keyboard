import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/controller/layered_keyboard_controller.dart';
import 'package:flutter_layered_keyboard/src/models/key_binding.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_action.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_keymap.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_layer.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart';
import 'package:flutter_layered_keyboard/src/theme/keyboard_theme.dart';
import 'package:flutter_layered_keyboard/src/models/layered_keyboard_event.dart';
import 'package:flutter_layered_keyboard/src/controller/text_input_handler.dart';

import '../controller/apply_event.dart';

void main() {
  group('spacebar gestures', () {
    late LayeredKeyboardController controller;
    late TextInputHandler handler;
    int spaceTapCount = 0;
    int leftArrowCount = 0;
    int rightArrowCount = 0;
    String currentText = '';
    int cursorPosition = 5;

    setUp(() {
      final layer = KeyboardLayer.rows('default', []);
      final keymap = KeyboardKeymap(
        name: 'test',
        layers: {'default': layer},
        defaultLayerName: 'default',
      );

      controller = LayeredKeyboardController(keymap: keymap);
      handler = TextInputHandler(enableDoubleSpacePeriod: true);
      spaceTapCount = 0;
      leftArrowCount = 0;
      rightArrowCount = 0;
      currentText = 'Hello';
      cursorPosition = 5;

      controller.addKeyEventListener((event) {
        if (event.type == LayeredKeyboardEventType.keyTap) {
          if (event.key.action is SpaceAction) {
            spaceTapCount++;
            final result = handler.applyEvent(
              currentText,
              event,
              cursorPosition: cursorPosition,
            );
            currentText = result.text;
            cursorPosition = result.cursorPosition;
          } else if (event.key.action is ArrowLeftAction) {
            leftArrowCount++;
          } else if (event.key.action is ArrowRightAction) {
            rightArrowCount++;
          }
        }
      });
    });

    const theme = KeyboardTheme(
      backgroundColor: Colors.black,
      keyColor: Colors.grey,
      keyPressedColor: Colors.white,
      textColor: Colors.black,
    );

    Widget buildKey() {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: PopupOverlayManager(
              controller: controller,
              child: KeyGestureHandler(
                definition: const KeyBinding(action: KeyboardAction.space()),
                controller: controller,
                theme: theme,
                scaleFactor: 1.0,
                builder:
                    (
                      context,
                      isPressed,
                      isLongPressing,
                      highlightedIndex,
                      isHovered,
                      isSpacebarTrackpad,
                      slideProgress,
                    ) {
                      return Container(
                        width: 100,
                        height: 100,
                        color: Colors.blue,
                      );
                    },
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('Long press on space does not register a dot', (tester) async {
      await tester.pumpWidget(buildKey());

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Container)),
      );

      // Hold for 700ms (LongPress activates at 500ms)
      await tester.pump(const Duration(milliseconds: 700));

      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        spaceTapCount,
        0,
        reason: 'Long press should not trigger any keyTap events',
      );
      expect(currentText, 'Hello', reason: 'Text should not have changed');
    });

    testWidgets('Long press and drag on space triggers navigation', (
      tester,
    ) async {
      await tester.pumpWidget(buildKey());

      final center = tester.getCenter(find.byType(Container));
      final gesture = await tester.startGesture(center);

      // Hold for 700ms to trigger long press (LongPress activates at ~500ms)
      await tester.pump(const Duration(milliseconds: 700));

      // First drag activates trackpad mode (crosses threshold) and re-bases
      // the anchor to its end position.
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();

      // Second drag must cross a fresh full threshold from the re-based
      // anchor before it can emit a navigation event.
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();

      await gesture.up();
      await tester.pumpAndSettle();

      // Should have triggered at least one navigation event
      expect(
        rightArrowCount + leftArrowCount,
        greaterThan(0),
        reason: 'Long press trackpad should trigger arrow navigation',
      );
      expect(
        spaceTapCount,
        0,
        reason: 'Long press should not trigger space tap',
      );
    });

    testWidgets('sub-slop nudge activates trackpad without a space tap', (
      tester,
    ) async {
      await tester.pumpWidget(buildKey());
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Container)),
      );
      await tester.pump(const Duration(milliseconds: 16));

      // 15.5 px crosses the 15 px activation threshold but stays inside
      // Flutter's 18 px touch slop, so the tap recognizer would still fire.
      await gesture.moveBy(const Offset(15.5, 0));
      await tester.pump();

      // The anchor was re-based on activation: 0.5 px of jitter must not
      // immediately emit a cursor move.
      await gesture.moveBy(const Offset(0.5, 0));
      await tester.pump();
      expect(
        rightArrowCount + leftArrowCount,
        0,
        reason: 'no cursor move until a fresh full threshold is crossed',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        spaceTapCount,
        0,
        reason: 'trackpad activation must suppress the sub-slop space tap',
      );
    });

    testWidgets('trackpad emits after a fresh threshold past activation', (
      tester,
    ) async {
      await tester.pumpWidget(buildKey());
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Container)),
      );
      await tester.pump(const Duration(milliseconds: 16));

      await gesture.moveBy(const Offset(15.5, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(0.5, 0));
      await tester.pump();
      expect(rightArrowCount + leftArrowCount, 0);

      // A full threshold past the re-based anchor moves the cursor. The move
      // lands in the fast velocity tier, which raises the effective threshold
      // to 1.5x, so move 24 px.
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();
      expect(rightArrowCount, greaterThan(0));
      expect(leftArrowCount, 0);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(spaceTapCount, 0);
    });

    testWidgets('equal physical swipes at 60/120/240 Hz emit the same '
        'number of cursor moves', (tester) async {
      Future<int> runStream(
        WidgetTester tester, {
        required double step,
        required Duration interval,
        required int count,
      }) async {
        await tester.pumpWidget(buildKey());
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(Container)),
        );
        await tester.pump(const Duration(milliseconds: 16));
        // TestGesture.moveBy defaults to a zero timeStamp, so supply real
        // timestamps to model the sampling rate.
        var timestamp = const Duration(milliseconds: 16);
        await gesture.moveBy(const Offset(20, 0), timeStamp: timestamp);
        await tester.pump();
        rightArrowCount = 0;
        for (var i = 0; i < count; i++) {
          timestamp += interval;
          await gesture.moveBy(Offset(step, 0), timeStamp: timestamp);
          await tester.pump();
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(
          spaceTapCount,
          0,
          reason: 'trackpad activation suppresses space',
        );
        return rightArrowCount;
      }

      // All three streams cover 120 logical px in 192 ms (~625 px/s).
      // Only the sampling rate differs: 10 px x 12, 5 px x 24, 2.5 px x 48.
      final at60 = await runStream(
        tester,
        step: 10,
        interval: const Duration(milliseconds: 16),
        count: 12,
      );
      final at120 = await runStream(
        tester,
        step: 5,
        interval: const Duration(milliseconds: 8),
        count: 24,
      );
      final at240 = await runStream(
        tester,
        step: 2.5,
        interval: const Duration(milliseconds: 4),
        count: 48,
      );

      expect(at60, greaterThan(0));
      expect(at120, at60, reason: 'distance, not event count, drives emission');
      expect(at240, at60, reason: 'distance, not event count, drives emission');
    });

    testWidgets('vertical drag before trackpad activation cancels the press', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'space-drag-off',
          defaultLayerName: 'default',
          layers: {'default': KeyboardLayer.rows('default', [])},
        ),
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PopupOverlayManager(
                controller: c,
                child: KeyGestureHandler(
                  definition: const KeyBinding(action: KeyboardAction.space()),
                  controller: c,
                  theme: theme,
                  scaleFactor: 1.0,
                  builder:
                      (
                        context,
                        isPressed,
                        isLongPressing,
                        highlightedIndex,
                        isHovered,
                        isSpacebarTrackpad,
                        slideProgress,
                      ) {
                        pressed = isPressed;
                        return Container(
                          width: 100,
                          height: 100,
                          color: Colors.blue,
                        );
                      },
                ),
              ),
            ),
          ),
        ),
      );

      // Press near the top edge then drag vertically: no horizontal movement
      // means trackpad activation never happens.
      final center = tester.getCenter(find.byType(KeyGestureHandler));
      final gesture = await tester.startGesture(center.translate(0, -48));
      await tester.pump(const Duration(milliseconds: 16));
      expect(pressed, isTrue);

      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      expect(pressed, isFalse, reason: 'drag-off clears the pressed visual');

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        events.where(
          (e) =>
              e.type == LayeredKeyboardEventType.keyTap &&
              e.key.action is SpaceAction,
        ),
        isEmpty,
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });

    testWidgets('Quick tap on space registers a space', (tester) async {
      await tester.pumpWidget(buildKey());

      await tester.tap(find.byType(Container));
      await tester.pumpAndSettle();

      expect(spaceTapCount, 1);
      expect(currentText, 'Hello ');
    });

    testWidgets('Double tap on space registers a dot', (tester) async {
      await tester.pumpWidget(buildKey());

      // First tap
      await tester.tap(find.byType(Container));
      await tester.pump(const Duration(milliseconds: 100));

      // Second tap
      await tester.tap(find.byType(Container));
      await tester.pumpAndSettle();

      expect(spaceTapCount, 2);
      expect(currentText, 'Hello. ');
    });

    testWidgets('backspace word swipe emits deleteWord and no backspace tap', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'backspace',
          defaultLayerName: 'default',
          layers: {'default': KeyboardLayer.rows('default', [])},
        ),
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PopupOverlayManager(
                controller: c,
                child: KeyGestureHandler(
                  definition: const KeyBinding(
                    action: KeyboardAction.backspace(),
                  ),
                  controller: c,
                  theme: theme,
                  scaleFactor: 1.0,
                  builder:
                      (
                        context,
                        isPressed,
                        isLongPressing,
                        highlightedIndex,
                        isHovered,
                        isSpacebarTrackpad,
                        slideProgress,
                      ) {
                        return Container(
                          width: 100,
                          height: 100,
                          color: Colors.blue,
                        );
                      },
                ),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final keyDowns = events
          .where((e) => e.type == LayeredKeyboardEventType.keyDown)
          .toList();
      final keyUps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .toList();
      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();

      expect(keyDowns, hasLength(1));
      expect(keyDowns.single.key.action, isA<BackspaceAction>());
      expect(taps.where((e) => e.key.action is DeleteWordAction), hasLength(1));
      expect(taps.where((e) => e.key.action is BackspaceAction), isEmpty);
      expect(keyUps, hasLength(1));
      expect(keyUps.single.key.action, isA<BackspaceAction>());
    });
  });
}
