import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:layerboy/layerboy_layout.dart';

void main() {
  group('layerBoyKeymap', () {
    test('the fn layer binds no sensors, so cartridges fall through', () {
      expect(layerBoyKeymap.layer('fn')!.sensorBindings, isEmpty);
    });

    test('captions name each button per cartridge', () {
      String? captionOf(String layer, String key) => layerBoyKeymap
          .layer(layer)!
          .bindings[key]!
          .legends[KeyLegendPosition.bottomCenter]
          ?.text;

      expect(captionOf('snake', 'a'), 'BOOST');
      expect(captionOf('snake', 'b'), 'PAUSE');
      expect(captionOf('breakout', 'a'), 'LAUNCH');
      expect(captionOf('tetris', 'x'), 'HOLD');
      expect(captionOf('tetris', 'y'), 'DROP');
      expect(captionOf('tetris', 'a'), 'TURN');
      expect(captionOf('menu', 'select'), 'SHELL');
      expect(captionOf('snake', 'select'), 'EJECT');
      expect(captionOf('fn', 'a'), 'SLOW');
    });

    testWidgets('holding FN in Breakout keeps the hat binding', (tester) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      final controller = LayeredKeyboardController(
        keymap: layerBoyKeymap,
        deviceOutput: devices.attach(),
      );
      addTearDown(controller.dispose);
      addTearDown(devices.dispose);

      controller.switchLayer('breakout');
      final breakoutDpad = layerBoyKeymap
          .layer('breakout')!
          .sensorBindings['dpad'];
      expect(controller.sensorBinding('dpad'), same(breakoutDpad));

      // Toggling the fn layer stands in for holding its momentary key,
      // whose press is the keyboard's own now.
      controller.toggleLayer('fn');
      await tester.pump();

      expect(
        controller.sensorBinding('dpad'),
        same(breakoutDpad),
        reason: 'FN held must fall through to the breakout layer',
      );

      controller.toggleLayer('fn');
    });
  });
}
