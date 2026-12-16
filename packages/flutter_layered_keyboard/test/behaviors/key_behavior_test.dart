import 'package:fake_async/fake_async.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';
import '../widgets/sensor_harness.dart';

/// A behaviour that taps [action] on press and finishes.
final class _TapOnceBehavior extends KeyBehavior {
  const _TapOnceBehavior(this.action);

  final KeyboardAction action;

  @override
  KeyBehaviorState createState() => _TapOnceState(action);
}

final class _TapOnceState extends KeyBehaviorState {
  _TapOnceState(this.action);

  final KeyboardAction action;

  @override
  void onPress(KeyBehaviorContext context) {
    context.tap(action);
    context.finish();
  }

  @override
  void onRelease(KeyBehaviorContext context) {}
}

/// A host behaviour that lists the action it emits for validation.
final class _WrappingBehavior extends KeyBehavior {
  const _WrappingBehavior(this.action);

  final KeyboardAction action;

  @override
  Iterable<KeyboardAction> get emittedActions => [action];

  @override
  KeyBehaviorState createState() => _TapOnceState(action);
}

/// A behaviour that logs its callbacks and finishes on release.
final class _LogBehavior extends KeyBehavior {
  _LogBehavior(this.log, {this.onPressAction});

  final List<String> log;
  final void Function(KeyBehaviorContext context)? onPressAction;

  @override
  KeyBehaviorState createState() => _LogState(this);
}

final class _LogState extends KeyBehaviorState {
  _LogState(this._behavior);

  final _LogBehavior _behavior;

  @override
  void onPress(KeyBehaviorContext context) {
    _behavior.log.add('press');
    _behavior.onPressAction?.call(context);
  }

  @override
  void onRelease(KeyBehaviorContext context) {
    _behavior.log.add('release');
    context.finish();
  }

  @override
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {
    _behavior.log.add('other:${other.label}');
  }

  @override
  void onTimer(KeyBehaviorContext context, Object timerId) {
    _behavior.log.add('timer:$timerId');
  }

  @override
  void onCancel(KeyBehaviorContext context) {
    _behavior.log.add('cancel');
  }
}

Keymap _keymap(List<KeyBinding> keys) => Keymap(
  name: 'behaviors',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [keys]),
  ],
);

class _Rig {
  _Rig(this.controller) : runtime = KeyboardRuntime.of(controller) {
    controller.addKeyEventListener(events.add);
  }

  final LayeredKeyboardController controller;
  final KeyboardRuntime runtime;
  final List<LayeredKeyboardEvent> events = [];

  List<LayeredKeyboardEvent> tapsOf(KeyBinding binding) => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyTap &&
          identical(event.binding, binding))
        event,
  ];

  int count(LayeredKeyboardEventType type) =>
      events.where((event) => event.type == type).length;
}

void main() {
  group('KeyBehaviorContext', () {
    test('a press and release trio runs onPress then onRelease once', () {
      final log = <String>[];
      final binding = KeyBinding.behavior(_LogBehavior(log), label: 'b');
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.pressBinding(binding);
      rig.runtime.tapBinding(binding);
      rig.runtime.releaseBinding(binding);

      expect(log, ['press', 'release']);
      expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
      expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
    });

    test('the context reads the keyboard', () {
      final seen = <String>[];
      late final KeyBinding binding;
      binding = KeyBinding.behavior(
        _LogBehavior(
          <String>[],
          onPressAction: (context) {
            seen.add(context.currentLayerName);
            seen.add('${context.isShifted}');
            seen.add('${context.isCapsLocked}');
            seen.add('${context.isPrivate}');
            seen.add('${context.tappingTerm.inMilliseconds}');
            seen.add('same:${identical(context.binding, binding)}');
          },
        ),
        label: 'b',
      );
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.pressBinding(binding);
      rig.runtime.releaseBinding(binding);

      expect(seen, ['default', 'false', 'false', 'false', '200', 'same:true']);
    });

    test('finish releases a leaked press and asserts in debug', () {
      final binding = KeyBinding.behavior(
        _LogBehavior(
          <String>[],
          onPressAction: (context) =>
              context.press(const KeyboardAction.modifier(ModifierType.ctrl)),
        ),
        label: 'b',
      );
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.pressBinding(binding);
      expect(rig.controller.isModifierActive(ModifierType.ctrl), isTrue);
      expect(
        () => rig.runtime.releaseBinding(binding),
        throwsA(isA<AssertionError>()),
      );
      expect(
        rig.controller.isModifierActive(ModifierType.ctrl),
        isFalse,
        reason: 'the leaked press was released before the assert',
      );
    });

    test('a matched press and release finishes cleanly', () {
      final binding = KeyBinding.behavior(
        _LogBehavior(
          <String>[],
          onPressAction: (context) {
            context.press(const KeyboardAction.modifier(ModifierType.ctrl));
            context.release(const KeyboardAction.modifier(ModifierType.ctrl));
          },
        ),
        label: 'b',
      );
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.pressBinding(binding);
      expect(rig.controller.isModifierActive(ModifierType.ctrl), isFalse);
      rig.runtime.releaseBinding(binding);
    });

    test('timers stop on finish and on cancel', () {
      fakeAsync((async) {
        final log = <String>[];
        final binding = KeyBinding.behavior(
          _LogBehavior(
            log,
            onPressAction: (context) =>
                context.startTimer('t', const Duration(milliseconds: 100)),
          ),
          label: 'b',
        );
        final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
        addTearDown(rig.controller.dispose);

        rig.runtime.pressBinding(binding);
        rig.runtime.releaseBinding(binding);
        async.elapse(const Duration(seconds: 1));
        expect(log, ['press', 'release'], reason: 'the timer stopped');

        rig.runtime.pressBinding(binding);
        rig.controller.keymap = _keymap([binding]);
        async.elapse(const Duration(seconds: 1));
        expect(log, contains('cancel'));
        expect(log, isNot(contains('timer:t')));
        rig.runtime.releaseBinding(binding);
      });
    });

    test('sharedState is per slot and cleared by a keymap change', () {
      final behavior = _CountingBehavior();
      final first = KeyBinding.behavior(behavior, label: '1');
      final second = KeyBinding.behavior(behavior, label: '2');
      final rig = _Rig(
        LayeredKeyboardController(keymap: _keymap([first, second])),
      );
      addTearDown(rig.controller.dispose);

      rig.runtime.tapBinding(first);
      rig.runtime.tapBinding(first);
      rig.runtime.tapBinding(second);
      expect(
        rig.events
            .where((event) => event.type == LayeredKeyboardEventType.keyTap)
            .map((event) => event.effectiveAction)
            .whereType<NamedCustomAction>()
            .map((action) => action.id),
        ['n1', 'n2', 'n1'],
      );

      rig.controller.keymap = _keymap([first, second]);
      rig.runtime.tapBinding(first);
      expect(
        rig.events.last.effectiveAction,
        isA<NamedCustomAction>().having((a) => a.id, 'id', 'n1'),
      );
    });

    test('resetShared clears what presses counted', () {
      final behavior = _ResetBehavior();
      final binding = KeyBinding.behavior(behavior, label: 'b');
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.tapBinding(binding);
      rig.runtime.tapBinding(binding);
      rig.runtime.tapBinding(binding);
      expect(
        rig.events
            .where((event) => event.type == LayeredKeyboardEventType.keyTap)
            .map((event) => event.effectiveAction)
            .whereType<NamedCustomAction>()
            .map((action) => action.id),
        ['set', 'was-1', 'set'],
      );
    });

    test('emitting a behaviour action is rejected', () {
      final binding = KeyBinding.behavior(
        _LogBehavior(
          <String>[],
          onPressAction: (context) => context.tap(
            const KeyboardAction.behavior(
              _TapOnceBehavior(KeyboardAction.character('z')),
            ),
          ),
        ),
        label: 'b',
      );
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      expect(
        () => rig.runtime.pressBinding(binding),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('may not emit a behaviour action'),
          ),
        ),
      );
    });
  });

  group('BehaviourAction routes', () {
    test('an alternate runs the behaviour with the owner as its binding', () {
      final alternate = const KeyAlternate(
        action: KeyboardAction.behavior(
          _TapOnceBehavior(KeyboardAction.character('z')),
        ),
      );
      final owner = KeyBinding.character('o', alternates: [alternate]);
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([owner])));
      addTearDown(rig.controller.dispose);

      rig.runtime.tapBinding(owner, alternate: alternate);

      final taps = rig.tapsOf(owner);
      expect(taps, hasLength(1));
      expect(taps.single.effectiveAction, const KeyboardAction.character('z'));
      expect(taps.single.isActivation, isTrue);
    });

    test('a sensor-style tapBindingForOutput runs it', () {
      final binding = KeyBinding.behavior(
        const _TapOnceBehavior(KeyboardAction.character('r')),
        label: 'r',
      );
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.tapBindingForOutput(binding);

      expect(rig.tapsOf(binding), hasLength(1));
      expect(
        rig.tapsOf(binding).single.effectiveAction,
        const KeyboardAction.character('r'),
      );
    });

    testWidgets('a toolbar item runs it', (tester) async {
      final binding = KeyBinding.character('x');
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: rig.controller,
          theme: KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
          toolbar: const KeyboardToolbar(
            items: [
              KeyboardToolbarItem(
                semanticLabel: 'Morph',
                label: 'M',
                action: KeyboardAction.behavior(
                  ModMorphBehavior(
                    normal: KeyboardAction.character('/'),
                    morphed: KeyboardAction.character('?'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.text('M'));
      await tester.pump();

      final taps = rig.tapsOf(rig.events.last.binding);
      expect(taps, isNotEmpty);
      expect(taps.last.effectiveAction, const KeyboardAction.character('/'));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a sensor press key runs it', (tester) async {
      const layout = KeyboardLayout(
        'sensors',
        RowNode([LayoutChild.flex(SensorSlot('pad'), 1)]),
      );
      final harness = await pumpSensorKeyboard(
        tester,
        layout: layout,
        controls: const {
          'pad': Control(
            DPadSensor(pressKeyId: 'press'),
            DirectionBinding.arrows(),
            KeyboardAction.behavior(
              _TapOnceBehavior(KeyboardAction.character('s')),
            ),
          ),
        },
      );
      addTearDown(harness.controller.dispose);

      final gesture = await tester.startGesture(sensorCenter(tester, 'pad'));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.character('s'),
      ]);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a screen reader tap runs press then release', (tester) async {
      final handle = tester.ensureSemantics();
      final log = <String>[];
      final binding = KeyBinding.behavior(
        _LogBehavior(log),
        label: 'b',
        semanticLabel: 'Behaviour key',
      );
      await pumpKeymap(tester, _keymap([binding]));

      tester.semantics.tap(find.semantics.byLabel('Behaviour key'));
      await tester.pump();

      expect(log, ['press', 'release']);
      handle.dispose();
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('deferOtherKey holds the other key until finish', (
      tester,
    ) async {
      final binding = KeyBinding.behavior(_DeferBehavior(), label: 'B');
      final harness = await pumpKeymap(
        tester,
        _keymap([binding, KeyBinding.character('x')]),
      );

      final first = await tester.startGesture(tester.getCenter(find.text('B')));
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('x')),
      );
      await tester.pump();
      expect(
        harness.count(LayeredKeyboardEventType.keyDown),
        1,
        reason: 'the other key is held back',
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(harness.count(LayeredKeyboardEventType.keyDown), 2);

      await second.up();
      await first.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('validation', () {
    test('a behaviour in a macro is rejected', () {
      final keymap = _keymap([
        KeyBinding.macroSequence(const [
          KeyboardAction.character('a'),
          KeyboardAction.behavior(
            _TapOnceBehavior(KeyboardAction.character('z')),
          ),
        ], label: 'm'),
      ]);
      expect(
        () => keymap.validate(),
        throwsA(
          isA<ArgumentError>().having(
            (error) => '${error.message}',
            'message',
            contains('may not appear inside a macro'),
          ),
        ),
      );
    });

    test('a behaviour in a hold-tap is rejected', () {
      final keymap = _keymap([
        KeyBinding.holdTap(
          label: 'h',
          tap: const KeyboardAction.behavior(
            _TapOnceBehavior(KeyboardAction.character('z')),
          ),
          hold: const KeyboardAction.character('y'),
        ),
      ]);
      expect(
        () => keymap.validate(),
        throwsA(
          isA<ArgumentError>().having(
            (error) => '${error.message}',
            'message',
            contains('may not appear inside a macro, a hold-tap'),
          ),
        ),
      );
    });

    test('a behaviour in a tap-dance tap is rejected', () {
      final keymap = _keymap([
        KeyBinding.behavior(
          const TapDanceBehavior(
            taps: [
              KeyboardAction.behavior(
                _TapOnceBehavior(KeyboardAction.character('z')),
              ),
            ],
          ),
          label: 'td',
        ),
      ]);
      expect(() => keymap.validate(), throwsArgumentError);
    });

    test('a host behaviour\'s emitted actions are validated too', () {
      final keymap = _keymap([
        KeyBinding.behavior(
          const _WrappingBehavior(
            KeyboardAction.behavior(
              _TapOnceBehavior(KeyboardAction.character('z')),
            ),
          ),
          label: 'w',
        ),
      ]);
      expect(() => keymap.validate(), throwsArgumentError);
    });

    test('a top-level behaviour is accepted everywhere actions are', () {
      final keymap = _keymap([
        KeyBinding.behavior(
          const _TapOnceBehavior(KeyboardAction.character('z')),
          label: 'b',
          alternates: const [
            KeyAlternate(
              action: KeyboardAction.behavior(
                _TapOnceBehavior(KeyboardAction.character('y')),
              ),
            ),
          ],
        ),
      ]);
      keymap.validate();
    });
  });

  group('KeyBinding.data', () {
    test('it is part of equality, hashing and copyWith', () {
      final first = KeyBinding.character('a', data: 'meta');
      final same = KeyBinding.character('a', data: 'meta');
      final other = KeyBinding.character('a', data: 'other');
      final none = KeyBinding.character('a');

      expect(first, same);
      expect(first.hashCode, same.hashCode);
      expect(first, isNot(other));
      expect(first, isNot(none));
      expect(first.copyWith(), first);
      expect(first.copyWith(data: 'other'), other);
      expect(none.data, isNull);
    });

    test('every factory takes it', () {
      expect(const KeyBinding.transparent(data: 1).data, 1);
      expect(const KeyBinding.noop(data: 2).data, 2);
      expect(const KeyBinding.shift(data: 3).data, 3);
      expect(const KeyBinding.backspace(data: 4).data, 4);
      expect(const KeyBinding.enter(data: 5).data, 5);
      expect(const KeyBinding.space(data: 6).data, 6);
      expect(KeyBinding.character('a', data: 7).data, 7);
      expect(KeyBinding.layerTo('x', data: 8).data, 8);
      expect(KeyBinding.layerMomentary('x', data: 9).data, 9);
      expect(KeyBinding.layerToggle('x', data: 10).data, 10);
      expect(KeyBinding.layerSticky('x', data: 11).data, 11);
      expect(
        KeyBinding.holdTap(
          tap: const KeyboardAction.character('a'),
          hold: const KeyboardAction.character('b'),
          data: 12,
        ).data,
        12,
      );
      expect(
        KeyBinding.behavior(
          const _TapOnceBehavior(KeyboardAction.character('a')),
          data: 13,
        ).data,
        13,
      );
      expect(KeyBinding.modifier(ModifierType.ctrl, data: 14).data, 14);
      expect(KeyBinding.macro('hi', data: 15).data, 15);
      expect(KeyBinding.macroSequence(const [], label: 'm', data: 16).data, 16);
    });

    test('events carry it to listeners', () {
      final binding = KeyBinding.character('a', data: 'meta');
      final rig = _Rig(LayeredKeyboardController(keymap: _keymap([binding])));
      addTearDown(rig.controller.dispose);

      rig.runtime.tapBinding(binding);

      expect(rig.events.single.binding.data, 'meta');
    });
  });
}

/// Taps a custom action named by the shared count.
final class _CountingBehavior extends KeyBehavior {
  @override
  KeyBehaviorState createState() => _CountingState();
}

final class _CountingState extends KeyBehaviorState {
  @override
  void onPress(KeyBehaviorContext context) {
    final count = ((context.sharedState['n'] as int?) ?? 0) + 1;
    context.sharedState['n'] = count;
    context.tap(KeyboardAction.custom('n$count'));
    context.finish();
  }

  @override
  void onRelease(KeyBehaviorContext context) {}
}

/// Names whether a count was there, then clears it.
final class _ResetBehavior extends KeyBehavior {
  @override
  KeyBehaviorState createState() => _ResetState();
}

final class _ResetState extends KeyBehaviorState {
  @override
  void onPress(KeyBehaviorContext context) {
    final was = (context.sharedState['n'] as int?) ?? 0;
    if (was == 0) {
      context.sharedState['n'] = 1;
      context.tap(const KeyboardAction.custom('set'));
    } else {
      context.resetShared();
      context.tap(KeyboardAction.custom('was-$was'));
    }
    context.finish();
  }

  @override
  void onRelease(KeyBehaviorContext context) {}
}

/// Defers the interrupting key for a timer's length.
final class _DeferBehavior extends KeyBehavior {
  @override
  KeyBehaviorState createState() => _DeferState();
}

final class _DeferState extends KeyBehaviorState {
  @override
  void onPress(KeyBehaviorContext context) {}

  @override
  void onRelease(KeyBehaviorContext context) {
    context.finish();
  }

  @override
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {
    context.deferOtherKey();
    context.startTimer('defer', const Duration(milliseconds: 300));
  }

  @override
  void onTimer(KeyBehaviorContext context, Object timerId) {
    context.finish();
  }
}
