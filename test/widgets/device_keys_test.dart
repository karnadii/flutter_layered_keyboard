import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

void main() {
  late FakeEmulationScheduler scheduler;
  late EmulatedDevices devices;

  setUp(() {
    scheduler = FakeEmulationScheduler();
    devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(buttons: 5),
      gamepad: const EmulatedGamepadConfig(),
      touchpad: const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
      clock: scheduler,
      scheduler: scheduler,
    );
  });

  tearDown(() => devices.dispose());

  Future<LayeredKeyboardController> pumpDeviceKeyboard(
    WidgetTester tester,
    List<KeyBinding> keys, {
    KeyboardOutput? output,
    KeyboardFeedback feedback = KeyboardFeedback.none,
    Widget? modifierBar,
    HostKeyboardLayout? hostLayout,
  }) async {
    if (hostLayout != null) {
      devices.dispose();
      devices = EmulatedDevices(
        keyboard: EmulatedKeyboardConfig(hostLayout: hostLayout),
        mouse: const EmulatedMouseConfig(buttons: 5),
        gamepad: const EmulatedGamepadConfig(),
        touchpad: const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
        clock: scheduler,
        scheduler: scheduler,
      );
    }
    final controller = LayeredKeyboardController(
      keymap: KeyboardKeymap(
        name: 'test',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer.rows('default', [keys]),
        },
      ),
      devices: devices,
      output: output,
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        feedback: feedback,
        modifierBar: modifierBar,
      ),
    );
    return controller;
  }

  const deviceKey = KeyBinding(
    action: KeyboardAction.key(PhysicalKeyboardKey.keyA),
    label: 'A',
  );

  testWidgets('presses on pointer down and releases on pointer up', (
    tester,
  ) async {
    await pumpDeviceKeyboard(tester, [deviceKey]);

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);

    await gesture.up();
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, isEmpty);
  });

  testWidgets('a moved finger keeps the device key held', (tester) async {
    await pumpDeviceKeyboard(tester, [deviceKey]);

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();
    await gesture.moveBy(const Offset(200, 200));
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);

    await gesture.up();
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, isEmpty);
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

    controller.keymap = KeyboardKeymap(
      name: 'other',
      defaultLayerName: 'default',
      layers: {
        'default': KeyboardLayer.rows('default', [
          [const KeyBinding(action: KeyboardAction.enter(), label: '↵')],
        ]),
      },
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, isEmpty);
  });

  testWidgets('a removed key still releases on lift', (tester) async {
    final controller = await pumpDeviceKeyboard(tester, [deviceKey]);
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();

    controller.keymap = KeyboardKeymap(
      name: 'empty',
      defaultLayerName: 'default',
      layers: {
        'default': KeyboardLayer.rows('default', [
          [const KeyBinding(action: KeyboardAction.noop())],
        ]),
      },
    );
    await tester.pump();
    expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);

    await gesture.up();
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, isEmpty);
  });

  group('hold-tap', () {
    const binding = KeyBinding(
      action: KeyboardAction.holdTap(
        tap: KeyboardAction.key(PhysicalKeyboardKey.keyA),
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
      expect(devices.keyboard.state.value.heldKeys, isEmpty);

      await gesture.up();
      await tester.pump();

      expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });

    testWidgets('a hold presses the hold action until lift', (tester) async {
      await pumpDeviceKeyboard(tester, [binding]);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('LT')),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(devices.mouse!.state.value.buttons, [MouseButton.left]);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);

      await gesture.up();
      await tester.pump();

      expect(devices.mouse!.state.value.buttons, isEmpty);
    });
  });

  testWidgets('a semantics tap sends a short device tap', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDeviceKeyboard(tester, [deviceKey]);

    tester.semantics.tap(find.semantics.byLabel('A'));
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);
    scheduler.advance(const Duration(milliseconds: 10));
    expect(devices.keyboard.state.value.heldKeys, isEmpty);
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
    final deviceEvents = <EmulatedDeviceEvent>[];
    devices.addEventListener(deviceEvents.add);
    final events = <LayeredKeyboardEventType>[];
    controller.addKeyEventListener((event) => events.add(event.type));

    tester.semantics.tap(find.semantics.byLabel('Enter'));
    await tester.pump();
    scheduler.advance(const Duration(milliseconds: 10));

    expect(deviceEvents.whereType<EmulatedKeyEvent>(), hasLength(2));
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
    final deviceEvents = <EmulatedDeviceEvent>[];
    devices.addEventListener(deviceEvents.add);

    await tester.tap(find.text('↵'));
    await tester.pump();

    expect(
      events.map((event) => event.type),
      contains(LayeredKeyboardEventType.keyTap),
    );
    expect(deviceEvents.whereType<EmulatedKeyEvent>(), hasLength(2));
    expect(devices.keyboard.state.value.heldKeys, isEmpty);
  });

  testWidgets('both output repeats text but not the device', (tester) async {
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
    expect(devices.keyboard.state.value.heldKeys, [
      PhysicalKeyboardKey.arrowLeft,
    ]);

    await gesture.up();
    await tester.pump();
  });

  testWidgets('the Caps Lock indicator follows the host LEDs', (tester) async {
    final controller = await pumpDeviceKeyboard(tester, [
      deviceKey,
    ], modifierBar: const ModifierIndicatorBar());
    expect(controller.isCapsLockShown, isFalse);

    devices.keyboard.setHostLeds(const KeyboardLeds(isCapsLock: true));
    await tester.pump();

    expect(controller.isCapsLockShown, isTrue);
    expect(controller.isCapsLocked, isFalse);
    expect(find.text('CAPS'), findsOneWidget);
  });

  testWidgets('the app lifecycle releases held device input', (tester) async {
    await pumpDeviceKeyboard(tester, [deviceKey]);
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump();
    expect(devices.keyboard.state.value.heldKeys, isNotEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(devices.keyboard.state.value.heldKeys, isEmpty);

    await gesture.up();
    await tester.pump();
  });

  group('with a host layout', () {
    testWidgets('a character key types on the lift', (tester) async {
      await pumpDeviceKeyboard(tester, const [
        KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      ], hostLayout: HostKeyboardLayout.us);
      final deviceEvents = <EmulatedDeviceEvent>[];
      devices.addEventListener(deviceEvents.add);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(
        deviceEvents.whereType<EmulatedKeyEvent>(),
        isEmpty,
        reason: 'a character has nothing to hold',
      );

      await gesture.up();
      await tester.pump();
      scheduler.advance(const Duration(milliseconds: 10));

      expect(
        [
          for (final event in deviceEvents.whereType<EmulatedKeyEvent>())
            '${event.isPressed ? "down" : "up"} '
                '${(event.key.usbHidUsage & 0xFFFF).toRadixString(16)}',
        ],
        ['down 4', 'up 4'],
      );
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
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
        hostLayout: HostKeyboardLayout.us,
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
      ], hostLayout: HostKeyboardLayout.us);
      final deviceEvents = <EmulatedDeviceEvent>[];
      devices.addEventListener(deviceEvents.add);

      tester.semantics.tap(find.semantics.byLabel('a'));
      await tester.pump();
      scheduler.advance(const Duration(milliseconds: 10));

      expect(deviceEvents.whereType<EmulatedKeyEvent>(), hasLength(2));
      handle.dispose();
    });

    testWidgets('both output types the character once', (tester) async {
      final controller = await pumpDeviceKeyboard(
        tester,
        const [KeyBinding(action: KeyboardAction.character('a'), label: 'a')],
        output: KeyboardOutput.both,
        hostLayout: HostKeyboardLayout.us,
      );
      final deviceEvents = <EmulatedDeviceEvent>[];
      devices.addEventListener(deviceEvents.add);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await gesture.up();
      await tester.pump();
      scheduler.advance(const Duration(milliseconds: 10));

      expect(deviceEvents.whereType<EmulatedKeyEvent>(), hasLength(2));
      expect(find.text('é'), findsNothing);
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        hasLength(1),
      );
    });
  });
}
