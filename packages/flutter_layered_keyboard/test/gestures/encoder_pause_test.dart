// ignore_for_file: experimental_member_use

// A paused app presses no key, also not the one under a resting finger.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Output extends DeviceOutput {
  final List<PhysicalKeyboardKey> held = [];

  @override
  void pressKey(PhysicalKeyboardKey key) => held.add(key);

  @override
  void releaseKey(PhysicalKeyboardKey key) => held.remove(key);

  @override
  void releaseAll() => held.clear();
}

void main() {
  testWidgets('no key goes down after the app was paused', (tester) async {
    final output = _Output();
    final controller = LayeredKeyboardController(
      keymap: const Keymap(
        name: 'test',
        layouts: [
          KeyboardLayout('l', RowNode([LayoutChild.flex(SensorSlot('s'), 1)])),
        ],
        sensors: {'s': RotaryEncoderSensor(pressKeyId: 'press')},
        layers: [
          KeyboardLayer(
            name: 'base',
            layoutId: 'l',
            bindings: {
              'press': KeyBinding(
                action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyM),
                label: 'M',
              ),
            },
            sensorBindings: {},
          ),
        ],
      ),
      deviceOutput: output,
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
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('sensor:s'))),
    );
    await tester.pump(const Duration(milliseconds: 100));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 1));
    expect(output.held, isEmpty, reason: 'the app is not in the foreground');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await finger.up();
    await tester.pumpAndSettle();
  });
}
