import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _q = KeyBinding(action: KeyboardAction.character('q'), label: 'q');
const _w = KeyBinding(action: KeyboardAction.character('w'), label: 'w');
const _x = KeyBinding(action: KeyboardAction.character('x'), label: 'x');

Keymap _keymap([
  List<List<KeyBinding>> rows = const [
    [_q, _w],
  ],
]) => Keymap(
  name: 'focus',
  defaultLayerName: 'default',
  layers: [KeyboardLayer.rows('default', rows)],
);

/// What happened, as `type:label` strings.
List<String> _log(List<LayeredKeyboardEvent> events) =>
    events.map((event) => '${event.type.name}:${event.binding.label}').toList();

void main() {
  /// Hosts [controller]'s keyboard under a `ValueListenableBuilder` of its
  /// pressed keys, so a notification during build would throw.
  Future<void> pumpHost(
    WidgetTester tester,
    LayeredKeyboardController controller,
    Widget? keyboard,
  ) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<Set<KeyBinding>>(
                    valueListenable: controller.pressedBindings,
                    builder: (context, pressed, _) => Text(
                      'down:${pressed.map((key) => key.label).join(',')}',
                    ),
                  ),
                  keyboard ?? const SizedBox.shrink(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> focus(WidgetTester tester, Finder finder) async {
    Focus.of(tester.element(finder.first)).requestFocus();
    await tester.pump();
    await tester.pump();
  }

  LayeredKeyboardController controllerFor(Keymap keymap) {
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    return controller;
  }

  Widget keyboard(LayeredKeyboardController controller) => LayeredKeyboard(
    controller: controller,
    behavior: const KeyboardBehavior(enableFocusNavigation: true),
    feedback: KeyboardFeedback.none,
    theme: KeyboardTheme.materialLight,
  );

  group('select key press ownership', () {
    for (final select in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.select,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('${select.keyLabel} presses and releases the focused key', (
        tester,
      ) async {
        final controller = controllerFor(_keymap());
        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);
        await pumpHost(tester, controller, keyboard(controller));
        await focus(tester, find.text('q'));

        await tester.sendKeyDownEvent(select);
        await tester.pump();
        expect(controller.pressedBindings.value, {_q});

        await tester.sendKeyUpEvent(select);
        await tester.pumpAndSettle();
        expect(controller.pressedBindings.value, isEmpty);
        expect(_log(events), ['keyDown:q', 'keyTap:q', 'keyUp:q']);
      });
    }

    testWidgets('moving focus mid-press releases the key it started on', (
      tester,
    ) async {
      final controller = controllerFor(_keymap());
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('q'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.pressedBindings.value, {_q});

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.pressedBindings.value, isEmpty);
      expect(_log(events), [
        'keyDown:q',
        'keyUp:q',
      ], reason: 'w must not type without being pressed');
    });

    testWidgets('a repeat after moving focus shouldRepeat nothing', (
      tester,
    ) async {
      final controller = controllerFor(_keymap());
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('q'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(
        events.where(
          (event) => event.type == LayeredKeyboardEventType.keyRepeat,
        ),
        isEmpty,
        reason: 'the repeat belongs to the key that was pressed',
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    });

    testWidgets('repeating a held select key shouldRepeat its own key', (
      tester,
    ) async {
      final controller = controllerFor(_keymap());
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('q'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(_log(events), ['keyDown:q', 'keyRepeat:q', 'keyTap:q', 'keyUp:q']);
    });

    testWidgets('unfocusing mid-press releases the key', (tester) async {
      final controller = controllerFor(_keymap());
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('q'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.pressedBindings.value, isEmpty);
      expect(_log(events), ['keyDown:q', 'keyUp:q']);
    });

    testWidgets('removing the key widget releases its press for the host', (
      tester,
    ) async {
      final controller = controllerFor(_keymap());
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('q'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('down:q'), findsOneWidget);

      await pumpHost(tester, controller, null);

      expect(tester.takeException(), isNull);
      expect(find.text('down:'), findsOneWidget);
      expect(controller.pressedBindings.value, isEmpty);
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });

    testWidgets('a keymap change releases the press on the old key', (
      tester,
    ) async {
      final controller = controllerFor(_keymap());
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('q'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      controller.keymap = _keymap(const [
        [_x],
      ]);
      await tester.pumpAndSettle();

      expect(controller.pressedBindings.value, isEmpty);
      expect(
        events.where(
          (event) =>
              event.type == LayeredKeyboardEventType.keyTap &&
              identical(event.binding, _x),
        ),
        isEmpty,
        reason: 'x was never pressed',
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    });

    testWidgets('a controller change releases the press on the old one', (
      tester,
    ) async {
      final first = controllerFor(_keymap());
      final second = controllerFor(_keymap());
      final firstEvents = <LayeredKeyboardEvent>[];
      first.addKeyEventListener(firstEvents.add);
      await pumpHost(tester, first, keyboard(first));
      await focus(tester, find.text('q'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(first.pressedBindings.value, {_q});

      await pumpHost(tester, second, keyboard(second));

      expect(first.pressedBindings.value, isEmpty);
      expect(second.pressedBindings.value, isEmpty);
      expect(
        firstEvents.where(
          (event) => event.type == LayeredKeyboardEventType.keyUp,
        ),
        hasLength(1),
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    });

    testWidgets('a momentary layer press unwinds after its key changes', (
      tester,
    ) async {
      final layerKey = KeyBinding.layerMomentary('symbols', label: '?123');
      final controller = controllerFor(
        Keymap(
          name: 'layers',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [layerKey],
            ]),
            KeyboardLayer.rows('symbols', [
              [_x],
            ]),
          ],
        ),
      );
      await pumpHost(tester, controller, keyboard(controller));
      await focus(tester, find.text('?123'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      expect(controller.currentLayerName, 'symbols');

      await tester.pumpAndSettle();
      expect(
        controller.currentLayerName,
        'default',
        reason: 'the held layer is let go when its key is replaced',
      );
      expect(controller.pressedBindings.value, isEmpty);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    });

    testWidgets('a held shift releases its caps timer', (tester) async {
      const shift = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
      final controller = LayeredKeyboardController(
        keymap: _keymap(const [
          [shift],
        ]),
        shiftLongPressDuration: const Duration(milliseconds: 50),
      );
      addTearDown(controller.dispose);
      await pumpHost(tester, controller, keyboard(controller));
      await focus(
        tester,
        find.descendant(
          of: find.byType(LayeredKeyboardKey),
          matching: find.byType(AnimatedScale),
        ),
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 80));
      expect(controller.isCapsLocked, isTrue);
      expect(controller.pressedBindings.value, {shift});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.pressedBindings.value, isEmpty);
    });

    testWidgets('gives the feedback of a touch', (tester) async {
      final controller = controllerFor(_keymap());
      final feedback = RecordingFeedback();
      await pumpHost(
        tester,
        controller,
        LayeredKeyboard(
          controller: controller,
          behavior: const KeyboardBehavior(enableFocusNavigation: true),
          feedback: feedback,
        ),
      );
      await focus(tester, find.text('q'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      expect(feedback.events.map((event) => event.type), [
        KeyboardFeedbackType.press,
      ]);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      expect(feedback.events.map((event) => (event.type, event.key)), [
        (KeyboardFeedbackType.press, _q),
        (KeyboardFeedbackType.release, _q),
      ]);
    });
  });
}
