import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/widgets/layered_keyboard_key.dart'
    as vk;
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';

import 'keyboard_harness.dart';

/// Accessibility of [LayeredKeyboardKey]: spoken labels, toggle state,
/// duplicate-announcement suppression, corner-hint contrast and spacebar
/// haptics.
void main() {
  const fixedTheme = KeyboardTheme(
    board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
    keyColor: Color(0xFFE0E0E0),
    keyPressedColor: Color(0xFFC0C0C0),
    actionKeyColor: Color(0xFFD0D0D0),
    actionKeyPressedColor: Color(0xFFB0B0B0),
    actionKeyActiveColor: Color(0xFFA0C0E0),
    textColor: Color(0xFF111111),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFFF5F5F5),
      textColor: Color(0xFF111111),
    ),
  );

  // SemanticsFlag.hasToggledState/isToggled are exposed as a tri-state in
  // Flutter 3.50: 0 = absent, 1 = on, 2 = off.
  bool hasToggledState(SemanticsNode node) =>
      node.flagsCollection.isToggled.value != 0;
  bool isToggled(SemanticsNode node) =>
      node.flagsCollection.isToggled.value == 1;

  Future<LayeredKeyboardController> pumpKeyboard(WidgetTester tester) async {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayeredKeyboard(
            controller: controller,
            theme: fixedTheme,
            behavior: const KeyboardBehavior(showPressPopups: false),
            feedback: KeyboardFeedback.none,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Widget pumpSingleKey(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
    required KeyBinding binding,
    KeySemanticLabelBuilder? semanticLabelBuilder,
    bool enableHapticFeedback = false,
    bool enableSpacebarTrackpad = true,
  }) {
    final pressed = ValueNotifier<Set<KeyBinding>>(const <KeyBinding>{});
    addTearDown(pressed.dispose);
    return MaterialApp(
      home: Scaffold(
        body: LayeredKeyboardScope.internal(
          controller: controller,
          theme: fixedTheme,
          feedback: enableHapticFeedback
              ? const KeyboardHapticFeedback()
              : KeyboardFeedback.none,
          showPressPopups: false,
          enableFocusNavigation: false,
          scaleFactor: 1.0,
          pressedBindings: pressed,
          semanticLabelBuilder: semanticLabelBuilder,
          enableSpacebarTrackpad: enableSpacebarTrackpad,
          child: Center(
            child: SizedBox(
              width: 200,
              height: 80,
              child: Row(
                children: [
                  vk.LayeredKeyboardKey(binding: binding, theme: fixedTheme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('Spoken semantic labels', () {
    testWidgets('space and backspace expose action names', (tester) async {
      await pumpKeyboard(tester);
      final handle = tester.ensureSemantics();

      expect(find.semantics.byLabel('Space'), findsOneWidget);
      expect(find.semantics.byLabel('Backspace'), findsOneWidget);

      handle.dispose();
    });

    testWidgets('shifted character announces uppercase', (tester) async {
      final controller = await pumpKeyboard(tester);
      final handle = tester.ensureSemantics();

      expect(find.semantics.byLabel('a'), findsOneWidget);
      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();
      expect(controller.isShifted, isTrue, reason: 'shift state in controller');
      expect(find.text('A'), findsWidgets, reason: 'visual label updated');
      expect(find.semantics.byLabel('A'), findsOneWidget);

      handle.dispose();
    });

    testWidgets('semanticLabelBuilder overrides resolved labels', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      const binding = KeyBinding(
        action: KeyboardAction.character('a'),
        label: 'a',
      );
      await tester.pumpWidget(
        pumpSingleKey(
          tester,
          controller: controller,
          binding: binding,
          semanticLabelBuilder: (details) =>
              'LOCALIZED:${details.binding.action.defaultSemanticLabel}:'
              '${details.isShifted}',
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      expect(find.semantics.byLabel('LOCALIZED:a:false'), findsOneWidget);
      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('LOCALIZED:a:true'), findsOneWidget);

      handle.dispose();
    });

    testWidgets('semanticLabelBuilder can keep the default label', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        pumpSingleKey(
          tester,
          controller: controller,
          binding: const KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
          ),
          semanticLabelBuilder: (details) =>
              details.isShifted ? 'Capital ${details.defaultLabel}' : null,
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      expect(find.semantics.byLabel('a'), findsOneWidget);
      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Capital A'), findsOneWidget);

      handle.dispose();
    });

    testWidgets(
      'semanticLabelBuilder takes precedence over EnterAction and behavior fallbacks',
      (tester) async {
        final controller = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
        );
        addTearDown(controller.dispose);
        const enterBinding = KeyBinding(
          action: KeyboardAction.enter(),
          label: '↵',
        );
        final pressed = ValueNotifier<Set<KeyBinding>>(const <KeyBinding>{});
        addTearDown(pressed.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LayeredKeyboardScope.internal(
                controller: controller,
                theme: fixedTheme,
                feedback: KeyboardFeedback.none,
                showPressPopups: false,
                enableFocusNavigation: false,
                scaleFactor: 1.0,
                pressedBindings: pressed,
                textInputAction: TextInputAction.search,
                semanticLabelBuilder: (details) => 'Custom Submit',
                child: const Center(
                  child: SizedBox(
                    width: 200,
                    height: 80,
                    child: Row(
                      children: [
                        vk.LayeredKeyboardKey(
                          binding: enterBinding,
                          theme: fixedTheme,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final handle = tester.ensureSemantics();

        expect(find.semantics.byLabel('Custom Submit'), findsOneWidget);
        expect(find.semantics.byLabel('Search'), findsNothing);

        handle.dispose();
      },
    );
  });

  group('Toggle semantics', () {
    testWidgets('Shift reports hasToggledState and isToggled when active', (
      tester,
    ) async {
      final controller = await pumpKeyboard(tester);
      final handle = tester.ensureSemantics();

      SemanticsNode findShiftNode() =>
          find.semantics.byLabel('Shift').evaluate().single;
      var shiftNode = findShiftNode();
      expect(
        hasToggledState(shiftNode),
        isTrue,
        reason: 'Shift is a toggle key even while off',
      );
      expect(isToggled(shiftNode), isFalse);

      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();
      shiftNode = findShiftNode();
      expect(hasToggledState(shiftNode), isTrue);
      expect(isToggled(shiftNode), isTrue);

      final spaceNode = find.semantics.byLabel('Space').evaluate().single;
      expect(hasToggledState(spaceNode), isFalse);
      expect(isToggled(spaceNode), isFalse);

      handle.dispose();
    });
  });

  group('Shift and Caps Lock visuals', () {
    Finder findShiftKey() => find.byWidgetPredicate(
      (w) => w is LayeredKeyboardKey && w.binding.action is ShiftAction,
    );

    Color shiftBackgroundColor(WidgetTester tester) {
      final finder = find.descendant(
        of: findShiftKey(),
        matching: find.byType(AnimatedContainer),
      );
      final decoration =
          tester.widget<AnimatedContainer>(finder.first).decoration
              as BoxDecoration;
      return decoration.color!;
    }

    CustomPainter shiftPainter(WidgetTester tester) {
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: findShiftKey(), matching: find.byType(CustomPaint)),
      );
      return paint.painter!;
    }

    testWidgets('off, shifted and caps lock render distinct states', (
      tester,
    ) async {
      final controller = await pumpKeyboard(tester);
      await tester.pumpAndSettle();

      expect(findShiftKey(), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_capslock), findsNothing);
      final offPainter = shiftPainter(tester);
      expect(shiftBackgroundColor(tester), fixedTheme.actionKeyColor);

      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();
      final shiftedPainter = shiftPainter(tester);
      expect(shiftBackgroundColor(tester), fixedTheme.actionKeyActiveColor);
      expect(shiftedPainter.shouldRepaint(offPainter), isTrue);

      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.capsLock()));
      await tester.pumpAndSettle();
      final capsPainter = shiftPainter(tester);
      expect(shiftBackgroundColor(tester), fixedTheme.actionKeyActiveColor);
      expect(capsPainter.shouldRepaint(shiftedPainter), isTrue);
    });
  });

  Keymap oneKeyKeymap(KeyBinding binding) => Keymap(
    name: 'single',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [binding],
      ]),
    ],
  );

  group('Semantic tap lifecycle', () {
    const charKey = KeyBinding(
      action: KeyboardAction.character('a'),
      label: 'a',
    );

    testWidgets('semantic tap emits the full lifecycle with feedback', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final feedback = RecordingFeedback();
      final controller = LayeredKeyboardController(
        keymap: oneKeyKeymap(charKey),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: fixedTheme,
              behavior: const KeyboardBehavior(showPressPopups: false),
              feedback: feedback,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      tester.semantics.tap(find.semantics.byLabel('a'));
      await tester.pumpAndSettle();

      expect(events.map((e) => e.type).toList(), [
        LayeredKeyboardEventType.keyDown,
        LayeredKeyboardEventType.keyTap,
        LayeredKeyboardEventType.keyUp,
      ], reason: 'events=$events');
      expect(feedback.types, [
        KeyboardFeedbackType.press,
        KeyboardFeedbackType.release,
      ]);
      handle.dispose();
    });

    testWidgets('momentary layer semantic tap leaves no held layer', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      const momentaryKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '⇄',
      );
      final controller = LayeredKeyboardController(
        keymap: Keymap(
          name: 'momentary',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [momentaryKey],
            ]),
            KeyboardLayer.rows('symbols', [
              [
                const KeyBinding(
                  action: KeyboardAction.character('1'),
                  label: '1',
                ),
              ],
            ]),
          ],
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: fixedTheme,
              behavior: const KeyboardBehavior(showPressPopups: false),
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      tester.semantics.tap(find.semantics.byLabel('Hold symbols layer'));
      await tester.pumpAndSettle();

      expect(events.map((e) => e.type).toList(), [
        LayeredKeyboardEventType.keyDown,
        LayeredKeyboardEventType.keyTap,
        LayeredKeyboardEventType.keyUp,
      ], reason: 'events=$events');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      expect(controller.currentLayerName, 'default');
      handle.dispose();
    });
  });

  group('Focused key lifecycle', () {
    Keymap twoLayerKeymap() => Keymap(
      name: 'focus',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [const KeyBinding(action: KeyboardAction.character('a'), label: 'a')],
        ]),
        KeyboardLayer.rows('symbols', [
          [const KeyBinding(action: KeyboardAction.character('1'), label: '1')],
        ]),
      ],
    );

    Future<LayeredKeyboardController> pumpFocusable(WidgetTester tester) async {
      final controller = LayeredKeyboardController(keymap: twoLayerKeymap());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: fixedTheme,
              behavior: const KeyboardBehavior(
                enableFocusNavigation: true,
                showPressPopups: false,
              ),
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      return controller;
    }

    testWidgets('layer switch replaces the stale focused binding', (
      tester,
    ) async {
      final controller = await pumpFocusable(tester);
      await tester.pumpAndSettle();
      final oldDefinition = controller.keymap
          .layerFor('default')
          .bindings
          .values
          .first;

      Focus.of(tester.element(find.text('a').first)).requestFocus();
      await tester.pump();
      expect(controller.focusedBinding, same(oldDefinition));

      controller.switchLayer('symbols');
      await tester.pumpAndSettle();
      final newDefinition = controller.keymap
          .layerFor('symbols')
          .bindings
          .values
          .first;

      expect(
        identical(controller.focusedBinding, oldDefinition),
        isFalse,
        reason: 'focus must not stay on the previous layer binding',
      );
      expect(
        controller.focusedBinding,
        anyOf(isNull, same(newDefinition)),
        reason: 'focusedBinding=${controller.focusedBinding}',
      );
    });

    testWidgets('disposing a focused key clears focusedBinding', (
      tester,
    ) async {
      final controller = await pumpFocusable(tester);
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('a').first)).requestFocus();
      await tester.pump();
      expect(controller.focusedBinding, isNotNull);

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
      expect(controller.focusedBinding, isNull);
    });

    testWidgets('ordinary unfocus clears focusedBinding', (tester) async {
      final controller = await pumpFocusable(tester);
      await tester.pumpAndSettle();
      final focusNode = Focus.of(tester.element(find.text('a').first));
      focusNode.requestFocus();
      await tester.pump();
      expect(controller.focusedBinding, isNotNull);

      focusNode.unfocus();
      await tester.pumpAndSettle();
      expect(controller.focusedBinding, isNull);
    });
  });

  group('Duplicate announcements', () {
    testWidgets('corner alternate hints are not separately announced', (
      tester,
    ) async {
      await pumpKeyboard(tester);
      final handle = tester.ensureSemantics();

      expect(find.text('@'), findsOneWidget, reason: 'hint is drawn visually');
      expect(find.semantics.byLabel('@'), findsNothing);

      handle.dispose();
    });

    testWidgets('alternate hint text uses readable alpha', (tester) async {
      await pumpKeyboard(tester);
      final hint = tester.widget<Text>(find.text('@'));
      final color = hint.style?.color;
      expect(color, isNotNull);
      expect(color!.a, greaterThanOrEqualTo(0.6));
    });
  });

  group('Spacebar haptics', () {
    const hapticConfig = KeyboardHapticFeedback(
      press: KeyboardHapticType.light,
      longPress: KeyboardHapticType.heavy,
      modifierPress: KeyboardHapticType.none,
      alternateHover: KeyboardHapticType.none,
      cursorMove: KeyboardHapticType.none,
      deleteWord: KeyboardHapticType.none,
      backspaceRepeat: KeyboardHapticType.none,
    );
    const longPressHaptic =
        'HapticFeedback.vibrate:HapticFeedbackType.heavyImpact';

    List<String> mockHaptics() {
      final calls = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (
        MethodCall call,
      ) async {
        // Flutter 3.50 routes all impact haptics through HapticFeedback.vibrate
        // and distinguishes them by the argument.
        calls.add('${call.method}:${call.arguments}');
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      return calls;
    }

    Keymap singleKeyKeymap(KeyBinding binding) => Keymap(
      name: 'single',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [binding],
        ]),
      ],
    );

    Future<void> pumpSingleKeyKeyboard(
      WidgetTester tester, {
      required LayeredKeyboardController controller,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: fixedTheme,
              behavior: const KeyboardBehavior(showPressPopups: false),
              feedback: hapticConfig,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('holding space emits no long-press haptic', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: singleKeyKeymap(
          const KeyBinding(action: KeyboardAction.space()),
        ),
      );
      addTearDown(controller.dispose);
      final calls = mockHaptics();
      await pumpSingleKeyKeyboard(tester, controller: controller);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      // Tap-down haptic proves the gesture/haptic wiring is live; the
      // long-press-start haptic must be suppressed for space.
      expect(
        calls,
        contains('HapticFeedback.vibrate:HapticFeedbackType.lightImpact'),
        reason: 'calls=$calls',
      );
      expect(calls, isNot(contains(longPressHaptic)), reason: 'calls=$calls');
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('long-press haptic still fires for regular keys', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: singleKeyKeymap(
          const KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
            alternates: [
              KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
            ],
          ),
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      final calls = mockHaptics();
      await pumpSingleKeyKeyboard(tester, controller: controller);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(KeyGestureHandler)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(events, isNotEmpty, reason: 'events=$events calls=$calls');
      expect(calls, contains(longPressHaptic), reason: 'calls=$calls');
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
  group('Semantic long-press opens alternates', () {
    testWidgets('long-press on a key with alternates opens and selects one', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: fixedTheme,
              behavior: const KeyboardBehavior(showPressPopups: false),
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final semanticsHandle = tester.ensureSemantics();

      tester.semantics.longPress(find.semantics.byLabel('e'));
      await tester.pumpAndSettle();
      expect(find.byType(AlternatePopup), findsOneWidget);

      final target = UsEnKeymap.standard
          .layerFor('default')
          .bindings
          .values
          .firstWhere(
            (key) => key.action == const KeyboardAction.character('e'),
          )
          .alternates
          .first;
      await tester.tap(
        find.descendant(
          of: find.byType(AlternatePopup),
          matching: find.text(target.label!),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        events.where(
          (event) =>
              event.type == LayeredKeyboardEventType.keyTap &&
              event.alternate == target,
        ),
        isNotEmpty,
      );
      expect(find.byType(AlternatePopup), findsNothing);
      semanticsHandle.dispose();
    });
  });
}
