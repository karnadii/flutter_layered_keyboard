import 'package:fake_async/fake_async.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _b = KeyBinding(action: KeyboardAction.character('b'), label: 'b');
const _c = KeyBinding(action: KeyboardAction.character('c'), label: 'c');

KeyboardKeymap _twoLayers(KeyBinding dual) => KeyboardKeymap(
  name: 'flavor',
  defaultLayerName: 'first',
  layers: {
    'first': KeyboardLayer.rows('first', [
      [dual, _a],
    ]),
    'second': KeyboardLayer.rows('second', [
      [_b, _c],
    ]),
  },
);

List<LayeredKeyboardEvent> _taps(KeyboardHarness harness, KeyBinding key) =>
    harness.events
        .where(
          (event) =>
              event.type == LayeredKeyboardEventType.keyTap &&
              identical(event.key, key),
        )
        .toList();

void main() {
  group('hold-tap flavors', () {
    testWidgets('holdPreferred: a fast second finger lands on the held layer', (
      tester,
    ) async {
      final lt = KeyBinding.holdTap(
        label: 'lt',
        tap: const KeyboardAction.character('x'),
        hold: const KeyboardAction.layerMomentary('second'),
        flavor: HoldTapFlavor.holdPreferred,
      );
      final harness = await pumpKeymap(tester, _twoLayers(lt));

      final first = await tester.startGesture(
        tester.getCenter(find.text('lt')),
      );
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      await second.up();
      await tester.pumpAndSettle();
      // The interrupt resolved the hold-tap first, and the second press
      // re-resolved to the second layer's key at its slot.
      expect(_taps(harness, _c), hasLength(1), reason: 'second layer key taps');
      expect(_taps(harness, _a), isEmpty, reason: 'base key never taps');

      await first.up();
      await tester.pumpAndSettle();
      expect(_taps(harness, lt), isEmpty, reason: 'no tap from the hold side');
    });

    testWidgets('tapPreferred: a fast second finger still taps the base key', (
      tester,
    ) async {
      final lt = KeyBinding.holdTap(
        label: 'lt',
        tap: const KeyboardAction.character('x'),
        hold: const KeyboardAction.layerMomentary('second'),
      );
      final harness = await pumpKeymap(tester, _twoLayers(lt));

      final first = await tester.startGesture(
        tester.getCenter(find.text('lt')),
      );
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      await second.up();
      await tester.pumpAndSettle();
      expect(_taps(harness, _a), hasLength(1));
      expect(_taps(harness, _c), isEmpty);

      await first.up();
      await tester.pumpAndSettle();
    });

    testWidgets('requirePriorIdle: a hurried press taps, an idle press holds', (
      tester,
    ) async {
      final dual = KeyBinding.holdTap(
        label: 'mt',
        tap: const KeyboardAction.character('x'),
        hold: const KeyboardAction.modifier(ModifierType.ctrl),
        requirePriorIdle: const Duration(milliseconds: 500),
      );
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'idle',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer.rows('default', [
              [dual, _a],
            ]),
          },
        ),
      );

      // A quick tap of a changes the idle clock; the hurried dual press
      // must tap even when held past the tapping term.
      var gesture = await tester.startGesture(tester.getCenter(find.text('a')));
      await gesture.up();
      await tester.pump();
      gesture = await tester.startGesture(
        tester.getCenter(find.text('mt').first),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isFalse,
        reason: 'hurried press never holds',
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_taps(harness, dual), hasLength(1), reason: 'hurried press taps');

      // After real idle (the controller clock is real time here), the
      // same press holds.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      gesture = await tester.startGesture(
        tester.getCenter(find.text('mt').first),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isTrue,
        reason: 'idle press holds',
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('one-shot modifier', () {
    const ctrl = KeyBinding(
      action: KeyboardAction.oneShotModifier(ModifierType.ctrl),
      label: 'Ctrl',
    );

    LayeredKeyboardController controller() {
      final c = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'oneshot',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer.rows('default', [
              [ctrl, _a, _b],
            ]),
          },
        ),
      );
      addTearDown(c.dispose);
      return c;
    }

    test('a tap arms it for one content key, then lets go', () {
      final c = controller();
      final events = <LayeredKeyboardEvent>[];
      c.addKeyEventListener(events.add);

      KeyboardRuntime.of(c).tapBinding(ctrl);
      expect(c.oneShotModifiers, {ModifierType.ctrl});
      expect(c.isModifierActive(ModifierType.ctrl), isTrue);

      KeyboardRuntime.of(c).tapBinding(_a);
      final aTap = events.lastWhere(
        (e) =>
            e.type == LayeredKeyboardEventType.keyTap && identical(e.key, _a),
      );
      expect(aTap.modifiers, contains(ModifierType.ctrl));
      expect(c.oneShotModifiers, isEmpty, reason: 'spent on the content key');
      expect(c.isModifierActive(ModifierType.ctrl), isFalse);
    });

    test('rapid taps latch it, one more tap turns it off', () {
      final c = controller();
      for (var i = 0; i < 5; i++) {
        KeyboardRuntime.of(c).tapBinding(ctrl);
      }
      expect(c.oneShotModifiers, isEmpty, reason: 'latched, not armed');
      expect(c.isModifierActive(ModifierType.ctrl), isTrue);

      KeyboardRuntime.of(c).tapBinding(_a);
      expect(
        c.isModifierActive(ModifierType.ctrl),
        isTrue,
        reason: 'latched survives a content key',
      );

      KeyboardRuntime.of(c).tapBinding(ctrl);
      expect(c.isModifierActive(ModifierType.ctrl), isFalse);
    });

    test('an unused arm times out', () {
      fakeAsync((async) {
        final c = controller();
        KeyboardRuntime.of(c).tapBinding(ctrl);
        expect(c.oneShotModifiers, {ModifierType.ctrl});
        async.elapse(const Duration(seconds: 6));
        expect(c.oneShotModifiers, isEmpty);
        expect(c.isModifierActive(ModifierType.ctrl), isFalse);
      });
    });

    testWidgets('held, it acts as a plain modifier and arms nothing', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'oneshot-held',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer.rows('default', [
              [ctrl, _a],
            ]),
          },
        ),
      );
      final first = await tester.startGesture(
        tester.getCenter(find.text('Ctrl')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isTrue,
        reason: 'held modifier is active',
      );

      final second = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      await second.up();
      await tester.pumpAndSettle();
      expect(_taps(harness, _a), hasLength(1));
      expect(
        _taps(harness, _a).single.modifiers,
        contains(ModifierType.ctrl),
        reason: 'the chord lands while held',
      );

      await first.up();
      await tester.pumpAndSettle();
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isFalse,
        reason: 'a held press arms nothing',
      );
      expect(harness.controller.oneShotModifiers, isEmpty);
    });
  });

  test('a delay step is a no-op on the text path', () {
    final handler = TextInputHandler();
    addTearDown(handler.dispose);
    const binding = KeyBinding(
      action: KeyboardAction.macroSequence([
        KeyboardAction.character('a'),
        KeyboardAction.delay(Duration(milliseconds: 250)),
        KeyboardAction.character('b'),
      ]),
    );
    final value = handler.applyEventToValue(
      TextEditingValue.empty,
      const LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: binding,
        layerName: 'default',
      ),
    );
    expect(value.text, 'ab');
  });
}
