import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';

/// A two-layer keymap: a momentary layer key, a character, and a
/// hold-tap whose hold raises the second layer.
Keymap _keymap() {
  final mo = KeyBinding.layerMomentary('second', label: 'mo');
  final lt = KeyBinding.holdTap(
    label: 'lt',
    tap: const KeyboardAction.character('x'),
    hold: const KeyboardAction.layerMomentary('second'),
  );
  return Keymap(
    name: 'test',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [
          mo,
          KeyBinding.character('a'),
          lt,
          KeyBinding.behavior(
            const TapDanceBehavior(
              taps: [
                KeyboardAction.character('1'),
                KeyboardAction.character('2'),
              ],
            ),
            label: 'td',
          ),
        ],
      ]),
      KeyboardLayer.rows('second', [
        [
          KeyBinding.character('m'),
          KeyBinding.character('c'),
          KeyBinding.character('y'),
          KeyBinding.character('n'),
        ],
      ]),
    ],
  );
}

const _mo = 'auto:0:0';
const _a = 'auto:0:1';
const _lt = 'auto:0:2';
const _td = 'auto:0:3';

class _Rig {
  _Rig(this.controller) {
    controller.addKeyEventListener(events.add);
  }

  final LayeredKeyboardController controller;
  final List<LayeredKeyboardEvent> events = [];

  int count(LayeredKeyboardEventType type, String slot) => events
      .where(
        (event) =>
            event.type == type &&
            identical(
              event.binding,
              controller.keymap.layer('default')!.bindings[slot] ??
                  controller.keymap.layer('second')!.bindings[slot],
            ),
      )
      .length;

  List<LayeredKeyboardEvent> tapsOf(String character) => events
      .where(
        (event) =>
            event.type == LayeredKeyboardEventType.keyTap &&
            event.character == character,
      )
      .toList();
}

void main() {
  group('pressing keys from code', () {
    test('pressKey and releaseKey tap through the normal path', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);
      final rig = _Rig(controller);

      controller.pressKey(_a);
      expect(controller.pressedKeyIds.value, {_a});
      expect(rig.count(LayeredKeyboardEventType.keyDown, _a), 1);

      controller.releaseKey(_a);
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(rig.tapsOf('a'), hasLength(1));
      expect(rig.count(LayeredKeyboardEventType.keyUp, _a), 1);
    });

    test('a repeated press and release from code count once', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);
      final rig = _Rig(controller);

      controller.pressKey(_a);
      controller.pressKey(_a);
      controller.releaseKey(_a);
      controller.releaseKey(_a);

      expect(rig.count(LayeredKeyboardEventType.keyDown, _a), 1);
      expect(rig.count(LayeredKeyboardEventType.keyTap, _a), 1);
      expect(rig.count(LayeredKeyboardEventType.keyUp, _a), 1);
    });

    test('releasing uses the binding that was pressed', () {
      final keymap = _keymap();
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      final rig = _Rig(controller);
      final secondBinding = keymap.layer('second')!.bindings[_a]!;

      controller.pressKey(_mo);
      expect(controller.currentLayerName, 'second');
      controller.pressKey(_a);
      controller.releaseKey(_mo);
      expect(controller.currentLayerName, 'default');
      controller.releaseKey(_a);

      final taps = rig.tapsOf('c');
      expect(taps, hasLength(1));
      expect(taps.single.binding, same(secondBinding));
    });

    test('unknown ids throw naming the id and the layer', () async {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);

      expect(
        () => controller.pressKey('nope'),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.invalidValue, 'invalidValue', 'nope')
              .having((e) => e.message, 'message', contains('default')),
        ),
      );
      await expectLater(controller.tapKey('nope'), throwsArgumentError);
      expect(() => controller.releaseKey('nope'), returnsNormally);
    });

    test('showPressed only changes how the key looks', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);
      final rig = _Rig(controller);

      controller.showPressed(_a, isPressed: true);
      expect(controller.pressedKeyIds.value, {_a});
      expect(rig.events, isEmpty);
      expect(controller.pressedBindings.value, isEmpty);

      controller.showPressed('nope', isPressed: true);
      expect(controller.pressedKeyIds.value, {_a, 'nope'});

      controller.showPressed(_a, isPressed: false);
      expect(controller.pressedKeyIds.value, {'nope'});

      controller.clearShownPressed();
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(rig.events, isEmpty);
    });

    test('dispose releases every pressed key once', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      final rig = _Rig(controller);

      controller.pressKey(_a);
      controller.pressKey(_mo);
      controller.dispose();

      expect(rig.count(LayeredKeyboardEventType.keyDown, _a), 1);
      expect(rig.count(LayeredKeyboardEventType.keyUp, _a), 1);
      expect(rig.count(LayeredKeyboardEventType.keyUp, _mo), 1);
      expect(controller.pressedBindings.value, isEmpty);
    });

    test('a device key is held and released on the output', () {
      final devices = FakeDeviceOutput();
      addTearDown(devices.dispose);
      final keymap = Keymap(
        name: 'device',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [
              const KeyBinding(
                action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
                label: 'A',
              ),
            ],
          ]),
        ],
      );
      final controller = LayeredKeyboardController(
        keymap: keymap,
        deviceOutput: devices,
      );
      addTearDown(controller.dispose);

      controller.pressKey('auto:0:0');
      expect(devices.isKeyHeld(PhysicalKeyboardKey.keyA), isTrue);

      controller.releaseKey('auto:0:0');
      expect(devices.isKeyHeld(PhysicalKeyboardKey.keyA), isFalse);
    });

    test('tapKey taps a hold-tap under the term', () {
      fakeAsync((async) {
        final controller = LayeredKeyboardController(keymap: _keymap());
        addTearDown(controller.dispose);
        final rig = _Rig(controller);

        var completed = false;
        controller.tapKey(_lt).then((_) => completed = true);
        async.elapse(const Duration(milliseconds: 40));
        async.flushMicrotasks();

        expect(completed, isTrue);
        expect(rig.tapsOf('x'), hasLength(1));
        expect(rig.count(LayeredKeyboardEventType.keyUp, _lt), 1);
        expect(
          async.pendingTimers,
          isEmpty,
          reason: 'no timer is left pending',
        );
      });
    });

    test('tapKey presses the hold side past the term', () {
      fakeAsync((async) {
        final controller = LayeredKeyboardController(keymap: _keymap());
        addTearDown(controller.dispose);
        final rig = _Rig(controller);

        var completed = false;
        controller
            .tapKey(_lt, hold: const Duration(milliseconds: 250))
            .then((_) => completed = true);
        async.elapse(const Duration(milliseconds: 200));
        expect(controller.currentLayerName, 'second');

        async.elapse(const Duration(milliseconds: 50));
        async.flushMicrotasks();

        expect(completed, isTrue);
        expect(controller.currentLayerName, 'default');
        expect(rig.tapsOf('x'), isEmpty);
        expect(rig.count(LayeredKeyboardEventType.keyUp, _lt), 1);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('behaviours run from code presses', () {
      fakeAsync((async) {
        final controller = LayeredKeyboardController(keymap: _keymap());
        addTearDown(controller.dispose);
        final rig = _Rig(controller);

        controller.pressKey(_td);
        controller.releaseKey(_td);
        expect(rig.tapsOf('1'), isEmpty, reason: 'still dancing');

        async.elapse(const Duration(milliseconds: 200));
        expect(rig.tapsOf('1'), hasLength(1));
      });
    });
  });
}
