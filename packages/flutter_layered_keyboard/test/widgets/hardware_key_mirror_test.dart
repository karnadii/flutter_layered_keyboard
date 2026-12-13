import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _keymap() => Keymap(
  name: 'mirror',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        KeyBinding.character('a'),
        KeyBinding.character('b'),
        const KeyBinding.space(),
        const KeyBinding.enter(),
      ],
    ]),
  ],
);

typedef _KeyCall = ({String keyId, bool isDown});

Future<LayeredKeyboardController> _pumpMirror(
  WidgetTester tester, {
  required List<_KeyCall> calls,
  bool runActions = false,
  bool consumeEvents = false,
  String? Function(KeyEvent event, Keymap keymap)? keyIdFor,
  Widget? below,
}) async {
  final controller = LayeredKeyboardController(keymap: _keymap());
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 400,
          child: HardwareKeyMirror(
            controller: controller,
            runActions: runActions,
            consumeEvents: consumeEvents,
            keyIdFor: keyIdFor,
            onKey: (keyId, {required bool isDown}) =>
                calls.add((keyId: keyId, isDown: isDown)),
            child:
                below ??
                LayeredKeyboard(
                  controller: controller,
                  theme: KeyboardTheme.materialLight,
                  feedback: KeyboardFeedback.none,
                  interaction: KeyboardInteraction.display,
                ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  group('HardwareKeyMirror', () {
    testWidgets('shows a down key pressed and releases it on key up', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});
      expect(calls, [(keyId: 'auto:0:0', isDown: true)]);

      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(calls, [
        (keyId: 'auto:0:0', isDown: true),
        (keyId: 'auto:0:0', isDown: true),
      ]);
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls.last, (keyId: 'auto:0:0', isDown: false));
    });

    testWidgets('without runActions no event is sent', (tester) async {
      final calls = <_KeyCall>[];
      final events = <LayeredKeyboardEvent>[];
      final controller = await _pumpMirror(tester, calls: calls);
      controller.addKeyEventListener(events.add);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
      await tester.pump();

      expect(events, isEmpty);
      expect(controller.pressedBindings.value, isEmpty);
    });

    testWidgets('with runActions the press goes through the normal path', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final events = <LayeredKeyboardEvent>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        runActions: true,
      );
      controller.addKeyEventListener(events.add);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        hasLength(1),
      );
      expect(controller.pressedBindings.value, isNotEmpty);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        hasLength(1),
      );
      expect(controller.pressedBindings.value, isEmpty);
      expect(controller.pressedKeyIds.value, isEmpty);
    });

    testWidgets('unmount releases everything it pressed', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0', 'auto:0:1'});

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      expect(controller.pressedKeyIds.value, isEmpty);
      // Clean-up on unmount does not report presses to the host.
      expect(calls.where((c) => !c.isDown), isEmpty);
    });

    testWidgets('losing focus releases everything it pressed', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await tester.pump();

      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls.last, (keyId: 'auto:0:0', isDown: false));

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
    });

    testWidgets('a custom keyIdFor chooses the slot', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        keyIdFor: (event, keymap) =>
            event.logicalKey == LogicalKeyboardKey.keyA ? 'auto:0:1' : null,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:1'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
    });

    for (final consume in [false, true]) {
      testWidgets('consumeEvents $consume is returned as handled', (
        tester,
      ) async {
        var focusedKeys = 0;
        final controller = LayeredKeyboardController(keymap: _keymap());
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => Focus(
              autofocus: true,
              onKeyEvent: (node, event) {
                focusedKeys++;
                return KeyEventResult.ignored;
              },
              child: SizedBox(
                width: 400,
                child: HardwareKeyMirror(
                  controller: controller,
                  consumeEvents: consume,
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final handled = await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
        await tester.pump();

        // Every HardwareKeyboard handler runs (the focused node's
        // handler, which ignored the event, included); what
        // consuming changes is the handled result reported for
        // the event.
        expect(handled, consume);
        expect(focusedKeys, 1);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
      });
    }
  });
}
