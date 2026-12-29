// ignore_for_file: experimental_member_use

// A stick, a trigger and the other controls let go when the finger that steers
// them lifts, also while another finger still touches them.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Output extends DeviceOutput {
  Offset leftStick = Offset.zero;
  double leftTrigger = 0;
  double mouseTravel = 0;
  final List<PhysicalKeyboardKey> held = [];

  @override
  int get mouseButtonCount => 3;

  @override
  void moveMouse(double dx, double dy) => mouseTravel += dx.abs();

  @override
  void pressKey(PhysicalKeyboardKey key) => held.add(key);

  @override
  void releaseKey(PhysicalKeyboardKey key) => held.remove(key);

  @override
  bool get hasGamepad => true;

  @override
  void setLeftStick(double x, double y) => leftStick = Offset(x, y);

  @override
  void setLeftTrigger(double value) => leftTrigger = value;
}

Future<(_Output, Rect)> _pump(
  WidgetTester tester,
  KeyboardSensor sensor,
  SensorBinding binding,
) async {
  final output = _Output();
  final controller = LayeredKeyboardController(
    keymap: Keymap(
      name: 'test',
      layouts: const [
        KeyboardLayout('l', RowNode([LayoutChild.flex(SensorSlot('s'), 1)])),
      ],
      sensors: {'s': sensor},
      layers: [
        KeyboardLayer(
          name: 'base',
          layoutId: 'l',
          bindings: const {},
          sensorBindings: {'s': binding},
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
  return (output, tester.getRect(find.byKey(const ValueKey('sensor:s'))));
}

void main() {
  testWidgets('a joystick lets go when its finger lifts', (tester) async {
    final (output, rect) = await _pump(
      tester,
      const JoystickSensor(),
      const MotionBinding.leftStick(),
    );
    final radius = rect.shortestSide / 2;
    final steering = await tester.startGesture(rect.center, pointer: 1);
    await steering.moveBy(Offset(radius * 0.8, 0));
    await tester.pump();
    expect(output.leftStick.dx, closeTo(0.8, 1e-9));

    // A second finger rests on the middle, where a stick that is handed over to
    // it stands at zero too: letting go and handing over both pass.
    final resting = await tester.startGesture(rect.center, pointer: 2);
    await steering.up();
    await tester.pump();
    expect(output.leftStick, Offset.zero);

    await resting.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a trigger lets go when its finger lifts', (tester) async {
    final (output, rect) = await _pump(
      tester,
      const TriggerSensor(),
      const MotionBinding.leftTrigger(),
    );
    final pulling = await tester.startGesture(
      rect.topCenter + Offset(0, rect.height * 0.2),
      pointer: 1,
    );
    await tester.pump();
    expect(output.leftTrigger, closeTo(0.8, 1e-9));

    final resting = await tester.startGesture(
      rect.bottomCenter - const Offset(0, 0.5),
      pointer: 2,
    );
    await pulling.up();
    await tester.pump();
    expect(output.leftTrigger, lessThan(0.05));

    await resting.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a D-pad lets go when its finger lifts', (tester) async {
    final (output, rect) = await _pump(
      tester,
      const DPadSensor(),
      const DirectionBinding(
        up: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyW),
        right: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyD),
      ),
    );
    final radius = rect.shortestSide / 2;
    final steering = await tester.startGesture(
      rect.center + Offset(radius * 0.8, 0),
      pointer: 1,
    );
    await tester.pump();
    expect(output.held, [PhysicalKeyboardKey.keyD]);

    final resting = await tester.startGesture(rect.center, pointer: 2);
    await steering.up();
    await tester.pump();
    expect(output.held, isEmpty);

    await resting.up();
    await tester.pumpAndSettle();
    expect(output.held, isEmpty);
  });

  testWidgets('a pointing stick stops when its finger lifts', (tester) async {
    final (output, rect) = await _pump(
      tester,
      const PointingStickSensor(),
      const MotionBinding.mouse(),
    );
    final steering = await tester.startGesture(rect.center, pointer: 1);
    await steering.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(output.mouseTravel, greaterThan(0));

    final resting = await tester.startGesture(rect.center, pointer: 2);
    await steering.up();
    await tester.pump();
    output.mouseTravel = 0;
    await tester.pump(const Duration(milliseconds: 100));
    expect(output.mouseTravel, 0);

    await resting.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the next finger that lands steers, a resting one never does', (
    tester,
  ) async {
    final (output, rect) = await _pump(
      tester,
      const JoystickSensor(),
      const MotionBinding.leftStick(),
    );
    final radius = rect.shortestSide / 2;
    final first = await tester.startGesture(rect.center, pointer: 1);
    final palm = await tester.startGesture(
      rect.center + Offset(0, radius * 0.9),
      pointer: 2,
    );
    await first.up();
    await palm.moveBy(const Offset(4, 0));
    await tester.pump();
    expect(output.leftStick, Offset.zero);

    final next = await tester.startGesture(
      rect.center - Offset(radius * 0.5, 0),
      pointer: 3,
    );
    await tester.pump();
    expect(output.leftStick.dx, closeTo(-0.5, 1e-9));
    await next.up();
    await tester.pump();
    expect(output.leftStick, Offset.zero);
    await palm.up();
    await tester.pumpAndSettle();
  });
}
