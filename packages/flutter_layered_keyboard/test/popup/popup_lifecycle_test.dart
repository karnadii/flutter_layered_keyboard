import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

/// An alternate popup must not outlive the state that opened
/// it, and its dim count must be released against the correct controller.
void main() {
  const owner = KeyBinding(
    action: KeyboardAction.character('e'),
    label: 'e',
    alternates: [
      KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
      KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
      KeyAlternate(action: KeyboardAction.character('4'), label: '4'),
      KeyAlternate(action: KeyboardAction.character('5'), label: '5'),
    ],
  );

  KeyboardKeymap keymap() => KeyboardKeymap(
    name: 'lifecycle',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [owner],
      ]),
      KeyboardLayer.rows('other', [
        [const KeyBinding(action: KeyboardAction.character('z'), label: 'z')],
      ]),
    ],
  );

  Widget buildKeyboard({
    required LayeredKeyboardController controller,
    bool isVisible = true,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: LayeredKeyboard(
          controller: controller,
          isVisible: isVisible,
          feedback: KeyboardFeedback.none,
          behavior: const KeyboardBehavior(showPressPopups: false),
        ),
      ),
    );
  }

  Future<TestGesture> openPopup(WidgetTester tester) async {
    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlternatePopup), findsOneWidget);
    return gesture;
  }

  testWidgets('hiding the keyboard dismisses an open alternate popup', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: keymap());
    addTearDown(controller.dispose);
    await tester.pumpWidget(buildKeyboard(controller: controller));
    await tester.pumpAndSettle();
    final gesture = await openPopup(tester);
    expect(KeyboardRuntime.of(controller).shouldDim, isTrue);

    await tester.pumpWidget(
      buildKeyboard(controller: controller, isVisible: false),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlternatePopup), findsNothing);
    expect(KeyboardRuntime.of(controller).shouldDim, isFalse);
    await gesture.up();
  });

  testWidgets('switching layers dismisses an open alternate popup', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: keymap());
    addTearDown(controller.dispose);
    await tester.pumpWidget(buildKeyboard(controller: controller));
    await tester.pumpAndSettle();
    final gesture = await openPopup(tester);

    controller.switchLayer('other');
    await tester.pumpAndSettle();

    expect(find.byType(AlternatePopup), findsNothing);
    expect(KeyboardRuntime.of(controller).shouldDim, isFalse);
    await gesture.up();
  });

  testWidgets('changing the keymap dismisses an open alternate popup', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: keymap());
    addTearDown(controller.dispose);
    await tester.pumpWidget(buildKeyboard(controller: controller));
    await tester.pumpAndSettle();
    final gesture = await openPopup(tester);

    controller.keymap = KeyboardKeymap(
      name: 'replacement',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [const KeyBinding(action: KeyboardAction.character('q'), label: 'q')],
        ]),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlternatePopup), findsNothing);
    expect(KeyboardRuntime.of(controller).shouldDim, isFalse);
    await gesture.up();
  });

  testWidgets('hiding through a scoped builder never notifies during build', (
    tester,
  ) async {
    final visible = ValueNotifier<bool>(true);
    addTearDown(visible.dispose);
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: visible,
                builder: (_, isVisible, _) => LayeredKeyboard(
                  controller: controller,
                  isVisible: isVisible,
                  feedback: KeyboardFeedback.none,
                  behavior: const KeyboardBehavior(showPressPopups: false),
                ),
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (_, _) => Text('${controller.isShifted}'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(KeyboardRuntime.of(controller).shouldDim, isTrue);

    visible.value = false;
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(AlternatePopup), findsNothing);
    expect(KeyboardRuntime.of(controller).shouldDim, isFalse);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
      isEmpty,
      reason: 'releasing after dismissal must not insert text',
    );
  });

  testWidgets('external dismissal never emits a spurious longPress', (
    tester,
  ) async {
    final visible = ValueNotifier<bool>(true);
    addTearDown(visible.dispose);
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, isVisible, _) => LayeredKeyboard(
              controller: controller,
              isVisible: isVisible,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlternatePopup), findsOneWidget);

    visible.value = false;
    await tester.pumpAndSettle();
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
      isEmpty,
      reason: 'a key with alternates must not emit longPress after dismissal',
    );
  });

  testWidgets('controller swap does not notify the old controller during '
      'build', (tester) async {
    final old = LayeredKeyboardController(keymap: keymap());
    final replacement = LayeredKeyboardController(keymap: keymap());
    addTearDown(old.dispose);
    addTearDown(replacement.dispose);

    final selected = ValueNotifier<LayeredKeyboardController>(old);
    addTearDown(selected.dispose);
    final events = <LayeredKeyboardEvent>[];
    old.addKeyEventListener(events.add);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              // Only the keyboard is scoped to the notifier; the sibling
              // listener stays mounted and observes the old controller.
              ValueListenableBuilder<LayeredKeyboardController>(
                valueListenable: selected,
                builder: (_, controller, _) => LayeredKeyboard(
                  controller: controller,
                  feedback: KeyboardFeedback.none,
                  behavior: const KeyboardBehavior(showPressPopups: false),
                ),
              ),
              ListenableBuilder(
                listenable: old,
                builder: (_, _) => Text('old:${old.isShifted}'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(KeyboardRuntime.of(old).shouldDim, isTrue);

    selected.value = replacement;
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(AlternatePopup), findsNothing);
    expect(KeyboardRuntime.of(old).shouldDim, isFalse);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
      isEmpty,
      reason: 'release after dismissal must not insert text',
    );
  });

  testWidgets('unmounting the keyboard with a live popup is teardown-safe', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: keymap());
    addTearDown(() {
      try {
        controller.dispose();
      } catch (_) {}
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LayeredKeyboard(
                controller: controller,
                feedback: KeyboardFeedback.none,
                behavior: const KeyboardBehavior(showPressPopups: false),
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (_, _) => Text('${controller.isShifted}'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(KeyboardRuntime.of(controller).shouldDim, isTrue);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(KeyboardRuntime.of(controller).shouldDim, isFalse);
    await gesture.up();
  });

  testWidgets('dismissAll tolerates a controller disposed before the frame', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: keymap());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PopupOverlayManager(
            controller: controller,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      ),
    );
    await tester.pump();
    final manager = tester.state<PopupOverlayManagerState>(
      find.byType(PopupOverlayManager),
    );
    manager.showAlternatePopup(
      owner: const KeyBinding(action: KeyboardAction.character('e')),
      alternates: List.generate(
        5,
        (i) =>
            KeyAlternate(action: KeyboardAction.character('$i'), label: '$i'),
      ),
      highlightedIndex: 0,
      theme: KeyboardThemes.materialLight,
      offset: Offset.zero,
      size: const Size(36, 52),
      scaleFactor: 1.0,
      isUpperCase: false,
    );
    expect(KeyboardRuntime.of(controller).shouldDim, isTrue);

    manager.dismissAll();
    controller.dispose();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('swapping the controller dismisses the popup and releases dim '
      'on the old controller', (tester) async {
    final old = LayeredKeyboardController(keymap: keymap());
    final replacement = LayeredKeyboardController(keymap: keymap());
    addTearDown(old.dispose);
    addTearDown(replacement.dispose);
    await tester.pumpWidget(buildKeyboard(controller: old));
    await tester.pumpAndSettle();
    final gesture = await openPopup(tester);
    expect(KeyboardRuntime.of(old).shouldDim, isTrue);

    await tester.pumpWidget(buildKeyboard(controller: replacement));
    await tester.pumpAndSettle();

    expect(find.byType(AlternatePopup), findsNothing);
    expect(
      KeyboardRuntime.of(old).shouldDim,
      isFalse,
      reason: 'old controller dim must be released',
    );
    expect(KeyboardRuntime.of(replacement).shouldDim, isFalse);
    await gesture.up();
  });
}
