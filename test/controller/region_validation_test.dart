import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot('pad'), 1)]),
);

KeyboardKeymap _keymap(KeyboardRegion region) => KeyboardKeymap(
  name: 'regions',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'regions',
      bindings: const {},
      regions: {'pad': region},
    ),
  },
  layouts: const {'regions': _layout},
);

Matcher _stateError(String message) => throwsA(
  isA<StateError>().having(
    (error) => error.message,
    'message',
    contains(message),
  ),
);

void main() {
  group('region device validation', () {
    test('a stick needs a gamepad', () {
      expect(
        () =>
            LayeredKeyboardController(keymap: _keymap(const JoystickRegion())),
        _stateError('gamepad'),
      );
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(const JoystickRegion()),
          devices: EmulatedDevices(),
        ),
        _stateError('gamepad'),
      );
    });

    test('a hat needs a gamepad', () {
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(const DPadRegion(output: DPadOutput.hat())),
        ),
        _stateError('gamepad'),
      );
    });

    test('a trigger needs a gamepad', () {
      expect(
        () => LayeredKeyboardController(keymap: _keymap(const TriggerRegion())),
        _stateError('gamepad'),
      );
    });

    test('an auxiliary axis must be configured', () {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(
            const JoystickRegion(
              output: StickOutput.axes(x: AuxiliaryAxis.twist),
            ),
          ),
          devices: devices,
        ),
        _stateError('twist'),
      );
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(
            const TriggerRegion(target: TriggerTarget.axis(AuxiliaryAxis.dial)),
          ),
          devices: devices,
        ),
        _stateError('dial'),
      );
    });

    test('a declared auxiliary axis is accepted', () {
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(
          auxiliaryAxes: {
            AuxiliaryAxis.twist: AuxiliaryAxisConfig(isBipolar: true),
            AuxiliaryAxis.dial: AuxiliaryAxisConfig(isBipolar: true),
          },
        ),
      );
      addTearDown(devices.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(
          const JoystickRegion(
            output: StickOutput.axes(x: AuxiliaryAxis.twist),
          ),
        ),
        devices: devices,
      );
      addTearDown(controller.dispose);
      expect(controller.devices, devices);
    });

    test('a scrolling wheel needs a mouse', () {
      expect(
        () => LayeredKeyboardController(keymap: _keymap(const WheelRegion())),
        _stateError('mouse'),
      );
    });

    test('a horizontal scrolling wheel needs a horizontal wheel', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(const WheelRegion(axis: Axis.horizontal)),
          devices: devices,
        ),
        _stateError('horizontal'),
      );
      final withWheel = EmulatedDevices(
        mouse: const EmulatedMouseConfig(hasHorizontalWheel: true),
      );
      addTearDown(withWheel.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(const WheelRegion(axis: Axis.horizontal)),
        devices: withWheel,
      );
      addTearDown(controller.dispose);
    });

    test('an action wheel needs nothing', () {
      final controller = LayeredKeyboardController(
        keymap: _keymap(
          const WheelRegion(
            output: WheelOutput.actions(
              increase: KeyboardAction.arrowUp(),
              decrease: KeyboardAction.arrowDown(),
            ),
          ),
        ),
      );
      addTearDown(controller.dispose);
    });

    test('a mouse pointing stick needs a mouse', () {
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(
            const PointingStickRegion(output: PointingStickOutput.mouse()),
          ),
        ),
        _stateError('mouse'),
      );
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(
          const PointingStickRegion(output: PointingStickOutput.mouse()),
        ),
        devices: devices,
      );
      addTearDown(controller.dispose);
    });

    test('an arrows pointing stick needs nothing', () {
      final controller = LayeredKeyboardController(
        keymap: _keymap(const PointingStickRegion()),
      );
      addTearDown(controller.dispose);
    });

    test('arrows need nothing beyond the keyboard', () {
      final controller = LayeredKeyboardController(
        keymap: _keymap(const JoystickRegion(output: StickOutput.arrows())),
      );
      addTearDown(controller.dispose);
      final pad = LayeredKeyboardController(
        keymap: _keymap(const DPadRegion()),
      );
      addTearDown(pad.dispose);
    });

    test('a new keymap is validated like the first', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(const TouchpadRegion()),
        devices: devices,
      );
      addTearDown(controller.dispose);
      expect(
        () => controller.keymap = _keymap(const JoystickRegion()),
        _stateError('gamepad'),
      );
      expect(
        controller.keymap.defaultLayer.regions['pad'],
        isA<TouchpadRegion>(),
      );
    });

    test('a region checks its own options', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(const TouchpadRegion()),
        devices: devices,
      );
      addTearDown(controller.dispose);
      expect(
        () => controller.keymap = _keymap(
          const JoystickRegion(response: StickResponse(deadZone: 2)),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(const DPadRegion(directions: 6)),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(const WheelRegion(detentPixels: 0)),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const TriggerRegion(digitalThreshold: 2),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const TriggerRegion(digitalButton: GamepadButton.misc1),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const TouchpadRegion(mode: TouchpadMode.mouse(sensitivity: 0)),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const TouchpadRegion(
            mode: TouchpadMode.mouse(clickpadZone: ClickpadZone(width: 2)),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const TouchpadRegion(
            mode: TouchpadMode.mouse(tapTimeout: Duration(milliseconds: -1)),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const PointingStickRegion(
            output: PointingStickOutput.arrows(directions: 6),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const PointingStickRegion(
            output: PointingStickOutput.arrows(fastDistance: 0),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const PointingStickRegion(
            output: PointingStickOutput.mouse(
              curve: PointingStickCurve(deadZone: -1),
            ),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const PointingStickRegion(
            output: PointingStickOutput.mouse(negativeInertia: -1),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => controller.keymap = _keymap(
          const PointingStickRegion(
            output: PointingStickOutput.mouse(scrollPixelsPerDetent: 0),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('a touchpad mouse mode needs a mouse', () {
      expect(
        () =>
            LayeredKeyboardController(keymap: _keymap(const TouchpadRegion())),
        _stateError('mouse'),
      );
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(const TouchpadRegion(mode: TouchpadMode.scroll())),
        ),
        _stateError('mouse'),
      );
    });

    test('a multi-touch touchpad needs a touchpad', () {
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(
            const TouchpadRegion(mode: TouchpadMode.multiTouch()),
          ),
        ),
        _stateError('touchpad'),
      );
      final devices = EmulatedDevices(
        touchpad: const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
      );
      addTearDown(devices.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(const TouchpadRegion(mode: TouchpadMode.multiTouch())),
        devices: devices,
      );
      addTearDown(controller.dispose);
    });

    test('a swipe action is validated like a key action', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      expect(
        () => LayeredKeyboardController(
          keymap: _keymap(
            const TouchpadRegion(
              mode: TouchpadMode.mouse(
                swipes: SwipeShortcuts(
                  threeFingerUp: KeyboardAction.gamepadButton(
                    GamepadButton.south,
                  ),
                ),
              ),
            ),
          ),
          devices: devices,
        ),
        _stateError('gamepad'),
      );
    });
  });
}
