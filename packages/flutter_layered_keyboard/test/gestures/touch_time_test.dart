// Double taps go by when the finger made them, not by when a busy app got to
// the touch.
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<LayeredKeyboardController> pump(
    WidgetTester tester,
    DateTime Function() clock,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('default', const [
            [
              KeyBinding(action: KeyboardAction.shift(), label: 'shift'),
              KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
            ],
          ]),
        ],
      ),
      clock: clock,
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
    return controller;
  }

  /// A tap the finger made at [at], whatever the time is now.
  Future<void> tapAt(WidgetTester tester, Offset where, Duration at) async {
    final pointer = TestPointer(at.inMilliseconds, PointerDeviceKind.touch);
    await tester.sendEventToBinding(pointer.down(where, timeStamp: at));
    await tester.sendEventToBinding(
      pointer.up(timeStamp: at + const Duration(milliseconds: 40)),
    );
    await tester.pump();
  }

  testWidgets('a quick double tap on Shift that a slow frame held up locks', (
    tester,
  ) async {
    var now = DateTime(2026);
    final controller = await pump(tester, () => now);
    final shift = tester.getCenter(find.text('shift'));

    await tapAt(tester, shift, const Duration(milliseconds: 1000));
    // The second tap came 150 ms after the first, but the app was busy and
    // only gets to it 600 ms later.
    now = now.add(const Duration(milliseconds: 600));
    await tapAt(tester, shift, const Duration(milliseconds: 1150));

    expect(controller.isCapsLocked, isTrue);
  });

  testWidgets('two slow taps that waited together are no double tap', (
    tester,
  ) async {
    var now = DateTime(2026);
    final controller = await pump(tester, () => now);
    final shift = tester.getCenter(find.text('shift'));

    await tapAt(tester, shift, const Duration(milliseconds: 1000));
    // The taps are 500 ms apart, handled within 10 ms.
    now = now.add(const Duration(milliseconds: 10));
    await tapAt(tester, shift, const Duration(milliseconds: 1500));

    expect(controller.isCapsLocked, isFalse);
  });
}
