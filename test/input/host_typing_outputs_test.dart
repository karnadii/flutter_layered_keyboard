import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

/// A US host that turns key edges back into the text they type.
class _Host {
  final _held = <PhysicalKeyboardKey>{};
  bool _isCapsLocked = false;

  /// The letters and symbols typed so far, with other keys by name.
  String text = '';

  void handle(EmulatedDeviceEvent event) {
    if (event is! EmulatedKeyEvent) return;
    if (!event.isPressed) {
      _held.remove(event.key);
      return;
    }
    _held.add(event.key);
    if (event.key == PhysicalKeyboardKey.shiftLeft) return;
    if (event.key == PhysicalKeyboardKey.capsLock) {
      _isCapsLocked = !_isCapsLocked;
      return;
    }
    text += _characterOf(event.key);
  }

  String _characterOf(PhysicalKeyboardKey key) {
    final isShifted = _held.contains(PhysicalKeyboardKey.shiftLeft);
    for (var code = 0x20; code < 0x7F; code++) {
      final character = String.fromCharCode(code);
      if (HostKeyboardLayout.us.strokeFor(character) !=
          HostKeyStroke(key, isShifted: isShifted)) {
        continue;
      }
      if (!_isCapsLocked) return character;
      final upper = character.toUpperCase();
      return character == upper ? character.toLowerCase() : upper;
    }
    return '<${key.usbHidUsage.toRadixString(16)}>';
  }
}

void main() {
  late FakeEmulationScheduler scheduler;
  late EmulatedDevices devices;
  late _Host host;
  late DateTime now;

  setUp(() {
    now = DateTime(2026);
    scheduler = FakeEmulationScheduler();
    host = _Host();
    devices = EmulatedDevices(
      keyboard: const EmulatedKeyboardConfig(hostLayout: HostKeyboardLayout.us),
      clock: scheduler,
      scheduler: scheduler,
    )..addEventListener(host.handle);
  });

  tearDown(() => devices.dispose());

  Future<(LayeredKeyboardController, TextEditingController)> pumpKeyboard(
    WidgetTester tester,
    KeyboardOutput output, {
    KeyboardKeymap? keymap,
  }) async {
    final controller = LayeredKeyboardController(
      keymap: keymap ?? UsEnKeymap.defaultKeymap,
      devices: devices,
      output: output,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => LayeredKeyboardInput(
          controller: controller,
          resolveKeymap: (_) => controller.keymap,
          child: child!,
        ),
        home: Scaffold(body: TextField(controller: text)),
      ),
    );
    await focusField(tester);
    return (controller, text);
  }

  Future<void> wait(WidgetTester tester, [int milliseconds = 50]) async {
    final duration = Duration(milliseconds: milliseconds);
    now = now.add(duration);
    scheduler.advance(duration);
    await tester.pump(duration);
  }

  Future<void> type(WidgetTester tester, List<Finder> keys) async {
    for (final key in keys) {
      await press(tester, key);
      await wait(tester);
    }
  }

  Finder shift() => actionKey<ShiftAction>();

  KeyboardKeymap keymapOf(
    List<KeyBinding> base, {
    List<KeyBinding> other = const [KeyBinding(action: KeyboardAction.noop())],
  }) => KeyboardKeymap(
    name: 'test',
    defaultLayerName: 'base',
    layers: {
      'base': KeyboardLayer.rows('base', [base]),
      'other': KeyboardLayer.rows('other', [other]),
    },
  );

  /// Expects [expected] wherever [output] types.
  void expectTyped(
    KeyboardOutput output,
    TextEditingController text,
    String expected,
  ) {
    final typesInField = output != KeyboardOutput.emulatedDevices;
    final typesOnHost = output != KeyboardOutput.textInput;
    expect(text.text, typesInField ? expected : '', reason: 'in the field');
    expect(host.text, typesOnHost ? expected : '', reason: 'on the host');
  }

  for (final output in KeyboardOutput.values) {
    group('${output.name} output', () {
      testWidgets('types only where the output says', (tester) async {
        final (_, text) = await pumpKeyboard(tester, output);

        await type(tester, [charKey('q'), charKey('w')]);

        expectTyped(output, text, 'qw');
      });

      testWidgets('a Shift tap makes the next letter a capital', (
        tester,
      ) async {
        final (controller, text) = await pumpKeyboard(tester, output);

        await type(tester, [shift(), charKey('q'), charKey('w')]);

        expectTyped(output, text, 'Qw');
        expect(controller.isShifted, isFalse);
      });

      testWidgets('a second Shift lift undoes a latched Shift', (tester) async {
        final (controller, text) = await pumpKeyboard(tester, output);

        await type(tester, [shift()]);
        await wait(tester, 1000);
        await type(tester, [shift(), charKey('q')]);

        expectTyped(output, text, 'q');
        expect(controller.isShifted, isFalse);
      });

      testWidgets('a hold-tap letter types and takes the Shift', (
        tester,
      ) async {
        final (_, text) = await pumpKeyboard(
          tester,
          output,
          keymap: keymapOf(const [
            KeyBinding(
              action: KeyboardAction.holdTap(
                tap: KeyboardAction.character('a'),
                hold: KeyboardAction.layerMomentary('other'),
              ),
            ),
            KeyBinding(action: KeyboardAction.shift()),
          ]),
        );
        final holdTap = actionKey<HoldTapAction>();

        await type(tester, [holdTap, shift(), holdTap, holdTap]);

        expectTyped(output, text, 'aAa');
      });

      testWidgets('a macro types what it says, also with Shift', (
        tester,
      ) async {
        final (controller, text) = await pumpKeyboard(
          tester,
          output,
          keymap: keymapOf(const [
            KeyBinding(action: KeyboardAction.macro('Hi!')),
            KeyBinding(action: KeyboardAction.shift()),
          ]),
        );

        await type(tester, [shift(), actionKey<MacroAction>()]);

        expectTyped(output, text, 'Hi!');
        expect(controller.isShifted, isFalse);
      });

      testWidgets('a macro sequence plays once', (tester) async {
        final (_, text) = await pumpKeyboard(
          tester,
          output,
          keymap: keymapOf(const [
            KeyBinding(
              action: KeyboardAction.macroSequence([
                KeyboardAction.character('a'),
                KeyboardAction.macro('bc'),
              ]),
            ),
          ]),
        );

        await type(tester, [actionKey<MacroSequenceAction>()]);

        expectTyped(output, text, 'abc');
      });

      testWidgets('a one-shot layer ends after a key that is no text', (
        tester,
      ) async {
        final (controller, _) = await pumpKeyboard(
          tester,
          output,
          keymap: keymapOf(
            const [KeyBinding(action: KeyboardAction.layerSticky('other'))],
            other: const [KeyBinding(action: KeyboardAction.tab())],
          ),
        );

        await type(tester, [actionKey<LayerStickyAction>()]);
        expect(controller.currentLayerName, 'other');
        await type(tester, [actionKey<TabAction>()]);

        expect(controller.currentLayerName, 'base');
      });

      testWidgets('a one-shot layer ends after a device key', (tester) async {
        final (controller, _) = await pumpKeyboard(
          tester,
          output,
          keymap: keymapOf(
            const [KeyBinding(action: KeyboardAction.layerSticky('other'))],
            other: const [
              KeyBinding(action: KeyboardAction.key(PhysicalKeyboardKey.f1)),
            ],
          ),
        );

        await type(tester, [
          actionKey<LayerStickyAction>(),
          actionKey<KeyAction>(),
        ]);

        expect(controller.currentLayerName, 'base');
      });

      testWidgets('a space returns to the default layer', (tester) async {
        final (controller, _) = await pumpKeyboard(
          tester,
          output,
          keymap: keymapOf(
            const [KeyBinding(action: KeyboardAction.layerTo('other'))],
            other: const [KeyBinding(action: KeyboardAction.space())],
          ),
        );
        controller.returnToDefaultLayerOnSpace = true;

        await type(tester, [
          actionKey<LayerToAction>(),
          actionKey<SpaceAction>(),
        ]);

        expect(controller.currentLayerName, 'base');
      });
    });
  }

  group('a held Shift in device output', () {
    const output = KeyboardOutput.emulatedDevices;

    testWidgets('capitalizes while it is down and does not latch', (
      tester,
    ) async {
      final (controller, _) = await pumpKeyboard(tester, output);

      final hold = await tester.startGesture(
        tester.getCenter(shift()),
        pointer: 9,
      );
      await wait(tester);
      await type(tester, [charKey('q'), charKey('w')]);
      await hold.up();
      await wait(tester);
      await type(tester, [charKey('e')]);

      expect(host.text, 'QWe');
      expect(controller.isShifted, isFalse);
    });

    testWidgets('still applies to a letter that lifts after it', (
      tester,
    ) async {
      final (controller, _) = await pumpKeyboard(tester, output);

      final hold = await tester.startGesture(
        tester.getCenter(shift()),
        pointer: 8,
      );
      await wait(tester);
      final letter = await tester.startGesture(
        tester.getCenter(charKey('q')),
        pointer: 9,
      );
      await wait(tester);
      await hold.up();
      await wait(tester);
      await letter.up();
      await wait(tester);

      expect(host.text, 'Q');
      expect(controller.isShifted, isFalse);
    });

    testWidgets('does not latch after a long hold or a cancel', (tester) async {
      final (controller, _) = await pumpKeyboard(tester, output);

      final hold = await tester.startGesture(tester.getCenter(shift()));
      await wait(tester, 1000);
      await hold.up();
      await wait(tester);
      expect(controller.isShifted, isFalse);

      final cancelled = await tester.startGesture(tester.getCenter(shift()));
      await wait(tester);
      await cancelled.cancel();
      await wait(tester);
      expect(controller.isShifted, isFalse);
    });
  });

  group('Caps Lock from the Shift key in both output', () {
    const output = KeyboardOutput.both;

    testWidgets('a double tap locks the host too, and a tap unlocks it', (
      tester,
    ) async {
      final (_, text) = await pumpKeyboard(tester, output);

      await type(tester, [shift(), shift(), charKey('q'), charKey('w')]);
      expectTyped(output, text, 'QW');

      await type(tester, [shift(), charKey('e')]);
      expectTyped(output, text, 'QWe');
    });

    testWidgets('a long press locks the host too', (tester) async {
      final (_, text) = await pumpKeyboard(tester, output);

      final hold = await tester.startGesture(tester.getCenter(shift()));
      await wait(tester, 700);
      await hold.up();
      await wait(tester);
      await type(tester, [charKey('q'), charKey('w')]);

      expectTyped(output, text, 'QW');
    });

    testWidgets('a host that already has it is left alone', (tester) async {
      final (_, text) = await pumpKeyboard(tester, output);
      devices.keyboard.setHostLeds(const KeyboardLeds(isCapsLock: true));
      host._isCapsLocked = true;

      await type(tester, [shift(), shift(), charKey('q')]);

      expectTyped(output, text, 'Q');
    });
  });

  testWidgets('a wheel step plays a macro sequence once per output', (
    tester,
  ) async {
    final (controller, text) = await pumpKeyboard(tester, KeyboardOutput.both);

    controller.tapKeyForOutput(
      const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.character('a'),
          KeyboardAction.character('b'),
        ]),
      ),
    );
    await wait(tester);

    expectTyped(KeyboardOutput.both, text, 'ab');
  });
}
