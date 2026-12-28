import 'dart:io';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/extensions/log_device.dart';
import 'package:flutter_layered_keyboard_example/gamepad_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A recording sink to wrap, standing in for the emulated devices.
final class _RecordingDevice extends DeviceOutput {
  final List<String> calls = [];

  @override
  bool get hasGamepad => true;

  @override
  void pressGamepadButton(GamepadButton button) =>
      calls.add('pad ${button.name} down');

  @override
  void releaseGamepadButton(GamepadButton button) =>
      calls.add('pad ${button.name} up');

  @override
  void setLeftStick(double x, double y) => calls.add('stick $x, $y');

  @override
  void handleCustomAction(CustomAction action, {required bool isDown}) =>
      calls.add('custom ${action.runtimeType} $isDown');
}

void main() {
  test('the log device file imports only the public libraries', () {
    final source = File('lib/extensions/log_device.dart').readAsStringSync();
    final layeredImports = RegExp(
      r"import\s+'package:flutter_layered_keyboard/([^']+)'",
    ).allMatches(source).map((match) => match.group(1)).toSet();
    expect(layeredImports, {'flutter_layered_keyboard.dart'});
    expect(source, isNot(contains('/src/')));
  });

  test('it logs gamepad input and forwards it', () {
    final inner = _RecordingDevice();
    final heard = <String>[];
    final device = LogDevice(inner, onLog: heard.add);

    device.pressGamepadButton(GamepadButton.south);
    device.releaseGamepadButton(GamepadButton.south);
    device.setLeftStick(0.5, -0.25);

    expect(device.entries, [
      'left stick 0.50, -0.25',
      'gamepad south up',
      'gamepad south down',
    ]);
    expect(heard, device.entries.reversed);
    expect(inner.calls, ['pad south down', 'pad south up', 'stick 0.5, -0.25']);
    expect(device.hasGamepad, isTrue);
  });

  test('it logs a custom device action and forwards it', () {
    final inner = _RecordingDevice();
    final device = LogDevice(inner);

    device.handleCustomAction(const BeaconAction(), isDown: true);
    device.handleCustomAction(const BeaconAction(), isDown: false);

    expect(device.entries, ['beacon up', 'beacon down']);
    expect(inner.calls, [
      'custom BeaconAction true',
      'custom BeaconAction false',
    ]);
  });

  testWidgets('a beacon key reaches the wrapped sink', (tester) async {
    final inner = _RecordingDevice();
    final device = LogDevice(inner);
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'beacon',
        layouts: [
          KeyboardLayout(
            'row',
            ColumnNode([
              LayoutChild.fixed(
                RowNode([LayoutChild.flex(const KeySlot('beacon'), 1)]),
                1,
              ),
            ]),
          ),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'row',
            bindings: const {
              'beacon': KeyBinding(
                action: BeaconAction(),
                label: 'Beacon',
                semanticLabel: 'Beacon',
              ),
            },
          ),
        ],
      ),
      deviceOutput: device,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LayeredKeyboard(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beacon'));
    await tester.pump();
    expect(device.entries, contains('beacon down'));
    await tester.pump(const Duration(milliseconds: 20));
    expect(device.entries, ['beacon up', 'beacon down']);
    expect(inner.calls, [
      'custom BeaconAction true',
      'custom BeaconAction false',
    ]);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the gamepad page logs through the sink', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GamepadExample())),
    );
    await tester.pumpAndSettle();

    final sinkLog = find.byKey(const Key('log-device-log'));
    expect(sinkLog, findsOneWidget);
    expect(
      find.descendant(
        of: sinkLog,
        matching: find.textContaining('No sink entries yet'),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(LayeredKeyboard),
        matching: find.text('A'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: sinkLog,
        matching: find.textContaining('gamepad south down'),
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('log-device-beacon')));
    await tester.tap(find.byKey(const Key('log-device-beacon')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      find.descendant(
        of: sinkLog,
        matching: find.textContaining('beacon down'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sinkLog, matching: find.textContaining('beacon up')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
  });
}
