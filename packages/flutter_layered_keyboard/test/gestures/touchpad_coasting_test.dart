// ignore_for_file: experimental_member_use

// Coasting starts at the speed of the fingers when they lift.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Output extends DeviceOutput {
  final List<double> scrolls = [];

  @override
  int get mouseButtonCount => 3;

  @override
  void scrollMouse({double vertical = 0, double horizontal = 0}) =>
      scrolls.add(vertical);
}

Future<_Output> _pump(WidgetTester tester) async {
  final output = _Output();
  final controller = LayeredKeyboardController(
    keymap: const Keymap(
      name: 'test',
      layouts: [
        KeyboardLayout('l', RowNode([LayoutChild.flex(SensorSlot('pad'), 1)])),
      ],
      sensors: {
        'pad': TouchpadSensor(
          scrolling: TouchpadScrolling(enableCoasting: true),
        ),
      },
      layers: [
        KeyboardLayer(
          name: 'base',
          layoutId: 'l',
          bindings: {},
          sensorBindings: {'pad': TouchpadBinding()},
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
  return output;
}

/// Two fingers that move up together by 8 pixels every 16 ms (500 px/s), as a
/// touch screen reports them: both fingers in one frame, with one time stamp.
/// Returns the time of the last move and where the fingers are.
Future<(Duration, List<Offset>)> _scroll(WidgetTester tester) async {
  final centre = tester.getCenter(find.byKey(const ValueKey('sensor:pad')));
  final at = [centre + const Offset(-20, 0), centre + const Offset(20, 0)];
  for (var i = 0; i < 2; i++) {
    await tester.sendEventToBinding(
      PointerDownEvent(
        pointer: i + 1,
        position: at[i],
        viewId: tester.view.viewId,
      ),
    );
  }
  var time = Duration.zero;
  for (var frame = 0; frame < 10; frame++) {
    time += const Duration(milliseconds: 16);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 0; i < 2; i++) {
      at[i] += const Offset(0, -8);
      await tester.sendEventToBinding(
        PointerMoveEvent(
          pointer: i + 1,
          position: at[i],
          delta: const Offset(0, -8),
          timeStamp: time,
          viewId: tester.view.viewId,
        ),
      );
    }
  }
  return (time, at);
}

Future<void> _lift(WidgetTester tester, List<Offset> at, Duration time) async {
  for (var i = 0; i < 2; i++) {
    await tester.sendEventToBinding(
      PointerUpEvent(
        pointer: i + 1,
        position: at[i],
        timeStamp: time,
        viewId: tester.view.viewId,
      ),
    );
  }
}

void main() {
  testWidgets('fingers that rest before they lift do not fling', (
    tester,
  ) async {
    final output = await _pump(tester);
    final (time, at) = await _scroll(tester);
    // A whole second without a move, then the lift.
    await tester.pump(const Duration(seconds: 1));
    output.scrolls.clear();
    await _lift(tester, at, time + const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final scrolled = output.scrolls.length;
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    await tester.pump(const Duration(seconds: 1));
    expect(scrolled, 0, reason: 'the fingers stood still for a second');
  });

  testWidgets('the coast starts at the speed of the fingers', (tester) async {
    final output = await _pump(tester);
    final (time, at) = await _scroll(tester);
    output.scrolls.clear();
    await _lift(tester, at, time);
    await tester.pump(const Duration(milliseconds: 16));
    final first = output.scrolls.isEmpty ? 0.0 : output.scrolls.first;
    await tester.pump(const Duration(seconds: 1));
    // 500 px/s for 16 ms is 8 px, at 12 px a detent.
    expect(first, closeTo(8 / 12, 0.05));
  });
}
