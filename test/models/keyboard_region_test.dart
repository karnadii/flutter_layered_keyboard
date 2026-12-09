import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  RadialMenuItem(action: KeyboardAction.character('a'), label: 'A'),
];

void main() {
  group('KeyboardRegion', () {
    test('a trackpad has a default spoken label', () {
      const region = TrackpadRegion();
      expect(region.defaultSemanticLabel, 'Trackpad');
      expect(region.semanticLabel, isNull);
    });

    test('trackpads compare by value', () {
      expect(const TrackpadRegion(), const TrackpadRegion());
      expect(
        const TrackpadRegion(semanticLabel: 'Touch area'),
        isNot(const TrackpadRegion()),
      );
      expect(
        const TrackpadRegion(semanticLabel: 'Touch area').hashCode,
        const TrackpadRegion(semanticLabel: 'Touch area').hashCode,
      );
    });

    test('layerChange is part of every region value', () {
      const handOver = RegionLayerChange.handOver;
      expect(
        const TrackpadRegion(layerChange: handOver),
        isNot(const TrackpadRegion()),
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
        const TrackpadRegion(layerChange: handOver).hashCode,
        const TrackpadRegion(layerChange: handOver).hashCode,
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

  group('KeyboardRegionEvent', () {
    test('events compare by kind, region and delta', () {
      expect(
        const TrackpadMoveEvent(regionId: 'pad', delta: Offset(2, 3)),
        const TrackpadMoveEvent(regionId: 'pad', delta: Offset(2, 3)),
      );
      expect(
        const TrackpadMoveEvent(regionId: 'pad', delta: Offset(2, 3)),
        isNot(const TrackpadMoveEvent(regionId: 'pad', delta: Offset(3, 2))),
      );
      expect(
        const TrackpadScrollEvent(regionId: 'pad', delta: Offset(1, 1)),
        isNot(const TrackpadMoveEvent(regionId: 'pad', delta: Offset(1, 1))),
      );
      expect(
        const RegionTouchStartEvent(regionId: 'pad'),
        isNot(const RegionTouchEndEvent(regionId: 'pad')),
      );
      expect(
        const TrackpadTapEvent(regionId: 'pad'),
        isNot(const TrackpadTwoFingerTapEvent(regionId: 'pad')),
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
        regions: {'pad': TrackpadRegion()},
      );

      expect(layer.regions['pad'], const TrackpadRegion());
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
            regions: {'pad': TrackpadRegion()},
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
            regions: {'a': TrackpadRegion()},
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

  group('region event channel', () {
    test('delivers to listeners until removed', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      final first = <KeyboardRegionEvent>[];
      final second = <KeyboardRegionEvent>[];
      controller
        ..addRegionEventListener(first.add)
        ..addRegionEventListener(second.add);

      controller.emitRegionEvent(const RegionTouchStartEvent(regionId: 'pad'));
      controller.removeRegionEventListener(second.add);
      controller.emitRegionEvent(const RegionTouchEndEvent(regionId: 'pad'));

      expect(first, const [
        RegionTouchStartEvent(regionId: 'pad'),
        RegionTouchEndEvent(regionId: 'pad'),
      ]);
      expect(second, const [RegionTouchStartEvent(regionId: 'pad')]);
    });

    test('key listeners do not see region events', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      final keys = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(keys.add);

      controller.emitRegionEvent(const RegionTouchStartEvent(regionId: 'pad'));

      expect(keys, isEmpty);
    });
  });
}
