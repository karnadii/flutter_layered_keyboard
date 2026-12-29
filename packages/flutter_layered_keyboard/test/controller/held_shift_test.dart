// Shift held under other keys, and a modifier held with a hold-tap (ZMK &mt),
// last until their own lift.
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('letters typed under a held Shift are capitals, then it ends', (
    tester,
  ) async {
    final text = TextEditingController();
    final target = TextEditingControllerTarget(text);
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('default', const [
            [
              KeyBinding(action: KeyboardAction.shift(), label: 'shift'),
              KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
              KeyBinding(action: KeyboardAction.character('b'), label: 'b'),
            ],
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
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));

    final shift = await tester.startGesture(
      tester.getCenter(find.text('shift')),
      pointer: 7,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(a, pointer: 8);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(b, pointer: 9);
    await tester.pump(const Duration(milliseconds: 600));
    await shift.up();
    await tester.pumpAndSettle();

    expect(text.text, 'AB');
    expect(controller.isCapsLocked, isFalse);
    expect(controller.isShifted, isFalse);
  });

  test('a modifier held with a hold-tap lasts for every key typed', () async {
    const mt = KeyBinding(
      action: KeyboardAction.holdTap(
        tap: KeyboardAction.character('f'),
        hold: KeyboardAction.modifier(ModifierType.shift),
        tappingTerm: Duration(milliseconds: 5),
      ),
      label: 'f',
    );
    const mc = KeyBinding(
      action: KeyboardAction.holdTap(
        tap: KeyboardAction.character('j'),
        hold: KeyboardAction.modifier(ModifierType.ctrl),
        tappingTerm: Duration(milliseconds: 5),
      ),
      label: 'j',
    );
    final taps = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('default', [
            [mt, mc, KeyBinding.character('a'), KeyBinding.character('b')],
          ]),
        ],
      ),
      onActivation: taps.add,
    );
    addTearDown(controller.dispose);

    controller.pressKey('auto:0:0');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(controller.isShifted, isTrue);
    controller
      ..tapBinding(KeyBinding.character('a'))
      ..tapBinding(KeyBinding.character('b'))
      ..releaseKey('auto:0:0');
    expect(taps.map((event) => event.character), ['A', 'B']);

    taps.clear();
    controller.pressKey('auto:0:1');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    controller
      ..tapBinding(KeyBinding.character('a'))
      ..tapBinding(KeyBinding.character('b'))
      ..releaseKey('auto:0:1');
    expect(taps.map((event) => event.modifiers.contains(ModifierType.ctrl)), [
      true,
      true,
    ]);
  });

  group('Shift held while another key is pressed', () {
    const shift = KeyBinding(action: KeyboardAction.shift(), label: 'shift');
    late LayeredKeyboardController controller;
    late List<LayeredKeyboardEvent> events;

    setUp(() {
      events = [];
      controller = LayeredKeyboardController(
        keymap: Keymap(
          name: 't',
          layers: [
            KeyboardLayer.rows('default', [
              [shift, KeyBinding.character('a'), KeyBinding.character('b')],
            ]),
          ],
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
    });

    List<String?> typed() => [
      for (final event in events)
        if (event.type == LayeredKeyboardEventType.keyTap) event.character,
    ];

    test('its own lift is no tap, and what was before comes back', () {
      controller
        ..pressKey('auto:0:0')
        ..pressKey('auto:0:1')
        ..releaseKey('auto:0:1')
        ..releaseKey('auto:0:0');
      expect(typed(), ['A']);
      expect(controller.isShifted, isFalse);
      expect(controller.isModifierActive(ModifierType.shift), isFalse);
    });

    test('a lone press is a tap as before', () {
      controller
        ..pressKey('auto:0:0')
        ..releaseKey('auto:0:0');
      expect(controller.isShifted, isTrue);
    });

    test('a letter that is still down when Shift lifts is a capital', () {
      controller
        ..pressKey('auto:0:0')
        ..pressKey('auto:0:1')
        ..releaseKey('auto:0:0')
        ..releaseKey('auto:0:1');
      expect(typed(), ['A']);
      expect(controller.isShifted, isFalse);
    });

    test('a letter that went down before Shift is not', () {
      controller
        ..pressKey('auto:0:1')
        ..pressKey('auto:0:0')
        ..releaseKey('auto:0:1')
        ..releaseKey('auto:0:0');
      expect(typed(), ['a', null]);
      expect(controller.isShifted, isTrue, reason: 'Shift was tapped');
    });

    test('Caps Lock stays on through it', () {
      controller
        ..setCapsLock(true)
        ..pressKey('auto:0:0')
        ..pressKey('auto:0:1')
        ..releaseKey('auto:0:1')
        ..releaseKey('auto:0:0');
      expect(typed(), ['A']);
      expect(controller.isCapsLocked, isTrue);
    });

    test('automatic Shift waits for the lift', () {
      controller
        ..pressKey('auto:0:0')
        ..pressKey('auto:0:1')
        ..releaseKey('auto:0:1')
        ..setShift(false, isAutomatic: true);
      expect(controller.isShifted, isTrue, reason: 'still held');
      controller
        ..setShift(true, isAutomatic: true)
        ..releaseKey('auto:0:0');
      expect(controller.isShifted, isTrue);
      expect(controller.isShiftAutomatic, isTrue);
    });

    test('a tap without a press of its own takes the held Shift too', () {
      controller
        ..pressKey('auto:0:0')
        ..tapBinding(const KeyBinding(action: KeyboardAction.arrowRight()));
      expect(events.last.isShifted, isTrue);
      controller.releaseKey('auto:0:0');
      expect(controller.isShifted, isFalse);
    });

    test('letters after a hold that locked capitals end it at the lift', () {
      fakeAsync((async) {
        controller.pressKey('auto:0:0');
        async.elapse(const Duration(seconds: 1));
        expect(controller.isCapsLocked, isTrue);
        controller
          ..pressKey('auto:0:1')
          ..releaseKey('auto:0:1')
          ..releaseKey('auto:0:0');
        expect(typed(), ['A']);
        expect(controller.isCapsLocked, isFalse);
        expect(controller.isShifted, isFalse);
      });
    });

    test('another keymap forgets the held Shift', () {
      controller.pressKey('auto:0:0');
      controller.pressKey('auto:0:1');
      controller.keymap = UsEnKeymap.standard;
      expect(controller.isShifted, isFalse);
      controller.releaseKey('auto:0:0');
      expect(controller.isShifted, isFalse);
    });
  });
}
