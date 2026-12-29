// ignore_for_file: experimental_member_use

// SensorEngineContext.pressKey releases the key before it, also when the new one
// is bound to nothing.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Holds the key under the finger: `w` on the left half, `gone` on the right.
final class _TwoKeyEngine extends SensorEngine {
  _TwoKeyEngine({required super.context});

  String _keyAt(SensorContact contact) =>
      contact.localPosition.dx < contact.sensorRect.width / 2 ? 'w' : 'gone';

  String? _held;

  void _hold(String id) {
    if (id == _held) return;
    _held = id;
    context.pressKey(id);
  }

  @override
  void onSequenceStart(SensorContact contact) => _hold(_keyAt(contact));

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) =>
      _hold(_keyAt(contact));

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) {
    final held = _held;
    _held = null;
    if (held != null) context.releaseKey(held);
  }
}

final class _Output extends DeviceOutput {
  final List<PhysicalKeyboardKey> held = [];

  @override
  void pressKey(PhysicalKeyboardKey key) => held.add(key);

  @override
  void releaseKey(PhysicalKeyboardKey key) => held.remove(key);
}

void main() {
  testWidgets('sliding onto an unbound key releases the one before it', (
    tester,
  ) async {
    final output = _Output();
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'test',
        layouts: const [
          KeyboardLayout(
            'l',
            RowNode([
              LayoutChild.flex(SensorSlot('pad'), 3),
              LayoutChild.flex(KeySlot('w'), 1),
            ]),
          ),
        ],
        sensors: {
          'pad': CustomSensor(
            createEngine: (context) => _TwoKeyEngine(context: context),
            buildFace: (context, details) => const SizedBox.expand(),
          ),
        },
        layers: const [
          KeyboardLayer(
            name: 'base',
            layoutId: 'l',
            bindings: {
              'w': KeyBinding(
                action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyW),
                label: 'W',
              ),
            },
            sensorBindings: {'pad': CustomSensorBinding(id: 'keys')},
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

    final rect = tester.getRect(find.byKey(const ValueKey('sensor:pad')));
    final finger = await tester.startGesture(
      rect.centerLeft + const Offset(20, 0),
    );
    await tester.pump();
    expect(output.held, [PhysicalKeyboardKey.keyW]);

    await finger.moveTo(rect.centerRight - const Offset(20, 0));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(
      output.held,
      isEmpty,
      reason: 'no finger is down, so W must be up on the other side',
    );
  });
}
