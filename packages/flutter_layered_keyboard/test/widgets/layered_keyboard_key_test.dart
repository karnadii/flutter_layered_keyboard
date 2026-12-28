import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';

void main() {
  const keyA = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
  const keyB = KeyBinding(action: KeyboardAction.character('b'), label: 'b');

  Future<void> pumpWithDefinition(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
    required ValueNotifier<KeyBinding> binding,
    bool showPressPopups = false,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<KeyBinding>(
          valueListenable: binding,
          builder: (context, current, _) {
            return LayeredKeyboard(
              controller: controller,
              behavior: KeyboardBehavior(showPressPopups: showPressPopups),
              feedback: KeyboardFeedback.none,
              keyBuilder: (context, details) {
                // No Key: the layout body must reuse the same LayeredKeyboardKey
                // State when the binding changes during a layer switch. Only
                // the 'a' key is swapped so the other keys remain a stable
                // backdrop.
                final def = details.binding;
                final chosen = def.action == const KeyboardAction.character('a')
                    ? current
                    : def;
                return LayeredKeyboardKey(binding: chosen);
              },
            );
          },
        ),
      ),
    );
  }

  testWidgets('binding swap resyncs pressed state on the reused State', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final binding = ValueNotifier<KeyBinding>(keyA);
    addTearDown(binding.dispose);

    await pumpWithDefinition(tester, controller: controller, binding: binding);
    await tester.pumpAndSettle();
    KeyboardRuntime.of(controller).pressBinding(keyA);
    await tester.pump();

    final handlerFinder = find.byWidgetPredicate(
      (w) => w is KeyGestureHandler && w.binding == keyA,
    );
    final handler = tester.widget<KeyGestureHandler>(handlerFinder);
    expect(handler.isPressedOverride, isTrue);

    binding.value = keyB;
    await tester.pump();

    final updated = tester.widget<KeyGestureHandler>(
      find.byWidgetPredicate(
        (w) => w is KeyGestureHandler && w.binding == keyB,
      ),
    );
    expect(updated.isPressedOverride, isFalse);
  });

  testWidgets('binding swap dismisses a press popup owned by the old key', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final binding = ValueNotifier<KeyBinding>(keyA);
    addTearDown(binding.dispose);

    await pumpWithDefinition(
      tester,
      controller: controller,
      binding: binding,
      showPressPopups: true,
    );
    await tester.pumpAndSettle();

    final keyFinder = find.byWidgetPredicate(
      (w) => w is KeyGestureHandler && w.binding == keyA,
    );
    final gesture = await tester.startGesture(tester.getCenter(keyFinder));
    await tester.pumpAndSettle();
    expect(find.byType(KeyPopup), findsOneWidget);

    binding.value = keyB;
    await tester.pumpAndSettle();
    expect(find.byType(KeyPopup), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'semantic long-press is absent on plain keys but present on custom actions',
    (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(home: LayeredKeyboard(controller: controller)),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      tester.semantics.longPress(find.semantics.byLabel('a'));
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
        isEmpty,
        reason: 'plain character keys must not advertise a long-press action',
      );
      handle.dispose();

      final customController = LayeredKeyboardController(
        keymap: Keymap(
          name: 'custom',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [
                const KeyBinding(
                  action: KeyboardAction.custom('inspect'),
                  label: 'Inspect',
                ),
              ],
            ]),
          ],
        ),
        onKeyEvent: events.add,
      );
      addTearDown(customController.dispose);
      await tester.pumpWidget(
        MaterialApp(home: LayeredKeyboard(controller: customController)),
      );
      await tester.pumpAndSettle();
      final customHandle = tester.ensureSemantics();

      // CustomAction's semantic label resolves to its id, not the visual label.
      tester.semantics.longPress(find.semantics.byLabel('inspect'));
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyLongPress),
        isNotEmpty,
        reason: 'custom actions keep their long-press semantics',
      );
      customHandle.dispose();
    },
  );
}
