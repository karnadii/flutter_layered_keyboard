// A listener that throws is reported, and stops neither the other listeners nor
// the key.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a throwing key listener does not stop typing', (tester) async {
    final text = TextEditingController();
    final target = TextEditingControllerTarget(text);
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      onKeyEvent: (event) {
        if (event.type == LayeredKeyboardEventType.keyTap) {
          throw StateError('analytics is down');
        }
      },
    )..attachTarget(target);
    addTearDown(() {
      controller.dispose();
      target.dispose();
      text.dispose();
    });
    controller.setShift(true);
    controller.tapBinding(KeyBinding.character('a'));
    expect(tester.takeException(), isStateError);
    expect(text.text, 'A', reason: 'the field is another listener');
    expect(controller.isShifted, isFalse, reason: 'one-shot Shift is spent');
  });

  testWidgets('an alternate whose listener throws still releases its key', (
    tester,
  ) async {
    var downs = 0;
    var ups = 0;
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('default', const [
            [
              KeyBinding(
                action: KeyboardAction.character('e'),
                label: 'e',
                alternates: [
                  KeyAlternate(
                    action: KeyboardAction.character('é'),
                    label: 'é',
                  ),
                ],
              ),
            ],
          ]),
        ],
      ),
      onKeyEvent: (event) {
        if (event.type == LayeredKeyboardEventType.keyDown) downs++;
        if (event.type == LayeredKeyboardEventType.keyUp) ups++;
        if (event.type == LayeredKeyboardEventType.keyTap) {
          throw StateError('boom');
        }
      },
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 400,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('é'), findsNWidgets(2), reason: 'the hint and the popup');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNotNull);

    expect(downs, 1);
    expect(ups, 1, reason: 'every keyDown gets exactly one release');
    expect(controller.pressedBindings.value, isEmpty);
    expect(find.text('é'), findsOneWidget, reason: 'the popup is gone');
  });

  test('a listener removed by an earlier one is not called any more', () {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final heard = <String>[];
    void second(LayeredKeyboardEvent event) => heard.add('second');
    controller
      ..addActivationListener((event) {
        heard.add('first');
        controller.removeActivationListener(second);
      })
      ..addActivationListener(second)
      ..addActivationListener((event) => heard.add('third'))
      ..tapBinding(KeyBinding.character('a'));
    expect(heard, ['first', 'third']);
  });
}
