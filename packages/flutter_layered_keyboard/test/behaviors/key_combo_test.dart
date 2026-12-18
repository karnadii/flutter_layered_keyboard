import 'package:fake_async/fake_async.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

/// The keys every test keymap lays out, in reading order.
const _slotIds = ['f', 'j', 'k', 'a', 'b', 'm'];

KeyBinding _letter(String id) => KeyBinding.character(id, label: id);

/// The binding a combo fires unless a test gives another one.
KeyBinding _comboOutput([String character = 'X']) =>
    KeyBinding.character(character, label: character);

KeyCombo _combo({
  Set<String> keyIds = const {'f', 'j'},
  KeyBinding? binding,
  Duration timeout = const Duration(milliseconds: 50),
  Set<String>? layerNames,
  Duration? requirePriorIdle,
  bool slowRelease = false,
}) => KeyCombo(
  keyIds: keyIds,
  binding: binding ?? _comboOutput(),
  timeout: timeout,
  layerNames: layerNames,
  requirePriorIdle: requirePriorIdle,
  slowRelease: slowRelease,
);

/// A keymap with a `default` and a `symbols` layer over one six-key layout.
Keymap _keymap({
  List<KeyCombo> combos = const [],
  Map<String, KeyBinding> overrides = const {},
}) {
  KeyBinding bindingOf(String id) => overrides[id] ?? _letter(id);
  return Keymap(
    name: 'combo-test',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer(
        name: 'default',
        layoutId: 'grid',
        bindings: {for (final id in _slotIds) id: bindingOf(id)},
      ),
      KeyboardLayer(
        name: 'symbols',
        layoutId: 'grid',
        bindings: {for (final id in _slotIds) id: bindingOf(id)},
      ),
    ],
    layouts: [
      KeyboardLayout(
        'grid',
        RowNode([for (final id in _slotIds) LayoutChild.flex(KeySlot(id), 1)]),
      ),
    ],
    combos: combos,
  );
}

/// A controller with its events recorded.
class _Rig {
  _Rig({
    List<KeyCombo> combos = const [],
    Map<String, KeyBinding> overrides = const {},
  }) : controller = LayeredKeyboardController(
         keymap: _keymap(combos: combos, overrides: overrides),
       ) {
    controller.addKeyEventListener(events.add);
    addTearDown(controller.dispose);
  }

  final LayeredKeyboardController controller;
  final List<LayeredKeyboardEvent> events = [];

  void down(String id) => controller.pressKey(id);

  void up(String id) => controller.releaseKey(id);
}

/// Every tap's character or default label, oldest first.
List<String> _taps(List<LayeredKeyboardEvent> events) => [
  for (final event in events)
    if (event.type == LayeredKeyboardEventType.keyTap)
      event.character ?? event.effectiveAction.defaultLabel,
];

/// Every key-down binding label, oldest first.
List<String> _downs(List<LayeredKeyboardEvent> events) => [
  for (final event in events)
    if (event.type == LayeredKeyboardEventType.keyDown)
      event.binding.label ?? '',
];

/// How many key-ups a binding with [label] produced.
int _upsOf(List<LayeredKeyboardEvent> events, String label) => events
    .where(
      (event) =>
          event.type == LayeredKeyboardEventType.keyUp &&
          event.binding.label == label,
    )
    .length;

/// How many key-downs a binding with [label] produced.
int _downsOf(List<LayeredKeyboardEvent> events, String label) => events
    .where(
      (event) =>
          event.type == LayeredKeyboardEventType.keyDown &&
          event.binding.label == label,
    )
    .length;

void main() {
  group('KeyCombo', () {
    test('copyWith keeps the nullable fields unless it clears them', () {
      final combo = _combo(
        layerNames: {'default'},
        requirePriorIdle: const Duration(milliseconds: 100),
        slowRelease: true,
      );

      expect(combo.copyWith().layerNames, {'default'});
      expect(
        combo.copyWith().requirePriorIdle,
        const Duration(milliseconds: 100),
      );
      expect(combo.copyWith().slowRelease, isTrue);
      expect(combo.copyWith(layerNames: null).layerNames, isNull);
      expect(combo.copyWith(requirePriorIdle: null).requirePriorIdle, isNull);
      expect(combo.copyWith(slowRelease: false).slowRelease, isFalse);
      expect(combo.copyWith(timeout: Duration.zero).timeout, Duration.zero);
    });

    test('equality is by value, sets aside order', () {
      final one = _combo(keyIds: {'f', 'j'});
      final two = _combo(keyIds: {'j', 'f'});
      expect(one, two);
      expect(one.hashCode, two.hashCode);
      expect(
        one.copyWith(timeout: const Duration(milliseconds: 1)),
        isNot(one),
      );
      expect(one.copyWith(layerNames: {'default'}), isNot(one));
      expect(one.toString(), contains('f + j'));
    });

    test('validate rejects a combo with fewer than two keys', () {
      final keymap = _keymap(
        combos: [
          _combo(keyIds: {'f'}),
        ],
      );
      expect(keymap.validate, throwsArgumentError);
    });

    test('validate rejects a negative timeout', () {
      final keymap = _keymap(
        combos: [_combo(timeout: const Duration(milliseconds: -1))],
      );
      expect(keymap.validate, throwsArgumentError);
    });

    test('validate rejects an unknown layer name', () {
      final keymap = _keymap(
        combos: [
          _combo(layerNames: {'missing'}),
        ],
      );
      expect(keymap.validate, throwsArgumentError);
    });

    test('validate accepts a well formed combo', () {
      final keymap = _keymap(
        combos: [
          _combo(layerNames: {'default', 'symbols'}, requirePriorIdle: null),
        ],
      );
      expect(keymap.validate, returnsNormally);
    });

    test('the keymap keeps combos in copyWith and equality', () {
      final keymap = _keymap(combos: [_combo()]);
      expect(keymap.combos, hasLength(1));
      expect(keymap.copyWith(combos: const []).combos, isEmpty);
      expect(keymap.copyWith(), keymap);
      expect(keymap.copyWith(combos: const []), isNot(keymap));
      expect(_keymap().combos, isEmpty);
    });
  });

  group('combo resolution', () {
    test('two keys fire one binding, in either order', () {
      for (final order in [
        ['f', 'j'],
        ['j', 'f'],
      ]) {
        fakeAsync((async) {
          final rig = _Rig(combos: [_combo()]);
          rig.down(order[0]);
          rig.down(order[1]);
          expect(_downs(rig.events), ['X'], reason: 'order $order');
          rig.up(order[0]);
          rig.up(order[1]);
          expect(_taps(rig.events), ['X'], reason: 'order $order');
          expect(_upsOf(rig.events, 'X'), 1);
          async.flushMicrotasks();
        });
      }
    });

    test('three keys fire one binding', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(keyIds: {'f', 'j', 'k'}, binding: _comboOutput('Y')),
          ],
        );
        rig.down('k');
        rig.down('f');
        rig.down('j');
        expect(_downs(rig.events), ['Y']);
        rig.up('f');
        rig.up('j');
        rig.up('k');
        expect(_taps(rig.events), ['Y']);
        expect(_upsOf(rig.events, 'Y'), 1);
        async.flushMicrotasks();
      });
    });

    test('a key outside every combo fires immediately', () {
      fakeAsync((async) {
        final rig = _Rig(combos: [_combo()]);
        rig.down('a');
        expect(rig.controller.pressedKeyIds.value, contains('a'));
        rig.up('a');
        expect(_taps(rig.events), ['a']);
        async.flushMicrotasks();
      });
    });

    test('a lone combo key fires after the timeout', () {
      fakeAsync((async) {
        final rig = _Rig(combos: [_combo()]);
        rig.down('f');
        expect(rig.events, isEmpty);
        async.elapse(const Duration(milliseconds: 49));
        expect(rig.events, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(_downs(rig.events), ['f']);
        rig.up('f');
        expect(_taps(rig.events), ['f']);

        // The next key gets its own window, then fires normally too.
        rig.down('j');
        async.elapse(const Duration(milliseconds: 50));
        rig.up('j');
        expect(_taps(rig.events), ['f', 'j']);
      });
    });

    test('releasing a combo key before the timeout replays it at once', () {
      fakeAsync((async) {
        final rig = _Rig(combos: [_combo()]);
        rig.down('f');
        expect(rig.events, isEmpty);
        rig.up('f');
        expect(_taps(rig.events), ['f']);
        expect(_downs(rig.events), ['f']);
      });
    });

    test('an unrelated key flushes the buffer first', () {
      fakeAsync((async) {
        final rig = _Rig(combos: [_combo()]);
        rig.down('f');
        rig.down('a');
        expect(_downs(rig.events), ['f', 'a']);
        rig.up('f');
        rig.up('a');
        expect(_taps(rig.events), ['f', 'a']);
        async.flushMicrotasks();
      });
    });

    test('a superset combo is preferred while it can still complete', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(binding: _comboOutput('X')),
            _combo(keyIds: {'f', 'j', 'k'}, binding: _comboOutput('Y')),
          ],
        );
        rig.down('f');
        rig.down('j');
        expect(_downs(rig.events), isEmpty);
        async.elapse(const Duration(milliseconds: 50));
        expect(_downs(rig.events), ['X']);
        rig.up('f');
        rig.up('j');
        expect(_taps(rig.events), ['X']);
      });
    });

    test('a shorter sibling timeout does not cancel a longer combo', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(
              keyIds: {'f', 'j'},
              binding: _comboOutput('X'),
              timeout: const Duration(milliseconds: 30),
            ),
            _combo(
              keyIds: {'f', 'k'},
              binding: _comboOutput('Y'),
              timeout: const Duration(milliseconds: 80),
            ),
          ],
        );
        rig.down('f');
        async.elapse(const Duration(milliseconds: 40));
        expect(rig.events, isEmpty);
        rig.down('k');
        expect(_downs(rig.events), ['Y']);
        rig.up('f');
        rig.up('k');
        expect(_taps(rig.events), ['Y']);
      });
    });

    test('completing the superset fires it instead', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(binding: _comboOutput('X')),
            _combo(keyIds: {'f', 'j', 'k'}, binding: _comboOutput('Y')),
          ],
        );
        rig.down('f');
        rig.down('j');
        rig.down('k');
        expect(_downs(rig.events), ['Y']);
        rig.up('f');
        rig.up('j');
        rig.up('k');
        expect(_taps(rig.events), ['Y']);
        expect(_upsOf(rig.events, 'Y'), 1);
      });
    });

    test('releasing early fires the matched subset', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(binding: _comboOutput('X')),
            _combo(keyIds: {'f', 'j', 'k'}, binding: _comboOutput('Y')),
          ],
        );
        rig.down('f');
        rig.down('j');
        expect(_taps(rig.events), isEmpty);
        rig.up('j');
        expect(_taps(rig.events), ['X']);
        rig.up('f');
        expect(_taps(rig.events), ['X']);
      });
    });

    test('a non-extending key activates the matched subset first', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(binding: _comboOutput('X')),
            _combo(keyIds: {'f', 'j', 'k'}, binding: _comboOutput('Y')),
          ],
        );
        rig.down('f');
        rig.down('j');
        rig.down('a');
        expect(_downs(rig.events), ['X', 'a']);
        rig.up('f');
        rig.up('j');
        rig.up('a');
        expect(_taps(rig.events), ['X', 'a']);
      });
    });

    test('slowRelease false releases on the first key up, once', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(
              binding: const KeyBinding(
                action: KeyboardAction.layerMomentary('symbols'),
                label: 'sym',
              ),
            ),
          ],
        );
        rig.down('f');
        rig.down('j');
        expect(rig.controller.currentLayerName, 'symbols');
        rig.up('f');
        expect(rig.controller.currentLayerName, 'default');
        rig.up('j');
        expect(rig.controller.currentLayerName, 'default');
        expect(_upsOf(rig.events, 'sym'), 1);
      });
    });

    test('slowRelease true holds until the last key up', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(
              slowRelease: true,
              binding: const KeyBinding(
                action: KeyboardAction.layerMomentary('symbols'),
                label: 'sym',
              ),
            ),
          ],
        );
        rig.down('f');
        rig.down('j');
        expect(rig.controller.currentLayerName, 'symbols');
        rig.up('f');
        expect(rig.controller.currentLayerName, 'symbols');
        rig.up('j');
        expect(rig.controller.currentLayerName, 'default');
        expect(_upsOf(rig.events, 'sym'), 1);
      });
    });

    test('layerNames limits the combo to its layers', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [
            _combo(layerNames: {'symbols'}),
          ],
        );

        rig.down('f');
        rig.down('j');
        expect(rig.controller.pressedKeyIds.value, containsAll(['f', 'j']));
        rig.up('f');
        rig.up('j');
        expect(_taps(rig.events), ['f', 'j']);
        expect(_taps(rig.events), isNot(contains('X')));

        rig.controller.switchLayer('symbols');
        rig.events.clear();
        rig.down('f');
        rig.down('j');
        expect(_downs(rig.events), ['X']);
        rig.up('f');
        rig.up('j');
        expect(_taps(rig.events), ['X']);
        expect(_upsOf(rig.events, 'X'), 1);
      });
    });

    test('requirePriorIdle suppresses the combo during fast typing', () {
      var now = DateTime(2026);
      final controller = LayeredKeyboardController(
        keymap: _keymap(
          combos: [_combo(requirePriorIdle: const Duration(milliseconds: 100))],
        ),
        clock: () => now,
      );
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);

      controller.pressKey('a');
      controller.releaseKey('a');
      now = now.add(const Duration(milliseconds: 10));
      controller.pressKey('f');
      // Too soon: f starts normally instead of waiting for a combo.
      expect(controller.pressedKeyIds.value, contains('f'));
      controller.releaseKey('f');
      expect(_taps(events), ['a', 'f']);

      now = now.add(const Duration(milliseconds: 200));
      controller.pressKey('f');
      // Idle enough: f waits for the combo instead of starting.
      expect(_downsOf(events, 'f'), 1);
      controller.pressKey('j');
      expect(_downs(events), ['a', 'f', 'X']);
      controller.releaseKey('f');
      controller.releaseKey('j');
      expect(_taps(events), ['a', 'f', 'X']);
      expect(_upsOf(events, 'X'), 1);
    });

    test('a combo resolves before a tap dance on its key', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [_combo()],
          overrides: {
            'f': KeyBinding.behavior(
              const TapDanceBehavior(taps: [KeyboardAction.character('1')]),
              label: 'td',
            ),
          },
        );
        rig.down('f');
        rig.down('j');
        expect(_downs(rig.events), ['X']);
        async.elapse(const Duration(milliseconds: 500));
        expect(_downs(rig.events), ['X']);
        rig.up('f');
        rig.up('j');
        expect(_taps(rig.events), ['X']);
        expect(_taps(rig.events), isNot(contains('1')));
      });
    });

    test('a combo resolves before a hold-tap on its key', () {
      fakeAsync((async) {
        final rig = _Rig(
          combos: [_combo()],
          overrides: {
            'f': KeyBinding.holdTap(
              tap: const KeyboardAction.character('f'),
              hold: const KeyboardAction.layerMomentary('symbols'),
              tappingTerm: const Duration(milliseconds: 100),
              label: 'ht',
            ),
          },
        );
        rig.down('f');
        rig.down('j');
        expect(_downs(rig.events), ['X']);
        async.elapse(const Duration(milliseconds: 200));
        expect(rig.controller.currentLayerName, 'default');
        expect(_downs(rig.events), ['X']);
        rig.up('f');
        rig.up('j');
        expect(_taps(rig.events), ['X']);
      });
    });

    test('swapping the keymap releases a held combo once', () {
      fakeAsync((async) {
        final rig = _Rig(combos: [_combo()]);
        rig.down('f');
        rig.down('j');
        expect(_upsOf(rig.events, 'X'), 0);

        rig.controller.keymap = _keymap();
        expect(_upsOf(rig.events, 'X'), 1);

        rig.up('f');
        rig.up('j');
        expect(_upsOf(rig.events, 'X'), 1);
      });
    });

    test('disposing releases a held combo once', () {
      final controller = LayeredKeyboardController(
        keymap: _keymap(combos: [_combo()]),
      );
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);

      controller.pressKey('f');
      controller.pressKey('j');
      expect(_upsOf(events, 'X'), 0);
      controller.dispose();
      expect(_upsOf(events, 'X'), 1);
    });

    test('disposing drops buffered keys without events', () {
      fakeAsync((async) {
        final controller = LayeredKeyboardController(
          keymap: _keymap(combos: [_combo()]),
        );
        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);

        controller.pressKey('f');
        controller.dispose();
        async.elapse(const Duration(milliseconds: 200));
        expect(events, isEmpty);
      });
    });

    testWidgets('two touches on the keys fire the combo, not the letters', (
      tester,
    ) async {
      final harness = await pumpKeymap(tester, _keymap(combos: [_combo()]));

      final first = await tester.startGesture(tester.getCenter(find.text('f')));
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('j')),
      );
      await tester.pump();

      expect(_downs(harness.events), ['X']);
      expect(_taps(harness.events), isEmpty);

      await first.up();
      await second.up();
      await tester.pumpAndSettle();
      expect(_taps(harness.events), ['X']);
      expect(_downs(harness.events), ['X']);
    });
  });
}
