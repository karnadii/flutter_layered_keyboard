import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'keyboard_harness.dart';

Widget _wrap({
  required LayeredKeyboardController controller,
  required KeyDefinition definition,
  KeyboardTheme? theme,
  double scaleFactor = 1.0,
  VoidCallback? onPressPopupShow,
  VoidCallback? onPressPopupRemove,
  bool? isPressedOverride,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: PopupOverlayManager(
          controller: controller,
          child: KeyGestureHandler(
            definition: definition,
            controller: controller,
            theme: theme ?? KeyboardThemes.gboardLight,
            scaleFactor: scaleFactor,
            onPressPopupShow: onPressPopupShow,
            onPressPopupRemove: onPressPopupRemove,
            isPressedOverride: isPressedOverride,
            builder:
                (
                  context,
                  isPressed,
                  isLongPressing,
                  highlightedIndex,
                  isHovered,
                  isSpacebarTrackpad,
                ) {
                  return Container(
                    key: const Key('key-container'),
                    width: 48,
                    height: 48,
                    color: isPressed ? Colors.blue : Colors.grey,
                    child: Text(isPressed ? 'P' : 'N'),
                  );
                },
          ),
        ),
      ),
    ),
  );
}

/// Minimal wrapper used by the lifecycle tests. A [GlobalKey] lets a test keep
/// a handle on the handler's state across rebuilds and after disposal.
Widget _wrapWithKey({
  required GlobalKey<State<KeyGestureHandler>> key,
  required LayeredKeyboardController controller,
  required KeyDefinition definition,
  bool? isPressedOverride,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: PopupOverlayManager(
          controller: controller,
          child: KeyGestureHandler(
            key: key,
            definition: definition,
            controller: controller,
            theme: KeyboardThemes.gboardLight,
            scaleFactor: 1.0,
            isPressedOverride: isPressedOverride,
            builder: (_, _, _, _, _, _) =>
                Container(width: 48, height: 48, color: Colors.grey),
          ),
        ),
      ),
    ),
  );
}

/// Wraps the handler in a parent drag recognizer so neither the tap nor the
/// long-press recognizer resolves the press.
Widget _wrapWithParentDrag({
  required LayeredKeyboardController controller,
  required KeyDefinition definition,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: RawGestureDetector(
          gestures: {
            VerticalDragGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  VerticalDragGestureRecognizer
                >(() => VerticalDragGestureRecognizer(), (
                  VerticalDragGestureRecognizer instance,
                ) {
                  instance
                    ..onStart = (_) {}
                    ..onUpdate = (_) {};
                }),
          },
          child: PopupOverlayManager(
            controller: controller,
            child: KeyGestureHandler(
              definition: definition,
              controller: controller,
              theme: KeyboardThemes.gboardLight,
              scaleFactor: 1.0,
              builder: (_, _, _, _, _, _) => Container(
                key: const Key('key'),
                width: 48,
                height: 48,
                color: Colors.grey,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Wraps the handler in a scope that records every feedback sound, so tests can
/// assert that each completed press produces exactly one keyUp sound.
Widget _wrapWithSound({
  required LayeredKeyboardController controller,
  required KeyDefinition definition,
  required ValueNotifier<Set<KeyDefinition>> pressedKeys,
  required ValueChanged<KeyboardFeedbackType> onFeedback,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: LayeredKeyboardScope(
          controller: controller,
          theme: KeyboardThemes.gboardLight,
          feedback: RecordingFeedback((type, _) => onFeedback(type)),
          showPressPopups: false,
          enableFocusNavigation: false,
          scaleFactor: 1.0,
          pressedKeys: pressedKeys,
          child: PopupOverlayManager(
            controller: controller,
            child: KeyGestureHandler(
              definition: definition,
              controller: controller,
              theme: KeyboardThemes.gboardLight,
              scaleFactor: 1.0,
              builder: (_, _, _, _, _, _) => Container(
                key: const Key('sound-key'),
                width: 48,
                height: 48,
                color: Colors.grey,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Like [_wrapWithSound], but lets the ambient scope and the handler bind to
/// different controllers/definitions. A test rebuilds the handler with new
/// owners between two presses in one pointer packet to check that the flushed
/// release still names the original press.
Widget _wrapWithOwners({
  required LayeredKeyboardController scopeController,
  required LayeredKeyboardController controller,
  required KeyDefinition definition,
  required ValueNotifier<Set<KeyDefinition>> pressedKeys,
  required KeyboardFeedback feedback,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: LayeredKeyboardScope(
          controller: scopeController,
          theme: KeyboardThemes.gboardLight,
          feedback: feedback,
          showPressPopups: false,
          enableFocusNavigation: false,
          scaleFactor: 1.0,
          pressedKeys: pressedKeys,
          child: PopupOverlayManager(
            controller: controller,
            child: KeyGestureHandler(
              definition: definition,
              controller: controller,
              theme: KeyboardThemes.gboardLight,
              scaleFactor: 1.0,
              builder: (_, _, _, _, _, _) => Container(
                key: const Key('owner-key'),
                width: 48,
                height: 48,
                color: Colors.grey,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  late LayeredKeyboardController controller;

  setUp(() {
    controller = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
  });

  tearDown(() {
    controller.dispose();
  });

  group('KeyGestureHandler', () {
    // ---- Tap events ----

    testWidgets('fires keyDown, keyTap, and keyUp on tap', (tester) async {
      final events = <String>[];
      controller.addKeyEventListener((event) {
        events.add(event.type.name);
      });

      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      await tester.tap(find.byType(KeyGestureHandler));
      await tester.pump();

      expect(events, containsAll(['keyDown', 'keyTap', 'keyUp']));
    });

    testWidgets('shows pressed visual state on pointer down', (tester) async {
      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      final container = find.byKey(const Key('key-container'));

      // Initially not pressed.
      expect(tester.widget<Container>(container).color, Colors.grey);

      // Press down.
      final gesture = await tester.startGesture(tester.getCenter(container));
      await tester.pump();
      expect(tester.widget<Container>(container).color, Colors.blue);

      // Release.
      await gesture.up();
      await tester.pump();
      expect(tester.widget<Container>(container).color, Colors.grey);
    });

    // Repeat timing is covered by the scheduler tests; these check that a long
    // press on Space or Backspace stops it.

    // ---- Long-press alternates ----

    testWidgets('shows alternate popup on long press', (tester) async {
      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(
            action: KeyboardAction.character('e'),
            alternates: [
              KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
              KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
            ],
          ),
        ),
      );

      // Use startGesture + pump to hold the long-press without releasing.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 600));

      // AlternatePopup should appear in the overlay while still held.
      expect(find.byType(AlternatePopup), findsOneWidget);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('long-press fires alternate as character', (tester) async {
      String? tappedChar;
      controller.addKeyEventListener((event) {
        if (event.type == LayeredKeyboardEventType.keyTap &&
            event.alternate != null) {
          tappedChar = event.character;
        }
      });

      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(
            action: KeyboardAction.character('e'),
            alternates: [
              KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
              KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
            ],
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 600));

      // Release to fire the alternate selection.
      await gesture.up();
      await tester.pump();

      expect(tappedChar, 'é');
    });

    // ---- Space trackpad mode ----

    testWidgets('space long-press keeps key visually pressed', (tester) async {
      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(action: KeyboardAction.space()),
        ),
      );

      // Hold space to enter trackpad mode.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 600));

      // Key should still look pressed during trackpad mode.
      final container = find.byKey(const Key('key-container'));
      expect(tester.widget<Container>(container).color, Colors.blue);

      await gesture.up();
      await tester.pump();
    });

    // ---- Backspace swipe ----

    testWidgets('backspace long-press swipe fires deleteWord', (tester) async {
      bool deleteWordFired = false;
      controller.addKeyEventListener((event) {
        if (event.type == LayeredKeyboardEventType.keyTap &&
            event.key.action is DeleteWordAction) {
          deleteWordFired = true;
        }
      });

      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(action: KeyboardAction.backspace()),
        ),
      );

      final center = tester.getCenter(find.byType(KeyGestureHandler));

      // Start long press on backspace.
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 600));

      // Drag left past the swipe threshold (30px).
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();

      expect(deleteWordFired, isTrue);

      await gesture.up();
      await tester.pump();
    });

    // ---- Callbacks ----

    testWidgets('calls onPressPopupShow on character key press', (
      tester,
    ) async {
      bool popupShown = false;

      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
          onPressPopupShow: () {
            popupShown = true;
          },
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();

      expect(popupShown, isTrue);

      await gesture.up();
    });

    testWidgets('isPressedOverride forces pressed state', (tester) async {
      await tester.pumpWidget(
        _wrap(
          controller: controller,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
          isPressedOverride: true,
        ),
      );

      final container = find.byKey(const Key('key-container'));
      expect(tester.widget<Container>(container).color, Colors.blue);
    });

    testWidgets('swapping controllers rebuilds the repeat scheduler with the '
        'new config', (tester) async {
      // The slow config produces no repeats within the pump window; the fast
      // config produces many. Holding the key before the swap forces the
      // scheduler to be created with the slow config, so a subsequent hold can
      // only repeat quickly if the scheduler was rebuilt for the new config.
      final slowController = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        repeatConfig: const KeyboardRepeatConfig(
          initialDelay: Duration(seconds: 5),
        ),
      );
      addTearDown(slowController.dispose);

      var repeats = 0;
      final fastController = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) {
          if (event.type == LayeredKeyboardEventType.keyRepeat) repeats++;
        },
        repeatConfig: const KeyboardRepeatConfig(
          initialDelay: Duration(milliseconds: 1),
          minInterval: Duration(milliseconds: 1),
        ),
      );
      addTearDown(fastController.dispose);

      final key = GlobalKey<State<KeyGestureHandler>>();
      const def = KeyDefinition(action: KeyboardAction.backspace());

      // First hold initialises the scheduler from the slow controller.
      await tester.pumpWidget(
        _wrapWithKey(key: key, controller: slowController, definition: def),
      );
      var gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pump();

      // Rebuild with a different controller/config and hold again.
      await tester.pumpWidget(
        _wrapWithKey(key: key, controller: fastController, definition: def),
      );
      gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(repeats, greaterThan(2));
    });

    testWidgets('isPressedOverride transitions emit no controller events', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      const def = KeyDefinition(action: KeyboardAction.character('a'));

      final key = GlobalKey<State<KeyGestureHandler>>();
      await tester.pumpWidget(
        _wrapWithKey(
          key: key,
          controller: c,
          definition: def,
          isPressedOverride: true,
        ),
      );

      // A true to false override flip is visual only: another keyboard owns
      // the key, so this one must not release it.
      await tester.pumpWidget(
        _wrapWithKey(
          key: key,
          controller: c,
          definition: def,
          isPressedOverride: false,
        ),
      );
      await tester.pump();

      expect(events, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(events, isEmpty);
    });
  });
  testWidgets('pointer cancel with an alternate popup open does not swallow '
      'the next tap', (tester) async {
    final events = <LayeredKeyboardEvent>[];
    final c = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
      onKeyEvent: events.add,
    );
    addTearDown(c.dispose);
    const definition = KeyDefinition(
      action: KeyboardAction.character('e'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
      ],
    );
    await tester.pumpWidget(_wrap(controller: c, definition: definition));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(KeyGestureHandler)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlternatePopup), findsOneWidget);

    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byType(AlternatePopup), findsNothing);

    await tester.tap(find.byType(KeyGestureHandler));
    await tester.pumpAndSettle();

    final taps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyTap)
        .toList();
    expect(taps, hasLength(1), reason: 'the next short tap must still fire');
  });

  testWidgets('tapping a non-repeating key allocates no repeat scheduler', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrap(
        controller: controller,
        definition: const KeyDefinition(
          action: KeyboardAction.character('a'),
          label: 'a',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final state = tester.state(
      find.byType(KeyGestureHandler),
    ) as KeyGestureHandlerInspector;
    expect(state.hasRepeatScheduler, isFalse);

    await tester.tap(find.byKey(const Key('key-container')));
    await tester.pumpAndSettle();
    expect(state.hasRepeatScheduler, isFalse);
  });

  /// The event types in emission order, for asserting cross-path ordering.
  List<String> eventTypes(List<LayeredKeyboardEvent> events) =>
      events.map((event) => event.type.name).toList();

  group('shift long-press state and event order', () {
    const shiftKey = KeyDefinition(action: KeyboardAction.shift(), label: '⇧');

    testWidgets(
      'long-press Shift then a programmatic tap turns Caps Lock off',
      (tester) async {
        final c = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
        addTearDown(c.dispose);

        await tester.pumpWidget(_wrap(controller: c, definition: shiftKey));

        // The controller's shift timer fires at 600 ms and latches Caps Lock.
        // No keyTap is emitted for the release, so the next semantic tap must
        // follow the normal toggle path and turn Caps Lock off.
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(KeyGestureHandler)),
        );
        await tester.pump(const Duration(milliseconds: 650));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          c.isCapsLocked,
          isTrue,
          reason: 'the long press must latch caps',
        );

        c.tapKey(shiftKey);

        expect(
          c.isCapsLocked,
          isFalse,
          reason:
              'the release must consume the long-press flag so the next tap '
              'toggles caps off instead of being swallowed',
        );
      },
    );

    testWidgets('touch tap emits keyDown, keyTap, keyUp', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrap(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      await tester.tap(find.byType(KeyGestureHandler));
      await tester.pumpAndSettle();

      expect(eventTypes(events), ['keyDown', 'keyTap', 'keyUp']);
    });

    testWidgets('touch long-press on a CustomAction emits keyDown, longPress, '
        'keyUp', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrap(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.custom('custom'),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(eventTypes(events), ['keyDown', 'keyLongPress', 'keyUp']);
    });

    testWidgets('alternate selection emits keyDown, alternate keyTap, keyUp', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrap(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.character('e'),
            alternates: [
              KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
              KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
              KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
            ],
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(eventTypes(events), ['keyDown', 'keyTap', 'keyUp']);
      expect(
        events.lastWhere((e) => e.type == LayeredKeyboardEventType.keyUp).key,
        events
            .firstWhere((e) => e.type == LayeredKeyboardEventType.keyDown)
            .key,
        reason: 'the release must name the key that was pressed',
      );
      expect(
        events
            .where((e) => e.type == LayeredKeyboardEventType.keyTap)
            .single
            .alternate,
        isNotNull,
      );
    });

    testWidgets('D-pad Enter on a focused key emits keyDown, keyTap, keyUp', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: c,
              theme: KeyboardThemes.gboardLight,
              enableFocusNavigation: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('a').first)).requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(eventTypes(events), ['keyDown', 'keyTap', 'keyUp']);
    });

    testWidgets('pointer cancel emits exactly one keyUp and no tap', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrap(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(eventTypes(events), ['keyDown', 'keyUp']);
    });

    testWidgets('drag-off emits exactly one keyUp and no tap', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrap(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(eventTypes(events), ['keyDown', 'keyUp']);
    });

    testWidgets('unresolved recognizer still releases exactly once', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrapWithParentDrag(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      // 20 px stays inside the key's drag-off hysteresis but exceeds touch
      // slop, so the parent drag wins and neither tap nor long-press resolves.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(eventTypes(events), [
        'keyDown',
        'keyUp',
      ], reason: 'the deferred fallback must release without a tap');
    });

    testWidgets('a second press in the same packet flushes the previous '
        'deferred release', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);

      await tester.pumpWidget(
        _wrapWithParentDrag(
          controller: c,
          definition: const KeyDefinition(
            action: KeyboardAction.character('a'),
          ),
        ),
      );

      final center = tester.getCenter(find.byKey(const Key('key')));
      final binding = tester.binding;
      binding.handlePointerEvent(
        PointerDownEvent(pointer: 1, position: center),
      );
      await tester.pump(const Duration(milliseconds: 10));
      binding.handlePointerEvent(
        PointerMoveEvent(
          pointer: 1,
          position: center + const Offset(0, 20),
          delta: const Offset(0, 20),
        ),
      );
      await tester.pump(); // parent drag wins; tap/long-press rejected
      binding.handlePointerEvent(
        PointerUpEvent(pointer: 1, position: center),
      ); // defers keyUp for the first press
      binding.handlePointerEvent(
        PointerDownEvent(pointer: 2, position: center),
      ); // must flush press 1 before adopting press 2
      binding.handlePointerEvent(
        PointerUpEvent(pointer: 2, position: center),
      ); // tap resolves press 2
      await tester.pumpAndSettle();

      expect(eventTypes(events), [
        'keyDown',
        'keyUp',
        'keyDown',
        'keyTap',
        'keyUp',
      ]);
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        hasLength(1),
        reason: 'only the second press may tap',
      );
    });

    testWidgets('same-packet flush releases the old key exactly once', (
      tester,
    ) async {
      const oldDefinition = KeyDefinition(
        action: KeyboardAction.character('a'),
        label: 'a',
      );
      const newDefinition = KeyDefinition(
        action: KeyboardAction.character('b'),
        label: 'b',
      );
      final oldEvents = <LayeredKeyboardEvent>[];
      final newEvents = <LayeredKeyboardEvent>[];
      final oldController = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: oldEvents.add,
      );
      final newController = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: newEvents.add,
      );
      addTearDown(oldController.dispose);
      addTearDown(newController.dispose);
      final pressedKeys = ValueNotifier<Set<KeyDefinition>>(
        const <KeyDefinition>{},
      );
      addTearDown(pressedKeys.dispose);
      final feedback = RecordingFeedback();

      await tester.pumpWidget(
        _wrapWithOwners(
          scopeController: oldController,
          controller: oldController,
          definition: oldDefinition,
          pressedKeys: pressedKeys,
          feedback: feedback,
        ),
      );

      final center = tester.getCenter(find.byKey(const Key('owner-key')));
      final binding = tester.binding;
      binding.handlePointerEvent(
        PointerDownEvent(pointer: 1, position: center),
      );
      await tester.pump(const Duration(milliseconds: 10));
      binding.handlePointerEvent(
        PointerMoveEvent(
          pointer: 1,
          position: center + const Offset(0, 20),
          delta: const Offset(0, 20),
        ),
      );
      await tester.pump(); // parent drag wins; tap/long-press rejected

      // Swap owners while the old press is still down. Its pointer-up defers a
      // release bound to oldDefinition/oldController; the next pointer-down in
      // the same packet must flush that release before adopting new owners.
      await tester.pumpWidget(
        _wrapWithOwners(
          scopeController: newController,
          controller: newController,
          definition: newDefinition,
          pressedKeys: pressedKeys,
          feedback: feedback,
        ),
      );
      binding.handlePointerEvent(
        PointerUpEvent(pointer: 1, position: center),
      ); // defers the old keyUp
      binding.handlePointerEvent(
        PointerDownEvent(pointer: 2, position: center),
      ); // flushes the old keyUp
      binding.handlePointerEvent(
        PointerUpEvent(pointer: 2, position: center),
      ); // tap resolves the new press
      await tester.pumpAndSettle();

      expect(eventTypes(oldEvents), ['keyDown', 'keyUp']);
      expect(oldEvents.last.key, same(oldDefinition));
      expect(eventTypes(newEvents), ['keyDown', 'keyTap', 'keyUp']);
      expect(
        newEvents.every((event) => identical(event.key, newDefinition)),
        isTrue,
        reason: 'the new press must release its own definition',
      );

      // The flushed release still names the old key, and comes before the new
      // press.
      expect(
        [
          for (var i = 0; i < feedback.types.length; i++)
            '${feedback.keys[i].label}:${feedback.types[i].name}',
        ],
        ['a:press', 'a:release', 'b:press', 'b:release'],
      );
    });
  });

  group('feedback fires once per press', () {
    late LayeredKeyboardController c;
    late ValueNotifier<Set<KeyDefinition>> pressedKeys;
    late List<KeyboardFeedbackType> sounds;

    setUp(() {
      sounds = <KeyboardFeedbackType>[];
      c = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
      pressedKeys = ValueNotifier<Set<KeyDefinition>>(<KeyDefinition>{});
    });

    tearDown(() {
      pressedKeys.dispose();
      c.dispose();
    });

    Future<void> pumpKey(WidgetTester tester, KeyDefinition definition) {
      return tester.pumpWidget(
        _wrapWithSound(
          controller: c,
          definition: definition,
          pressedKeys: pressedKeys,
          onFeedback: sounds.add,
        ),
      );
    }

    testWidgets('a tap gives one press and one release', (tester) async {
      await pumpKey(
        tester,
        const KeyDefinition(action: KeyboardAction.character('a')),
      );
      await tester.tap(find.byKey(const Key('sound-key')));
      await tester.pumpAndSettle();

      expect(sounds, [
        KeyboardFeedbackType.press,
        KeyboardFeedbackType.release,
      ]);
    });

    testWidgets('a long press gives one of each', (tester) async {
      await pumpKey(
        tester,
        const KeyDefinition(action: KeyboardAction.custom('custom')),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('sound-key'))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(sounds, [
        KeyboardFeedbackType.press,
        KeyboardFeedbackType.longPress,
        KeyboardFeedbackType.release,
      ]);
    });

    testWidgets('a cancelled press is released once', (tester) async {
      await pumpKey(
        tester,
        const KeyDefinition(action: KeyboardAction.character('a')),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('sound-key'))),
      );
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(sounds, [
        KeyboardFeedbackType.press,
        KeyboardFeedbackType.release,
      ]);
    });

    testWidgets('a drag-off is released once', (tester) async {
      await pumpKey(
        tester,
        const KeyDefinition(action: KeyboardAction.character('a')),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('sound-key'))),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(sounds, [
        KeyboardFeedbackType.press,
        KeyboardFeedbackType.release,
      ]);
    });
  });
}
