// ignore_for_file: experimental_member_use

// A stick that stays where it is left doesn't remember travel past its rim.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Output extends DeviceOutput {
  Offset leftStick = Offset.zero;

  @override
  bool get hasGamepad => true;

  @override
  void setLeftStick(double x, double y) => leftStick = Offset(x, y);
}

void main() {
  testWidgets('a throttle comes back at once after a push past the rim', (
    tester,
  ) async {
    final output = _Output();
    final controller = LayeredKeyboardController(
      keymap: const Keymap(
        name: 'test',
        layouts: [
          KeyboardLayout('l', RowNode([LayoutChild.flex(SensorSlot('s'), 1)])),
        ],
        sensors: {
          's': JoystickSensor(
            origin: StickOrigin.floating,
            isSelfCentering: false,
          ),
        },
        layers: [
          KeyboardLayer(
            name: 'base',
            layoutId: 'l',
            bindings: {},
            sensorBindings: {'s': MotionBinding.leftStick()},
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
    final rect = tester.getRect(find.byKey(const ValueKey('sensor:s')));
    final radius = rect.shortestSide / 2;

    // Push to full, two radii past the rim, and let go: it stays at full.
    final push = await tester.startGesture(rect.center, pointer: 1);
    await push.moveBy(Offset(0, -3 * radius));
    await push.up();
    await tester.pump();
    expect(output.leftStick.dy, closeTo(-1, 1e-9));

    // Pull back by half a radius: half throttle.
    final pull = await tester.startGesture(rect.center, pointer: 2);
    await pull.moveBy(Offset(0, 0.5 * radius));
    await tester.pump();
    expect(output.leftStick.dy, closeTo(-0.5, 1e-9));
    await pull.up();
    await tester.pumpAndSettle();
  });
}
