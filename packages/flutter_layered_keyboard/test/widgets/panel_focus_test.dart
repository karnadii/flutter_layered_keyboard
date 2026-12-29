// A panel takes the focus from the keys, and never from a text field.
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<(FocusNode, LayeredKeyboardController)> pump(
    WidgetTester tester,
  ) async {
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'k',
        layers: [
          KeyboardLayer.rows('base', [
            [
              KeyBinding.character('a'),
              const KeyBinding(
                action: KeyboardAction.openPanel('emoji'),
                label: 'open',
              ),
            ],
          ]),
        ],
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Column(
            children: [
              EditableText(
                controller: text,
                focusNode: focus,
                style: const TextStyle(fontSize: 14),
                cursorColor: const Color(0xFF000000),
                backgroundCursorColor: const Color(0xFF000000),
              ),
              const Spacer(),
              LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
                behavior: const KeyboardBehavior(enableFocusNavigation: true),
                panels: {
                  'emoji': KeyboardPanel(
                    builder: (context, panel) => const Text('panel body'),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
    return (focus, controller);
  }

  testWidgets('a panel opened by touch leaves the focus in the text field', (
    tester,
  ) async {
    final (focus, controller) = await pump(tester);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);

    await tester.tap(find.text('a'));
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue, reason: 'a letter keeps the focus');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('panel body'), findsOneWidget);
    expect(focus.hasPrimaryFocus, isTrue, reason: 'opening a panel by touch');

    controller.panels.close();
    await tester.pumpAndSettle();
    expect(find.text('panel body'), findsNothing);
    expect(focus.hasPrimaryFocus, isTrue, reason: 'closing it again');
  });

  testWidgets('a panel opened from a focused key takes the focus', (
    tester,
  ) async {
    final (focus, _) = await pump(tester);
    Focus.of(tester.element(find.text('open'))).requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('panel body'), findsOneWidget);
    expect(focus.hasPrimaryFocus, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      contains('LayeredKeyboard panel'),
    );
  });
}
