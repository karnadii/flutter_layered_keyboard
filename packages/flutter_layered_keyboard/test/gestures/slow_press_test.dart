// A tap held a little too long, or one that drifts inside its key, still types.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TextEditingController text;
  late LayeredKeyboardController controller;

  Future<void> pump(WidgetTester tester) async {
    text = TextEditingController();
    final target = TextEditingControllerTarget(text);
    controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('default', const [
            [
              KeyBinding(action: KeyboardAction.shift(), label: 'shift'),
              KeyBinding(action: KeyboardAction.character('b'), label: 'b'),
              KeyBinding(action: KeyboardAction.layerTo('num'), label: '123'),
            ],
          ]),
          KeyboardLayer.rows('num', const [
            [KeyBinding(action: KeyboardAction.character('1'), label: '1')],
          ]),
        ],
      ),
    )..attachTarget(target);
    addTearDown(() {
      controller.dispose();
      target.dispose();
      text.dispose();
    });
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
  }

  Future<void> press(WidgetTester tester, String label, int ms) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(label)),
    );
    await tester.pump(Duration(milliseconds: ms));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('a 350 ms press on Shift is a tap, below the caps lock time', (
    tester,
  ) async {
    await pump(tester);
    await press(tester, 'shift', 350);
    expect(controller.isShifted || controller.isCapsLocked, isTrue);
  });

  testWidgets('a 350 ms press on a page key opens the page', (tester) async {
    await pump(tester);
    await press(tester, '123', 350);
    expect(controller.currentLayerName, 'num');
  });

  testWidgets('a 350 ms press on a letter without alternates types it', (
    tester,
  ) async {
    await pump(tester);
    await press(tester, 'b', 350);
    expect(text.text, 'b');
  });

  testWidgets('a quick tap that drifts 25 px inside its key types it', (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(tester.getCenter(find.text('b')));
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(text.text, 'b');
  });
}
