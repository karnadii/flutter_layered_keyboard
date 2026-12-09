import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  RadialMenuItem(action: KeyboardAction.character('a'), label: 'A'),
];

void main() {
  group('KeyboardRegion', () {
    test('a touchpad has a default spoken label', () {
      const region = TouchpadRegion();
      expect(region.defaultSemanticLabel, 'Touchpad');
      expect(region.semanticLabel, isNull);
    });

    test('touchpads compare by value', () {
      expect(const TouchpadRegion(), const TouchpadRegion());
      expect(
        const TouchpadRegion(semanticLabel: 'Touch area'),
        isNot(const TouchpadRegion()),
      );
      expect(
        const TouchpadRegion(semanticLabel: 'Touch area').hashCode,
        const TouchpadRegion(semanticLabel: 'Touch area').hashCode,
      );
      expect(
        const TouchpadRegion(mode: TouchpadMode.scroll()),
        isNot(const TouchpadRegion()),
      );
      expect(
        const TouchpadRegion(mode: TouchpadMode.multiTouch()),
        isNot(const TouchpadRegion()),
      );
    });

    test('touchpad options compare by value', () {
      expect(
        const TouchpadMode.mouse(sensitivity: 2),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.mouse(tapButtons: TouchpadTapButtons.none),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.mouse(acceleration: PointerAcceleration()),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.mouse(scrolling: TouchpadScrolling(detentPixels: 8)),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.mouse(edgeScrolling: EdgeScrolling()),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.mouse(swipes: SwipeShortcuts.macos),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.mouse(clickpadZone: ClickpadZone()),
        isNot(const TouchpadMode.mouse()),
      );
      expect(
        const TouchpadMode.scroll(tapButtons: TouchpadTapButtons.standard),
        isNot(const TouchpadMode.scroll()),
      );
      expect(
        const TouchpadMode.mouse().hashCode,
        const TouchpadMode.mouse().hashCode,
      );
    });

    test('layerChange is part of every region value', () {
      const handOver = RegionLayerChange.handOver;
      expect(
        const TouchpadRegion(layerChange: handOver),
        isNot(const TouchpadRegion()),
      );
      expect(
        const JoystickRegion(layerChange: handOver),
        isNot(const JoystickRegion()),
      );
      expect(
        const PointingStickRegion(layerChange: handOver),
        isNot(const PointingStickRegion()),
      );
      expect(
        const DPadRegion(layerChange: handOver),
        isNot(const DPadRegion()),
      );
      expect(
        const RadialMenuRegion(items: _items, layerChange: handOver),
        isNot(const RadialMenuRegion(items: _items)),
      );
      expect(
        const TouchpadRegion(layerChange: handOver).hashCode,
        const TouchpadRegion(layerChange: handOver).hashCode,
      );
    });

    test('the gamepad and wheel regions compare by value', () {
      expect(const JoystickRegion(), const JoystickRegion());
      expect(
        const JoystickRegion(output: StickOutput.rightStick()),
        isNot(const JoystickRegion()),
      );
      expect(
        const JoystickRegion(response: StickResponse(deadZone: 0.2)),
        isNot(const JoystickRegion()),
      );
      expect(const DPadRegion(directions: 8), isNot(const DPadRegion()));
      expect(
        const DPadRegion(output: DPadOutput.hat()),
        isNot(const DPadRegion()),
      );
      expect(const TriggerRegion(), const TriggerRegion());
      expect(
        const TriggerRegion(axis: Axis.horizontal),
        isNot(const TriggerRegion()),
      );
      expect(const WheelRegion(), const WheelRegion());
      expect(const WheelRegion(isNotched: true), isNot(const WheelRegion()));
      expect(const PointingStickRegion(), const PointingStickRegion());
      expect(
        const PointingStickRegion(output: PointingStickOutput.mouse()),
        isNot(const PointingStickRegion()),
      );
    });

    test('pointing stick outputs compare by value', () {
      expect(
        const PointingStickOutput.mouse(),
        const PointingStickOutput.mouse(),
      );
      expect(
        const PointingStickOutput.mouse(curve: PointingStickCurve.fast),
        isNot(const PointingStickOutput.mouse()),
      );
      expect(
        const PointingStickOutput.mouse(
          middleButton: MiddleButtonScrolling.byHost,
        ),
        isNot(const PointingStickOutput.mouse()),
      );
      expect(
        const PointingStickOutput.arrows(directions: 8),
        isNot(const PointingStickOutput.arrows()),
      );
      expect(
        const PointingStickOutput.arrows(repeat: ArrowRepeat.hold),
        isNot(const PointingStickOutput.arrows()),
      );
      expect(
        const PointingStickOutput.mouse().hashCode,
        const PointingStickOutput.mouse().hashCode,
      );
    });

    test('region outputs compare by value', () {
      expect(const StickOutput.hat(), const StickOutput.hat(directions: 8));
      expect(
        const StickOutput.arrows(repeat: ArrowRepeat.pulsed),
        isNot(const StickOutput.arrows()),
      );
      expect(
        const StickOutput.axes(x: AuxiliaryAxis.twist),
        isNot(const StickOutput.axes(y: AuxiliaryAxis.twist)),
      );
      expect(
        const DPadOutput.arrows(),
        const DPadOutput.arrows(repeat: ArrowRepeat.hold),
      );
      expect(
        const TriggerTarget.axis(AuxiliaryAxis.dial),
        const TriggerTarget.axis(AuxiliaryAxis.dial),
      );
      expect(const TriggerTarget.left(), isNot(const TriggerTarget.right()));
      expect(
        const WheelOutput.actions(
          increase: KeyboardAction.arrowUp(),
          decrease: KeyboardAction.arrowDown(),
        ),
        isNot(const WheelOutput.scroll()),
      );
    });

    test('a transparent region is a region that compares by value', () {
      expect(const KeyboardRegion.transparent(), isA<TransparentRegion>());
      expect(
        const KeyboardRegion.transparent(),
        const KeyboardRegion.transparent(),
      );
      expect(
        const KeyboardRegion.transparent(semanticLabel: 'Keep the pad'),
        isNot(const KeyboardRegion.transparent()),
      );
      expect(
        const KeyboardRegion.transparent(semanticLabel: 'Keep the pad')
            .hashCode,
        const KeyboardRegion.transparent(semanticLabel: 'Keep the pad')
            .hashCode,
      );
    });
  });

  group('region bindings', () {
    const layout = KeyboardLayout(
      'regions',
      RowNode([
        LayoutChild.flex(KeySlot(KeyId('a')), 1),
        LayoutChild.flex(RegionSlot('pad'), 1),
      ]),
    );

    test('a layer binds a region by id and keeps it in copyWith', () {
      const layer = KeyboardLayer(
        name: 'default',
        layoutId: 'regions',
        bindings: {
          KeyId('a'): KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
          ),
        },
        regions: {'pad': TouchpadRegion()},
      );

      expect(layer.regions['pad'], const TouchpadRegion());
      expect(layer.copyWith().regions, layer.regions);
      expect(layer.copyWith(regions: const {}).regions, isEmpty);
      expect(layer, isNot(layer.copyWith(regions: const {})));
    });

    test('a keymap accepts a region binding with a region slot', () {
      const keymap = KeyboardKeymap(
        name: 'regions',
        defaultLayerName: 'default',
        layouts: {'regions': layout},
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'regions',
            bindings: {
              KeyId('a'): KeyBinding(
                action: KeyboardAction.character('a'),
                label: 'a',
              ),
            },
            regions: {'pad': TouchpadRegion()},
          ),
        },
      );

      expect(keymap.validate, returnsNormally);
    });

    test('a keymap rejects a region binding with no region slot', () {
      const keymap = KeyboardKeymap(
        name: 'regions',
        defaultLayerName: 'default',
        layouts: {'regions': layout},
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'regions',
            bindings: {
              KeyId('a'): KeyBinding(
                action: KeyboardAction.character('a'),
                label: 'a',
              ),
            },
            regions: {'a': TouchpadRegion()},
          ),
        },
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('Region binding "a" has no region slot'),
          ),
        ),
      );
    });
  });
}
