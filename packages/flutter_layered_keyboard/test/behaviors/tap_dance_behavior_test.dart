import 'package:fake_async/fake_async.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

const _term = Duration(milliseconds: 200);

Keymap _keymap(KeyBinding dance) => Keymap(
  name: 'tapdance',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [
      [dance, KeyBinding.character('x')],
    ]),
  ],
);

KeyBinding _dance({KeyboardAction? hold, Duration? term = _term}) =>
    KeyBinding.behavior(
      TapDanceBehavior(
        taps: const [
          KeyboardAction.character('a'),
          KeyboardAction.character('b'),
        ],
        hold: hold,
        tappingTerm: term,
      ),
      label: 'td',
    );

class _Rig {
  _Rig(this.controller, this.dance) : runtime = KeyboardRuntime.of(controller) {
    controller.addKeyEventListener(events.add);
  }

  final LayeredKeyboardController controller;
  final KeyboardRuntime runtime;
  final KeyBinding dance;
  final List<LayeredKeyboardEvent> events = [];

  void down() => runtime.pressBinding(dance, behaviorSlotId: 'td');

  void up() => runtime.releaseBinding(dance);

  void tap() {
    down();
    up();
  }

  /// The actions this tap-dance emitted, in order.
  List<KeyboardAction> get emitted => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyTap &&
          identical(event.binding, dance))
        event.effectiveAction,
  ];

  int count(LayeredKeyboardEventType type) =>
      events.where((event) => event.type == type).length;
}

void main() {
  group('TapDanceBehavior', () {
    test('one tap resolves after the term, not before', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        expect(rig.emitted, isEmpty, reason: 'still dancing');
        async.elapse(const Duration(milliseconds: 199));
        expect(rig.emitted, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(rig.emitted, [const KeyboardAction.character('a')]);
        expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
      });
    });

    test('the term defaults to the controllers', () {
      fakeAsync((async) {
        final dance = _dance(term: null);
        final rig = _Rig(
          LayeredKeyboardController(
            keymap: _keymap(dance),
            tappingTerm: const Duration(milliseconds: 120),
          ),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        async.elapse(const Duration(milliseconds: 119));
        expect(rig.emitted, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(rig.emitted, hasLength(1));
      });
    });

    test('a second tap in the term advances the count', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        async.elapse(const Duration(milliseconds: 100));
        rig.tap();
        async.elapse(const Duration(milliseconds: 199));
        expect(rig.emitted, isEmpty, reason: 'the term runs from the last tap');
        async.elapse(const Duration(milliseconds: 1));
        expect(rig.emitted, [const KeyboardAction.character('b')]);
        expect(rig.count(LayeredKeyboardEventType.keyDown), 2);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 2);
      });
    });

    test('a tap past the end taps the last action', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        rig.tap();
        rig.tap();
        async.elapse(_term);
        expect(rig.emitted, [const KeyboardAction.character('b')]);
      });
    });

    test('a tap after the term starts a new dance', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        async.elapse(_term);
        rig.tap();
        async.elapse(_term);
        expect(rig.emitted, [
          const KeyboardAction.character('a'),
          const KeyboardAction.character('a'),
        ]);
      });
    });

    test('holding past the term presses hold until release', () {
      fakeAsync((async) {
        final dance = _dance(
          hold: const KeyboardAction.modifier(ModifierType.ctrl),
        );
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.down();
        async.elapse(const Duration(milliseconds: 199));
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isFalse);
        async.elapse(const Duration(milliseconds: 1));
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isTrue);

        // Another key typed under the hold carries the modifier.
        final other = KeyBinding.character('x');
        rig.runtime.tapBinding(other);
        final otherTap = rig.events.lastWhere(
          (event) =>
              event.type == LayeredKeyboardEventType.keyTap &&
              identical(event.binding, other),
        );
        expect(otherTap.modifiers, contains(ModifierType.ctrl));

        rig.up();
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isFalse);
        expect(rig.emitted, isEmpty, reason: 'the hold replaced the taps');
        expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
      });
    });

    test('with no hold, a held tap counts as a tap', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.down();
        async.elapse(_term);
        expect(rig.emitted, [const KeyboardAction.character('a')]);
        rig.up();
        async.elapse(const Duration(seconds: 1));
        expect(rig.emitted, hasLength(1), reason: 'the release adds nothing');
        expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
      });
    });

    test('another key resolves the dance before it goes down', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        final other = KeyBinding.character('x');
        rig.runtime.pressBinding(other);

        final tapIndex = rig.events.indexWhere(
          (event) =>
              event.type == LayeredKeyboardEventType.keyTap &&
              event.effectiveAction == const KeyboardAction.character('a'),
        );
        final otherDownIndex = rig.events.indexWhere(
          (event) =>
              event.type == LayeredKeyboardEventType.keyDown &&
              identical(event.binding, other),
        );
        expect(tapIndex, greaterThanOrEqualTo(0));
        expect(otherDownIndex, greaterThan(tapIndex));

        rig.runtime.releaseBinding(other);
        async.elapse(const Duration(seconds: 1));
        expect(rig.emitted, hasLength(1), reason: 'the dance is over');
      });
    });

    test('a keymap change mid-press cancels the dance', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.tap();
        rig.controller.keymap = _keymap(dance);
        async.elapse(const Duration(seconds: 1));
        expect(rig.emitted, isEmpty, reason: 'cancelled, not resolved');

        // The shared count went with it: the next tap is a first tap.
        rig.tap();
        async.elapse(_term);
        expect(rig.emitted, [const KeyboardAction.character('a')]);
      });
    });

    test('a keymap change mid-hold releases the hold', () {
      fakeAsync((async) {
        final dance = _dance(
          hold: const KeyboardAction.modifier(ModifierType.ctrl),
        );
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.down();
        async.elapse(_term);
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isTrue);
        rig.controller.keymap = _keymap(dance);
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isFalse);

        rig.up();
        async.elapse(const Duration(seconds: 1));
        expect(rig.emitted, isEmpty);
        expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
      });
    });

    test('a tap through tapBinding counts as a tap', () {
      fakeAsync((async) {
        final dance = _dance();
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(dance)),
          dance,
        );
        addTearDown(rig.controller.dispose);

        rig.runtime.tapBinding(dance);
        rig.runtime.tapBinding(dance);
        async.elapse(_term);
        expect(rig.emitted, [const KeyboardAction.character('b')]);
        expect(rig.count(LayeredKeyboardEventType.keyDown), 0);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 0);
      });
    });
  });

  testWidgets('a pending dance shows the next tap as its hint', (tester) async {
    final dance = KeyBinding.behavior(
      const TapDanceBehavior(
        taps: [KeyboardAction.character('a'), KeyboardAction.character('b')],
        tappingTerm: _term,
      ),
      label: 'a',
    );
    await pumpKeymap(tester, _keymap(dance));

    await tester.tap(find.text('a').first);
    await tester.pump();
    expect(find.text('b'), findsOneWidget, reason: 'the next tap is hinted');

    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('b'), findsNothing, reason: 'the dance resolved');
    await tester.pump(const Duration(seconds: 1));
  });
}
