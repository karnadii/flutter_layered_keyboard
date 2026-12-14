import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Hold-tap (&lt / &mt), shifted symbols, and macro sequences', () {
    testWidgets(
      '&lt triggers tap before tappingTerm and momentary layer on hold',
      (tester) async {
        final events = <LayeredKeyboardEvent>[];
        final keymap = Keymap(
          name: 'lt-test',
          defaultLayerName: 'base',
          layers: [
            KeyboardLayer.rows('base', [
              [
                const RowSpan(
                  KeyBinding(
                    action: KeyboardAction.holdTap(
                      tap: KeyboardAction.space(),
                      hold: KeyboardAction.layerMomentary('nav'),
                    ),
                    label: 'SPC/NAV',
                    role: KeyRole.space,
                  ),
                  2.0,
                ),
              ],
            ]),
            KeyboardLayer.rows('nav', [
              [
                const KeyBinding(
                  action: KeyboardAction.arrowLeft(),
                  label: '←',
                ),
                const KeyBinding(
                  action: KeyboardAction.arrowRight(),
                  label: '→',
                ),
              ],
            ]),
          ],
        );
        final controller = LayeredKeyboardController(
          keymap: keymap,
          tappingTerm: const Duration(milliseconds: 200),
          onKeyEvent: events.add,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LayeredKeyboard(
                controller: controller,
                feedback: KeyboardFeedback.none,
                behavior: const KeyboardBehavior(showPressPopups: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Short tap (< 200ms) emits Space tap and stays on base layer.
        await tester.tap(find.text('SPC/NAV'));
        await tester.pump();
        expect(controller.currentLayerName, 'base');
        final tapEvents = events
            .where((e) => e.type == LayeredKeyboardEventType.keyTap)
            .toList();
        expect(tapEvents, hasLength(1));
        expect(tapEvents.single.effectiveAction, const KeyboardAction.space());

        // 2. Hold past tappingTerm switches to nav even if unmounted, and unwinds
        // cleanly on pointer up.
        events.clear();
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('SPC/NAV')),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(controller.currentLayerName, 'nav');
        expect(find.text('←'), findsOneWidget);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(controller.currentLayerName, 'base');
        expect(
          events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
          isEmpty,
        );
      },
    );

    testWidgets(
      '&mt holds modifier past tappingTerm and releases on pointer up',
      (tester) async {
        final events = <LayeredKeyboardEvent>[];
        final controller = LayeredKeyboardController(
          keymap: Keymap(
            name: 'mt-test',
            defaultLayerName: 'base',
            layers: [
              KeyboardLayer.rows('base', [
                [
                  const KeyBinding(
                    action: KeyboardAction.holdTap(
                      tap: KeyboardAction.tab(),
                      hold: KeyboardAction.modifier(ModifierType.ctrl),
                      tappingTerm: Duration(milliseconds: 120),
                    ),
                    label: 'TAB',
                    legends: {
                      KeyLegendPosition.topRight: KeyLegend('Ctrl'),
                    },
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
                feedback: KeyboardFeedback.none,
                behavior: const KeyboardBehavior(showPressPopups: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('TAB')),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(controller.isModifierActive(ModifierType.ctrl), isTrue);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(controller.isModifierActive(ModifierType.ctrl), isFalse);
      },
    );

    testWidgets('cancelling or disposing mid hold-tap cancels pending timer', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: Keymap(
          name: 'cancel-test',
          defaultLayerName: 'base',
          layers: [
            KeyboardLayer.rows('base', [
              [
                const KeyBinding(
                  action: KeyboardAction.holdTap(
                    tap: KeyboardAction.character('z'),
                    hold: KeyboardAction.modifier(ModifierType.alt),
                  ),
                  label: 'z',
                ),
              ],
            ]),
          ],
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('z')),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.cancel();
      // Unmount immediately while previous timers could otherwise linger.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.isModifierActive(ModifierType.alt), isFalse);
    });

    test('shifted symbol pairs apply on Shift but not Caps Lock alone', () {
      final keyOne = KeyBinding.character('1', shifted: '!');
      final controller = LayeredKeyboardController(
        keymap: Keymap(
          name: 'shift-pair',
          defaultLayerName: 'base',
          layers: [
            KeyboardLayer.rows('base', [
              [keyOne],
            ]),
          ],
        ),
      );
      addTearDown(controller.dispose);

      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);
      controller.attachTarget(target);

      expect(keyOne.resolveLabel(isShifted: false, isCapsLocked: false), '1');
      expect(keyOne.resolveLabel(isShifted: true, isCapsLocked: false), '!');
      expect(keyOne.resolveLabel(isShifted: false, isCapsLocked: true), '1');

      controller.setShift(true);
      KeyboardRuntime.of(controller).tapBinding(keyOne);
      expect(text.text, '!');
      expect(controller.isShifted, isFalse);

      controller.setCapsLock(true);
      KeyboardRuntime.of(controller).tapBinding(keyOne);
      expect(text.text, '!1');
    });

    test('MacroSequenceAction executes multi-step editing sequence', () {
      final pairMacro = KeyBinding.macroSequence([
        const KeyboardAction.character('('),
        const KeyboardAction.character(')'),
        const KeyboardAction.arrowLeft(),
      ], label: '()');

      final controller = LayeredKeyboardController(
        keymap: Keymap(
          name: 'macro-seq',
          defaultLayerName: 'base',
          layers: [
            KeyboardLayer.rows('base', [
              [pairMacro],
            ]),
          ],
        ),
      );
      addTearDown(controller.dispose);

      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);
      controller.attachTarget(target);

      KeyboardRuntime.of(controller).tapBinding(pairMacro);
      expect(text.text, '()');
      expect(text.selection, const TextSelection.collapsed(offset: 1));
    });
  });
}
