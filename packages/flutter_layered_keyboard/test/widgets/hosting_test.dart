import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_overlay_manager.dart'
    hide LayeredKeyboardOverlay;
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Options for apps that host the keyboard, or single keys, themselves.
void main() {
  final withAlternates = KeyBinding(
    action: const KeyboardAction.character('a'),
    label: 'a',
    alternates: [KeyAlternate.character('1'), KeyAlternate.character('2')],
  );

  LayeredKeyboardController controllerFor(List<List<KeyBinding>> rows) {
    final controller = LayeredKeyboardController(keymap: keymapOf(rows));
    addTearDown(controller.dispose);
    return controller;
  }

  Future<TestGesture> openAlternates(WidgetTester tester) async {
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    return gesture;
  }

  testWidgets('dimming can be turned off while shouldDim still reports it', (
    tester,
  ) async {
    final controller = controllerFor([
      [withAlternates],
    ]);
    await pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        behavior: const KeyboardBehavior(isDimmedOnAlternatePopup: false),
        feedback: KeyboardFeedback.none,
      ),
    );

    final gesture = await openAlternates(tester);

    expect(KeyboardRuntime.of(controller).shouldDim, isTrue);
    expect(find.byKey(const ValueKey('layered-keyboard-dim')), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the keyboard and its popup join the given tap region', (
    tester,
  ) async {
    var outsideTaps = 0;
    final controller = controllerFor([
      [withAlternates],
    ]);
    await pumpHosted(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TapRegion(
            groupId: 'editor',
            onTapOutside: (_) => outsideTaps++,
            child: const SizedBox(width: 100, height: 40),
          ),
          const SizedBox(height: 120),
          LayeredKeyboard(
            controller: controller,
            tapRegionGroupId: 'editor',
            feedback: KeyboardFeedback.none,
          ),
        ],
      ),
    );

    final gesture = await openAlternates(tester);
    await tester.tapAt(
      tester.getCenter(find.byKey(LayeredKeyboardWidgetKeys.alternateCell(1))),
      pointer: 7,
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(outsideTaps, 0);
  });

  for (final reveal in [true, false]) {
    testWidgets('shouldRevealCursor: $reveal', (tester) async {
      final text = TextEditingController(text: 'wide ' * 60);
      final scroll = ScrollController();
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(scroll.dispose);
      addTearDown(focus.dispose);
      final key = KeyBinding.character('x');
      final controller = controllerFor([
        [key],
      ]);
      await pumpHosted(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EditableText(
              controller: text,
              focusNode: focus,
              scrollController: scroll,
              style: const TextStyle(fontSize: 16),
              cursorColor: const Color(0xFF000000),
              backgroundCursorColor: const Color(0xFF000000),
            ),
            LayeredKeyboard(
              controller: controller,
              shouldRevealCursor: reveal,
              feedback: KeyboardFeedback.none,
            ),
          ],
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      text.selection = TextSelection.collapsed(offset: text.text.length);
      await tester.pumpAndSettle();
      scroll.jumpTo(0);
      await tester.pumpAndSettle();

      KeyboardRuntime.of(controller).tapBinding(key);
      await tester.pumpAndSettle();

      expect(scroll.offset, reveal ? greaterThan(0) : 0);
    });
  }

  testWidgets('hiding with a zero duration takes the keyboard offstage', (
    tester,
  ) async {
    final controller = controllerFor([
      [KeyBinding.character('a')],
    ]);
    Future<void> show({required bool visible}) => pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        isVisible: visible,
        theme: KeyboardTheme.materialLight.copyWith(
          motion: const KeyboardMotionTheme(showDuration: Duration.zero),
        ),
        feedback: KeyboardFeedback.none,
      ),
    );

    await show(visible: true);
    await show(visible: false);
    expect(find.text('a'), findsNothing);

    await show(visible: true);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('a custom press popup keeps the popup key', (tester) async {
    final controller = controllerFor([
      [KeyBinding.character('a')],
    ]);
    await pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        feedback: KeyboardFeedback.none,
        pressPopupBuilder: (context, details) =>
            const Positioned(left: 0, top: 0, child: Text('mine')),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.descendant(
        of: find.byKey(LayeredKeyboardWidgetKeys.pressPopup),
        matching: find.text('mine'),
      ),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the host passes its behavior to the hosted keys', (
    tester,
  ) async {
    final controller = controllerFor([
      [KeyBinding.character('a')],
    ]);
    await pumpHosted(
      tester,
      LayeredKeyboardOverlay(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        behavior: const KeyboardBehavior(
          showPressPopups: false,
          showKeyHints: false,
          longPressDuration: Duration(milliseconds: 500),
        ),
        child: const SizedBox(width: 100, height: 100),
      ),
    );

    final scope = tester.widget<LayeredKeyboardScope>(
      find.byType(LayeredKeyboardScope),
    );
    expect(scope.showPressPopups, isFalse);
    expect(scope.showKeyHints, isFalse);
    expect(scope.longPressDuration, const Duration(milliseconds: 500));
  });

  testWidgets('the host shows press popups when behavior leaves it null', (
    tester,
  ) async {
    final controller = controllerFor([
      [KeyBinding.character('a')],
    ]);
    await pumpHosted(
      tester,
      LayeredKeyboardOverlay(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        child: const SizedBox(width: 100, height: 100),
      ),
    );

    final scope = tester.widget<LayeredKeyboardScope>(
      find.byType(LayeredKeyboardScope),
    );
    expect(scope.showPressPopups, isTrue);
  });

  testWidgets('an open popup keeps sending to the controller it opened with', (
    tester,
  ) async {
    final first = controllerFor([
      [withAlternates],
    ]);
    final second = controllerFor([
      [withAlternates],
    ]);
    final firstEvents = <LayeredKeyboardEvent>[];
    final secondEvents = <LayeredKeyboardEvent>[];
    first.addKeyEventListener(firstEvents.add);
    second.addKeyEventListener(secondEvents.add);
    Future<void> host(LayeredKeyboardController controller) => pumpHosted(
      tester,
      LayeredKeyboardOverlay(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        child: const SizedBox(width: 100, height: 100),
      ),
    );

    await host(first);
    tester
        .state<PopupOverlayManagerState>(find.byType(PopupOverlayManager))
        .showAlternatePopup(
          owner: withAlternates,
          alternates: withAlternates.alternates,
          highlightedIndex: 0,
          theme: KeyboardTheme.materialLight,
          offset: const Offset(100, 100),
          size: const Size(48, 48),
          scaleFactor: 1,
          isUpperCase: false,
        );
    await tester.pump();
    final select = tester
        .widget<AlternatePopup>(find.byType(AlternatePopup))
        .onAlternateSelected!;

    await host(second);
    select(0);

    expect(firstEvents, hasLength(1));
    expect(secondEvents, isEmpty);
  });

  testWidgets('standalone keys work inside a keyboard host', (tester) async {
    final controller = controllerFor([
      [withAlternates],
    ]);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);
    await pumpHosted(
      tester,
      LayeredKeyboardOverlay(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        feedback: KeyboardFeedback.none,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              Expanded(child: LayeredKeyboardKey(binding: withAlternates)),
            ],
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(LayeredKeyboardWidgetKeys.pressPopup), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await gesture.moveTo(
      tester.getCenter(find.byKey(LayeredKeyboardWidgetKeys.alternateCell(1))),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    final tap = events.singleWhere(
      (event) => event.type == LayeredKeyboardEventType.keyTap,
    );
    expect(tap.effectiveAction, const KeyboardAction.character('2'));
  });

  testWidgets('a keymap tab stays selected for a rebuilt keymap', (
    tester,
  ) async {
    Keymap build() => Keymap(
      name: 'math',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [
            KeyBinding(
              action: const KeyboardAction.custom('pi'),
              labelBuilder: (context, info) => const Text('pi'),
            ),
          ],
        ]),
      ],
    );
    final controller = LayeredKeyboardController(keymap: build());
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        feedback: KeyboardFeedback.none,
        toolbar: KeyboardToolbar(
          tabs: [KeyboardToolbarTab.keymap(build(), label: 'Math')],
        ),
      ),
    );

    final tab = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == 'Math',
    );
    expect(tester.widget<Semantics>(tab).properties.selected, isTrue);
  });
}
