import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';
import 'keyboard_harness.dart';

void main() {
  late FakeDeviceOutput fakeOutput;

  setUp(() {
    fakeOutput = FakeDeviceOutput(
      mouseButtons: 5,
      hasGamepad: true,
      hasTouchpad: true,
    );
  });

  tearDown(() => fakeOutput.dispose());

  Future<LayeredKeyboardController> pumpDeviceKeyboard(
    WidgetTester tester,
    List<KeyBinding> keys, {
    KeyboardOutput? output,
    KeyboardFeedback feedback = KeyboardFeedback.none,
    TargetKeyboardLayout? targetLayout,
  }) async {
    if (targetLayout != null) {
      fakeOutput.dispose();
      fakeOutput = FakeDeviceOutput(
        targetLayout: targetLayout,
        mouseButtons: 5,
        hasGamepad: true,
        hasTouchpad: true,
      );
    }
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'test',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [keys]),
        ],
      ),
      deviceOutput: fakeOutput,
      output: output,
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      LayeredKeyboard(controller: controller, feedback: feedback),
    );
    return controller;
  }

  const deviceKey = KeyBinding(
    action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
    label: 'A',
  );

  testWidgets('presses on pointer down and releases on pointer up', (
    tester,
  ) async {
    await pumpDeviceKeyboard(tester, [deviceKey]);

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();

    expect(fakeOutput.heldKeys, [PhysicalKeyboardKey.keyA]);

    await gesture.up();
    await tester.pump();

    expect(fakeOutput.heldKeys, isEmpty);
  });

  testWidgets('a moved finger keeps the device key held', (tester) async {
    await pumpDeviceKeyboard(tester, [deviceKey]);

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();
    await gesture.moveBy(const Offset(200, 200));
    await tester.pump();

    expect(fakeOutput.heldKeys, [PhysicalKeyboardKey.keyA]);

    await gesture.up();
    await tester.pump();

    expect(fakeOutput.heldKeys, isEmpty);
  });

  testWidgets('holds without repeat or long press', (tester) async {
    final feedback = RecordingFeedback();
    final controller = await pumpDeviceKeyboard(tester, [
      deviceKey,
    ], feedback: feedback);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump(const Duration(milliseconds: 700));

    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyRepeat),
      isEmpty,
    );
    expect(
      events.where(
        (event) => event.type == LayeredKeyboardEventType.keyLongPress,
      ),
      isEmpty,
    );
    expect(feedback.types, isNot(contains(KeyboardFeedbackType.longPress)));

    await gesture.up();
    await tester.pump();
  });

  testWidgets('a layer change mid-hold releases exactly what went down', (
    tester,
  ) async {
    final controller = await pumpDeviceKeyboard(tester, [deviceKey]);
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();

    controller.keymap = Keymap(
      name: 'other',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [const KeyBinding(action: KeyboardAction.enter(), label: '↵')],
        ]),
      ],
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(fakeOutput.heldKeys, isEmpty);
  });

  testWidgets('a removed key still releases on lift', (tester) async {
    final controller = await pumpDeviceKeyboard(tester, [deviceKey]);
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();

    controller.keymap = Keymap(
      name: 'empty',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [const KeyBinding(action: KeyboardAction.noop())],
        ]),
      ],
    );
    await tester.pump();
    expect(fakeOutput.heldKeys, [PhysicalKeyboardKey.keyA]);

    await gesture.up();
    await tester.pump();

    expect(fakeOutput.heldKeys, isEmpty);
  });

  group('hold-tap', () {
    const binding = KeyBinding(
      action: KeyboardAction.holdTap(
        tap: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
        hold: KeyboardAction.mouseButton(MouseButton.left),
      ),
      label: 'LT',
    );

    testWidgets('an early lift sends a short tap', (tester) async {
      await pumpDeviceKeyboard(tester, [binding]);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('LT')),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(fakeOutput.heldKeys, isEmpty);

      await gesture.up();
      await tester.pump();

      expect(fakeOutput.heldKeys, [PhysicalKeyboardKey.keyA]);
      await tester.pump(const Duration(milliseconds: 10));
      expect(fakeOutput.heldKeys, isEmpty);
    });

    testWidgets('a hold presses the hold action until lift', (tester) async {
      await pumpDeviceKeyboard(tester, [binding]);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('LT')),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(fakeOutput.heldMouseButtons, [MouseButton.left]);
      expect(fakeOutput.heldKeys, isEmpty);

      await gesture.up();
      await tester.pump();

      expect(fakeOutput.heldMouseButtons, isEmpty);
    });
  });

  testWidgets('a semantics tap sends a short device tap', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDeviceKeyboard(tester, [deviceKey]);

    tester.semantics.tap(find.semantics.byLabel('A'));
    await tester.pump();

    expect(fakeOutput.heldKeys, [PhysicalKeyboardKey.keyA]);
    await tester.pump(const Duration(milliseconds: 10));
    expect(fakeOutput.heldKeys, isEmpty);
    handle.dispose();
  });

  testWidgets('a semantics tap reaches both outputs', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = await pumpDeviceKeyboard(tester, const [
      KeyBinding(
        action: KeyboardAction.enter(),
        label: '↵',
        semanticLabel: 'Enter',
      ),
    ], output: KeyboardOutput.both);
    final events = <LayeredKeyboardEventType>[];
    controller.addKeyEventListener((event) => events.add(event.type));

    tester.semantics.tap(find.semantics.byLabel('Enter'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(fakeOutput.keyEvents, hasLength(2));
    expect(events, [
      LayeredKeyboardEventType.keyDown,
      LayeredKeyboardEventType.keyTap,
      LayeredKeyboardEventType.keyUp,
    ]);
    handle.dispose();
  });

  testWidgets('both output types a tap and drives the device press', (
    tester,
  ) async {
    final controller = await pumpDeviceKeyboard(tester, const [
      KeyBinding(action: KeyboardAction.enter(), label: '↵'),
    ], output: KeyboardOutput.both);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);

    await tester.tap(find.text('↵'));
    await tester.pump();

    expect(
      events.map((event) => event.type),
      contains(LayeredKeyboardEventType.keyTap),
    );
    expect(fakeOutput.keyEvents, hasLength(2));
    expect(fakeOutput.heldKeys, isEmpty);
  });

  testWidgets('both output shouldRepeat text but not the device', (
    tester,
  ) async {
    final controller = await pumpDeviceKeyboard(tester, const [
      KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
    ], output: KeyboardOutput.both);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);

    final gesture = await tester.startGesture(tester.getCenter(find.text('←')));
    await tester.pump(const Duration(milliseconds: 700));

    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyRepeat),
      isNotEmpty,
    );
    expect(fakeOutput.heldKeys, [PhysicalKeyboardKey.arrowLeft]);

    await gesture.up();
    await tester.pump();
  });

  testWidgets('caps lock shown state follows the host LEDs', (tester) async {
    final controller = await pumpDeviceKeyboard(tester, [deviceKey]);
    expect(controller.isCapsLockShown, isFalse);

    fakeOutput.setTargetLeds(const KeyboardLeds(isCapsLock: true));
    await tester.pump();

    expect(controller.isCapsLockShown, isTrue);
    expect(controller.isCapsLocked, isFalse);
  });

  testWidgets('the app lifecycle releases held device input', (tester) async {
    await pumpDeviceKeyboard(tester, [deviceKey]);
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();
    expect(fakeOutput.heldKeys, isNotEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(fakeOutput.heldKeys, isEmpty);

    await gesture.up();
    await tester.pump();
  });

  group('with a host layout', () {
    testWidgets('a character key types on the lift', (tester) async {
      await pumpDeviceKeyboard(tester, const [
        KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      ], targetLayout: TargetKeyboardLayout.us);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(
        fakeOutput.keyEvents,
        isEmpty,
        reason: 'a character has nothing to hold',
      );

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        [
          for (final event in fakeOutput.keyEvents)
            '${event.isPressed ? "down" : "up"} '
                '${(event.key.usbHidUsage & 0xFFFF).toRadixString(16)}',
        ],
        ['down 4', 'up 4'],
      );
      expect(fakeOutput.heldKeys, isEmpty);
    });

    testWidgets('a character key keeps its long-press alternates', (
      tester,
    ) async {
      final feedback = RecordingFeedback();
      await pumpDeviceKeyboard(
        tester,
        const [
          KeyBinding(
            action: KeyboardAction.character('e'),
            label: 'e',
            alternates: [
              KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
            ],
          ),
        ],
        feedback: feedback,
        targetLayout: TargetKeyboardLayout.us,
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e')),
      );
      await tester.pump(const Duration(milliseconds: 700));

      expect(feedback.types, contains(KeyboardFeedbackType.longPress));
      expect(find.byType(AlternatePopup), findsOneWidget);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a semantics tap types the character once', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpDeviceKeyboard(tester, const [
        KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      ], targetLayout: TargetKeyboardLayout.us);

      tester.semantics.tap(find.semantics.byLabel('a'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(fakeOutput.keyEvents, hasLength(2));
      handle.dispose();
    });

    testWidgets('both output types the character once', (tester) async {
      final controller = await pumpDeviceKeyboard(
        tester,
        const [KeyBinding(action: KeyboardAction.character('a'), label: 'a')],
        output: KeyboardOutput.both,
        targetLayout: TargetKeyboardLayout.us,
      );
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(fakeOutput.keyEvents, hasLength(2));
      expect(find.text('é'), findsNothing);
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        hasLength(1),
      );
    });
  });
}
