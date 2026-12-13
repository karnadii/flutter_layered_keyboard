import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../devices/fake_device_output.dart';
import 'input_harness.dart';

void main() {
  late FakeDeviceOutput fakeOutput;
  late LayeredKeyboardController controller;

  setUp(() {
    fakeOutput = FakeDeviceOutput(hostLayout: HostKeyboardLayout.us);
    controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
      deviceOutput: fakeOutput,
    );
  });

  tearDown(() {
    controller.dispose();
    fakeOutput.dispose();
  });

  Future<TextEditingController> pumpInput(
    WidgetTester tester, {
    required KeyboardOutput output,
  }) async {
    controller.output = output;
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            LayeredKeyboardInput(controller: controller, child: child!),
        home: Scaffold(body: TextField(controller: text)),
      ),
    );
    await focusField(tester);
    return text;
  }

  List<String> keyEdges() => [
    for (final event in fakeOutput.keyEvents)
      '${event.isPressed ? "down" : "up"} '
          '${(event.key.usbHidUsage & 0xFFFF).toRadixString(16)}',
  ];

  testWidgets('device output types on the host and leaves the field alone', (
    tester,
  ) async {
    final text = await pumpInput(
      tester,
      output: KeyboardOutput.emulatedDevices,
    );

    await press(tester, charKey('q'));
    await tester.pump(const Duration(milliseconds: 10));

    expect(text.text, isEmpty);
    expect(keyEdges(), ['down 14', 'up 14']);
  });

  testWidgets('both output types in the field and on the host', (tester) async {
    final text = await pumpInput(tester, output: KeyboardOutput.both);

    await press(tester, charKey('q'));
    await tester.pump(const Duration(milliseconds: 10));

    expect(text.text, 'q');
    expect(keyEdges(), ['down 14', 'up 14']);
  });

  testWidgets('the shift key types a capital in both outputs', (tester) async {
    final text = await pumpInput(tester, output: KeyboardOutput.both);

    await press(tester, actionKey<ShiftAction>());
    await press(tester, charKey('q'));
    await tester.pump(const Duration(milliseconds: 10));

    expect(text.text, 'Q');
    // The Shift key also presses and releases the host's own Shift, as it
    // holds it while the finger is down.
    expect(keyEdges(), [
      'down e1',
      'up e1',
      'down e1',
      'down 14',
      'up 14',
      'up e1',
    ]);
  });
}
