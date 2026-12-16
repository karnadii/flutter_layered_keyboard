import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_press_session.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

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
      legends: hintLabel == null
          ? const {}
          : {KeyLegendPosition.topRight: KeyLegend(hintLabel)},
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
    bool enableKeyPressAnimation = true,
    double? alternateSlideThreshold,
    List<KeyboardLayer> extraLayers = const [],
  }) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'slide',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [key],
          ]),
          ...extraLayers,
        ],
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
                behavior: KeyboardBehavior(
                  showPressPopups: showPressPopups,
                  enableAlternateSlide: enableAlternateSlide,
                  alternateSlideThreshold: alternateSlideThreshold,
                  enableKeyPressAnimation: enableKeyPressAnimation,
                ),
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
            event.type == LayeredKeyboardEventType.keyTap &&
            event.binding == key,
      )
      .toList();

  testWidgets('a huge slide threshold never engages the alternate', (
    tester,
  ) async {
    final key = charKey();
    final harness = await pumpKeyboard(
      tester,
      key: key,
      alternateSlideThreshold: 200,
    );
    // Past the built-in distance, where the alternate would engage
    // by default: with the huge threshold the slide is just a drag
    // off the key, so nothing is typed at all.
    final gesture = await pressAndSlide(tester, dy: 40);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tapsOf(harness.events, key), isEmpty);
  });

  testWidgets('a tiny slide threshold engages on a short slide', (
    tester,
  ) async {
    final key = charKey();
    final harness = await pumpKeyboard(
      tester,
      key: key,
      alternateSlideThreshold: 1,
    );
    final gesture = await pressAndSlide(tester, dy: 8);
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = tapsOf(harness.events, key);
    expect(taps, hasLength(1));
    expect(taps.single.character, 'é');
  });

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
    expect(harness.controller.pressedBindings.value, isEmpty);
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
    KeyboardRuntime.of(
      harness.controller,
    ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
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
    await tester.pumpAndSettle();
    expect(find.text('é'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  group('the alternate on the key face', () {
    // Without a hint, a second text can only be the incoming one.
    final key = charKey(hintLabel: '');
    final keyFinder = find.byType(LayeredKeyboardKey);

    testWidgets('follows the finger into the middle', (tester) async {
      await pumpKeyboard(tester, key: key);
      final middle = tester.getCenter(keyFinder).dy;
      final labelAtRest = tester.getCenter(find.text('e')).dy;
      final gesture = await tester.startGesture(tester.getCenter(keyFinder));
      await tester.pump();

      // Settling would hold the key long enough for a long press.
      const aMoment = Duration(milliseconds: 75);
      await gesture.moveBy(const Offset(0, 3));
      await tester.pump();
      await tester.pump(aMoment);
      expect(find.text('é'), findsNothing, reason: 'a tap may drift');

      await gesture.moveBy(const Offset(0, 6));
      await tester.pump();
      await tester.pump(aMoment);
      final onTheWay = tester.getCenter(find.text('é')).dy;
      expect(onTheWay, lessThan(middle - 1));
      expect(tester.getCenter(find.text('e')).dy, greaterThan(labelAtRest));

      await gesture.moveBy(const Offset(0, threshold));
      await tester.pump();
      await tester.pump(aMoment);
      expect(
        tester.getCenter(find.text('é')).dy,
        moreOrLessEquals(middle, epsilon: 1),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('é'), findsNothing);
      expect(
        tester.getCenter(find.text('e')).dy,
        moreOrLessEquals(labelAtRest, epsilon: 0.01),
      );
    });

    testWidgets('still arrives after a quick flick', (tester) async {
      await pumpKeyboard(tester, key: key);
      final middle = tester.getCenter(keyFinder).dy;
      final gesture = await pressAndSlide(tester);
      await gesture.up();
      await tester.pump();

      var nearest = double.infinity;
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 10));
        final alternate = find.text('é');
        if (alternate.evaluate().isEmpty) break;
        final distance = (tester.getCenter(alternate).dy - middle).abs();
        if (distance < nearest) nearest = distance;
      }
      expect(nearest, lessThan(1.5));
      await tester.pumpAndSettle();
      expect(find.text('é'), findsNothing);
    });

    for (final (name, isReduced) in [
      ('with the animation off', false),
      ('with reduced motion', true),
    ]) {
      testWidgets('swaps at once $name', (tester) async {
        if (isReduced) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        await pumpKeyboard(
          tester,
          key: key,
          enableKeyPressAnimation: isReduced,
        );
        final gesture = await pressAndSlide(tester);
        expect(find.text('é'), findsOneWidget);
        expect(find.text('e'), findsNothing);
        await gesture.up();
        await tester.pump();
        expect(find.text('é'), findsNothing);
        await tester.pumpAndSettle();
      });
    }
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
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(KeyPopup), matching: find.text('é')),
      findsOneWidget,
    );

    await gesture.moveBy(const Offset(0, -(threshold + 4)));
    await tester.pumpAndSettle();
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

  testWidgets('a layer without hints keeps alternates to the long press', (
    tester,
  ) async {
    final key = charKey();
    final harness = await pumpKeyboard(
      tester,
      key: const KeyBinding(action: KeyboardAction.noop(), label: 'x'),
      extraLayers: [
        KeyboardLayer.rows('plain', showKeyHints: false, [
          [key],
        ]),
      ],
    );
    harness.controller.switchLayer('plain');
    await tester.pumpAndSettle();
    expect(find.text('é'), findsNothing);

    final slide = await pressAndSlide(tester);
    await slide.up();
    await tester.pumpAndSettle();
    expect(harness.events.where((event) => event.alternate != null), isEmpty);

    final hold = await tester.startGesture(
      tester.getCenter(find.byType(LayeredKeyboardKey)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('é'), findsOneWidget);
    await hold.up();
    await tester.pumpAndSettle();
    expect(
      harness.events.where((event) => event.alternate != null),
      isNotEmpty,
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
      extraLayers: [
        KeyboardLayer.rows('lower', [
          [const KeyBinding(action: KeyboardAction.character('1'))],
        ]),
      ],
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
      extraLayers: [
        KeyboardLayer.rows('lower', [
          [const KeyBinding(action: KeyboardAction.character('1'))],
        ]),
      ],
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
