import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_press_session.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Sliding down on a key with alternates previews and types its first
/// alternate, while keys that own the downward drag keep their gestures.
void main() {
  const threshold = KeyPressSession.alternateSlideThreshold;

  KeyBinding charKey({
    String value = 'e',
    String? hintLabel,
    List<KeyAlternate> alternates = const [
      KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
      KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
    ],
  }) {
    return KeyBinding(
      action: KeyboardAction.character(value),
      label: value,
      hintLabel: hintLabel,
      alternates: alternates,
    );
  }

  Future<
    ({LayeredKeyboardController controller, List<LayeredKeyboardEvent> events})
  >
  pumpKeyboard(
    WidgetTester tester, {
    required KeyBinding key,
    bool enableAlternateSlide = true,
    bool showPressPopups = false,
    Map<String, KeyboardLayer> extraLayers = const {},
  }) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: KeyboardKeymap(
        name: 'slide',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer.rows('default', [
            [key],
          ]),
          ...extraLayers,
        },
      ),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            // A fixed width keeps the scale factor at 1, so slide distances
            // are the logical ones the test writes.
            child: SizedBox(
              width: 400,
              child: LayeredKeyboard(
                controller: controller,
                feedback: KeyboardFeedback.none,
                showPressPopups: showPressPopups,
                enableAlternateSlide: enableAlternateSlide,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (controller: controller, events: events);
  }

  Future<TestGesture> pressAndSlide(
    WidgetTester tester, {
    double dy = threshold + 4,
    double dx = 0,
    Finder? on,
  }) async {
    final gesture = await tester.startGesture(
      tester.getCenter(on ?? find.byType(LayeredKeyboardKey)),
    );
    await tester.pump();
    await gesture.moveBy(Offset(dx, dy));
    await tester.pump();
    return gesture;
  }

  List<LayeredKeyboardEvent> tapsOf(
    List<LayeredKeyboardEvent> events,
    KeyBinding key,
  ) => events
      .where(
        (event) =>
            event.type == LayeredKeyboardEventType.keyTap && event.key == key,
      )
      .toList();

  testWidgets('sliding down and lifting types the first alternate', (
    tester,
  ) async {
    final key = charKey();
    final harness = await pumpKeyboard(tester, key: key);
    final gesture = await pressAndSlide(tester);
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = tapsOf(harness.events, key);
    expect(taps, hasLength(1));
    expect(taps.single.alternate, key.alternates.first);
    expect(taps.single.character, 'é');
    expect(harness.controller.pressedKeys.value, isEmpty);
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyDown)
          .length,
      1,
    );
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  for (final entry in {
    threshold - 1: 'e',
    threshold: 'e',
    threshold + 1: 'é',
  }.entries) {
    testWidgets('a slide of ${entry.key} types "${entry.value}"', (
      tester,
    ) async {
      final key = charKey();
      final harness = await pumpKeyboard(tester, key: key);
      final gesture = await pressAndSlide(tester, dy: entry.key);
      await gesture.up();
      await tester.pumpAndSettle();

      final taps = tapsOf(harness.events, key);
      expect(taps, hasLength(1));
      expect(taps.single.character, entry.value);
      expect(
        taps.single.alternate,
        entry.value == 'e' ? isNull : key.alternates.first,
      );
    });
  }

  testWidgets('sliding back up before lifting types the key again', (
    tester,
  ) async {
    final key = charKey();
    final harness = await pumpKeyboard(tester, key: key);
    final gesture = await pressAndSlide(tester);
    await gesture.moveBy(const Offset(0, -(threshold + 4)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = tapsOf(harness.events, key);
    expect(taps, hasLength(1));
    expect(taps.single.alternate, isNull);
    expect(taps.single.character, 'e');
  });

  testWidgets('Shift uppercases a character alternate', (tester) async {
    final key = charKey();
    final harness = await pumpKeyboard(tester, key: key);
    harness.controller.tapKey(const KeyBinding(action: KeyboardAction.shift()));
    await tester.pump();

    final gesture = await pressAndSlide(tester);
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = tapsOf(harness.events, key);
    expect(taps, hasLength(1));
    expect(taps.single.character, 'É');
  });

  testWidgets('the key face shows the alternate while past the threshold', (
    tester,
  ) async {
    final key = charKey(hintLabel: '');
    await pumpKeyboard(tester, key: key);

    expect(find.text('é'), findsNothing);
    final gesture = await pressAndSlide(tester);
    expect(find.text('é'), findsOneWidget);

    await gesture.moveBy(const Offset(0, -(threshold + 4)));
    await tester.pump();
    expect(find.text('é'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the press preview follows the alternate and back', (
    tester,
  ) async {
    final key = charKey(hintLabel: '');
    await pumpKeyboard(tester, key: key, showPressPopups: true);
    final gesture = await pressAndSlide(tester, dy: 0);
    expect(
      find.descendant(of: find.byType(KeyPopup), matching: find.text('e')),
      findsOneWidget,
    );

    await gesture.moveBy(const Offset(0, threshold + 4));
    await tester.pump();
    expect(
      find.descendant(of: find.byType(KeyPopup), matching: find.text('é')),
      findsOneWidget,
    );

    await gesture.moveBy(const Offset(0, -(threshold + 4)));
    await tester.pump();
    expect(
      find.descendant(of: find.byType(KeyPopup), matching: find.text('e')),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the setting can turn the slide off', (tester) async {
    final key = charKey();
    final harness = await pumpKeyboard(
      tester,
      key: key,
      enableAlternateSlide: false,
    );
    final gesture = await pressAndSlide(tester, dy: threshold + 10);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      harness.events.where((e) => e.alternate != null),
      isEmpty,
      reason: 'no alternate is typed when the slide is disabled',
    );
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  testWidgets('a key without alternates has nothing to slide to', (
    tester,
  ) async {
    final key = charKey(alternates: const []);
    final harness = await pumpKeyboard(tester, key: key);
    final gesture = await pressAndSlide(tester, dy: threshold + 10);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(harness.events.where((e) => e.alternate != null), isEmpty);
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  testWidgets('Backspace keeps repeating instead of sliding', (tester) async {
    final key = KeyBinding(
      action: const KeyboardAction.backspace(),
      label: '⌫',
      alternates: charKey().alternates,
    );
    final harness = await pumpKeyboard(tester, key: key);
    final gesture = await pressAndSlide(tester, dy: 20);
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      harness.events.where((e) => e.type == LayeredKeyboardEventType.keyRepeat),
      isNotEmpty,
    );
    expect(harness.events.where((e) => e.alternate != null), isEmpty);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  testWidgets('Space keeps its trackpad gesture instead of sliding', (
    tester,
  ) async {
    final key = KeyBinding(
      action: const KeyboardAction.space(),
      label: 'space',
      alternates: charKey().alternates,
    );
    final harness = await pumpKeyboard(tester, key: key);
    final gesture = await pressAndSlide(tester, dy: 20);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(harness.events.where((e) => e.alternate != null), isEmpty);
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  testWidgets('a hold-tap keeps its hold instead of sliding', (tester) async {
    final key = KeyBinding(
      action: const KeyboardAction.holdTap(
        tap: KeyboardAction.character('e'),
        hold: KeyboardAction.layerMomentary('lower'),
      ),
      label: 'ht',
      alternates: charKey().alternates,
    );
    final harness = await pumpKeyboard(
      tester,
      key: key,
      extraLayers: {
        'lower': KeyboardLayer.rows('lower', [
          [const KeyBinding(action: KeyboardAction.character('1'))],
        ]),
      },
    );
    final gesture = await pressAndSlide(tester, dy: 20);
    await tester.pump(const Duration(milliseconds: 400));

    expect(harness.controller.isLayerActive('lower'), isTrue);
    expect(harness.events.where((e) => e.alternate != null), isEmpty);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(harness.controller.isLayerActive('lower'), isFalse);
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  testWidgets('a momentary layer stays held instead of sliding', (
    tester,
  ) async {
    final key = KeyBinding(
      action: const KeyboardAction.layerMomentary('lower'),
      label: 'mo',
      alternates: charKey().alternates,
    );
    final harness = await pumpKeyboard(
      tester,
      key: key,
      extraLayers: {
        'lower': KeyboardLayer.rows('lower', [
          [const KeyBinding(action: KeyboardAction.character('1'))],
        ]),
      },
    );
    final gesture = await pressAndSlide(tester, dy: 20);

    expect(harness.controller.isLayerActive('lower'), isTrue);
    expect(harness.events.where((e) => e.alternate != null), isEmpty);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(harness.controller.isLayerActive('lower'), isFalse);
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });
}
