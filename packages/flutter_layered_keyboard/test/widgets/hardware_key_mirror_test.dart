import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _keymap() => Keymap(
  name: 'mirror',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        KeyBinding.character('a'),
        KeyBinding.character('b'),
        const KeyBinding.space(),
        const KeyBinding.enter(),
      ],
    ]),
  ],
);

Keymap _placedKeymap() => Keymap(
  name: 'mirror-placed',
  defaultLayerName: 'base',
  layouts: const [
    KeyboardLayout(
      'board',
      RowNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(KeySlot('b'), 1),
      ]),
      physicalKeys: {
        'a': PhysicalKeyboardKey.keyA,
        'b': PhysicalKeyboardKey.keyB,
      },
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'base',
      layoutId: 'board',
      bindings: {
        'a': KeyBinding.character('x'),
        'b': KeyBinding.character('a'),
      },
    ),
  ],
);

Keymap _shiftKeymap() => Keymap(
  name: 'mirror-shift',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [const KeyBinding.shift(), KeyBinding.character('a')],
    ]),
  ],
);

final class _ThrowingBehavior extends KeyBehavior {
  @override
  KeyBehaviorState createState() => _ThrowingState();
}

final class _ThrowingState extends KeyBehaviorState {
  @override
  void onPress(KeyBehaviorContext context) {
    throw ArgumentError('host boom');
  }

  @override
  void onRelease(KeyBehaviorContext context) {}
}

typedef _KeyCall = ({String keyId, bool isDown});

Future<LayeredKeyboardController> _pumpMirror(
  WidgetTester tester, {
  required List<_KeyCall> calls,
  bool runActions = false,
  bool consumeEvents = false,
  String? Function(HardwareKeyRequest request)? keyIdFor,
  PhysicalKeyLookup lookup = PhysicalKeyLookup.layoutThenBindings,
  Widget? below,
  Keymap? keymap,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap ?? _keymap());
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 400,
          child: HardwareKeyMirror(
            controller: controller,
            runActions: runActions,
            consumeEvents: consumeEvents,
            keyIdFor: keyIdFor,
            lookup: lookup,
            onKey: (event) =>
                calls.add((keyId: event.slotId, isDown: event.isDown)),
            child:
                below ??
                LayeredKeyboard(
                  controller: controller,
                  theme: KeyboardTheme.materialLight,
                  feedback: KeyboardFeedback.none,
                  interaction: KeyboardInteraction.display,
                ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  group('HardwareKeyMirror', () {
    testWidgets('shows a down key pressed and releases it on key up', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});
      expect(calls, [(keyId: 'auto:0:0', isDown: true)]);

      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(calls, [
        (keyId: 'auto:0:0', isDown: true),
        (keyId: 'auto:0:0', isDown: true),
      ]);
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls.last, (keyId: 'auto:0:0', isDown: false));
    });

    testWidgets('a layout physical key wins over a binding guess', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      await _pumpMirror(tester, calls: calls, keymap: _placedKeymap());

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(calls, [(keyId: 'a', isDown: true)]);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(calls.last, (keyId: 'a', isDown: false));
    });

    testWidgets('layoutOnly ignores the binding guesses', (tester) async {
      final calls = <_KeyCall>[];
      await _pumpMirror(
        tester,
        calls: calls,
        keymap: _placedKeymap(),
        lookup: PhysicalKeyLookup.layoutOnly,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
      await tester.pump();
      expect(calls, isEmpty);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(calls, [(keyId: 'a', isDown: true)]);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    });

    testWidgets('without runActions no event is sent', (tester) async {
      final calls = <_KeyCall>[];
      final events = <LayeredKeyboardEvent>[];
      final controller = await _pumpMirror(tester, calls: calls);
      controller.addKeyEventListener(events.add);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
      await tester.pump();

      expect(events, isEmpty);
      expect(controller.pressedBindings.value, isEmpty);
    });

    testWidgets('with runActions the press goes through the normal path', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final events = <LayeredKeyboardEvent>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        runActions: true,
      );
      controller.addKeyEventListener(events.add);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        hasLength(1),
      );
      expect(controller.pressedBindings.value, isNotEmpty);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        hasLength(1),
      );
      expect(controller.pressedBindings.value, isEmpty);
      expect(controller.pressedKeyIds.value, isEmpty);
    });

    testWidgets('unmount releases everything it pressed', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0', 'auto:0:1'});

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      expect(controller.pressedKeyIds.value, isEmpty);
      // Clean-up on unmount does not report presses to the host.
      expect(calls.where((c) => !c.isDown), isEmpty);
    });

    testWidgets('losing focus releases everything it pressed', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await tester.pump();

      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls.last, (keyId: 'auto:0:0', isDown: false));

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
    });

    testWidgets('an event says its slot, layer and key', (tester) async {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);
      final requests = <HardwareKeyRequest>[];
      final events = <HardwareKeyMirrorEvent>[];
      await tester.pumpWidget(
        HardwareKeyMirror(
          controller: controller,
          keyIdFor: (request) {
            requests.add(request);
            return 'auto:0:1';
          },
          onKey: events.add,
          child: const SizedBox.shrink(),
        ),
      );
      final layer = controller.currentLayerName;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyA);
      expect(requests.first.layerName, layer);
      expect(requests.first.keymap, controller.keymap);
      expect(events, hasLength(2));
      for (final event in events) {
        expect(event.slotId, 'auto:0:1');
        expect(event.layerName, layer);
        expect(event.isDown, isTrue);
        expect(event.event?.logicalKey, LogicalKeyboardKey.keyA);
      }
      expect(events.first.isRepeat, isFalse);
      expect(events.last.isRepeat, isTrue);

      // A release because the app lost focus has no key event behind it.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(events.last.isDown, isFalse);
      expect(events.last.event, isNull);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    });

    testWidgets('a custom keyIdFor chooses the slot', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        keyIdFor: (request) =>
            request.event.logicalKey == LogicalKeyboardKey.keyA
            ? 'auto:0:1'
            : null,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:1'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
    });

    for (final consume in [false, true]) {
      testWidgets('consumeEvents $consume is returned as handled', (
        tester,
      ) async {
        var focusedKeys = 0;
        final controller = LayeredKeyboardController(keymap: _keymap());
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => Focus(
              autofocus: true,
              onKeyEvent: (node, event) {
                focusedKeys++;
                return KeyEventResult.ignored;
              },
              child: SizedBox(
                width: 400,
                child: HardwareKeyMirror(
                  controller: controller,
                  consumeEvents: consume,
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final handled = await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
        await tester.pump();

        // Every HardwareKeyboard handler runs (the focused node's
        // handler, which ignored the event, included); what
        // consuming changes is the handled result reported for
        // the event.
        expect(handled, consume);
        expect(focusedKeys, 1);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
      });
    }

    testWidgets('both Shifts share one slot until both are up', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        keymap: _shiftKeymap(),
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {
        'auto:0:0',
      }, reason: 'the right Shift still owns the slot');

      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls, [
        (keyId: 'auto:0:0', isDown: true),
        (keyId: 'auto:0:0', isDown: false),
      ]);
    });

    testWidgets('two physical keys mapped to one slot share its release', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        keyIdFor: (request) =>
            request.event.logicalKey == LogicalKeyboardKey.keyA ||
                request.event.logicalKey == LogicalKeyboardKey.keyB
            ? 'auto:0:0'
            : null,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls, [
        (keyId: 'auto:0:0', isDown: true),
        (keyId: 'auto:0:0', isDown: false),
      ]);
    });

    testWidgets('an unmatched key-up does nothing', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(tester, calls: calls);

      expect(
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA),
        isFalse,
        reason: 'nothing was mirrored, so nothing is consumed',
      );
      await tester.pump();
      expect(calls, isEmpty);

      // A press owned by another source is not the mirror's to release.
      controller.pressKey('auto:0:0');
      await tester.pump();
      expect(controller.pressedBindings.value, isNotEmpty);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedBindings.value, isNotEmpty);
      expect(calls, isEmpty);
      controller.releaseKey('auto:0:0');
    });

    testWidgets('replacing the controller releases what it held', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final first = LayeredKeyboardController(keymap: _shiftKeymap());
      final second = LayeredKeyboardController(keymap: _shiftKeymap());
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      Widget host(LayeredKeyboardController controller) => WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => HardwareKeyMirror(
          controller: controller,
          onKey: (event) =>
              calls.add((keyId: event.slotId, isDown: event.isDown)),
          child: const SizedBox.shrink(),
        ),
      );

      await tester.pumpWidget(host(first));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
      await tester.pump();
      expect(first.pressedKeyIds.value, {'auto:0:0'});

      await tester.pumpWidget(host(second));
      await tester.pumpAndSettle();
      expect(first.pressedKeyIds.value, isEmpty);
      expect(second.pressedKeyIds.value, isEmpty);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
      await tester.pump();
      expect(second.pressedKeyIds.value, isEmpty);
      expect(calls, [(keyId: 'auto:0:0', isDown: true)]);
    });

    testWidgets('losing focus releases a shared slot once', (tester) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        keymap: _shiftKeymap(),
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
      await tester.pump();
      expect(controller.pressedKeyIds.value, {'auto:0:0'});

      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await tester.pump();

      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls, [
        (keyId: 'auto:0:0', isDown: true),
        (keyId: 'auto:0:0', isDown: false),
      ]);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
      await tester.pump();
      expect(controller.pressedKeyIds.value, isEmpty);
      expect(calls, hasLength(2));
    });

    testWidgets('a key id with no key on the layer is recorded, not pressed', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      final controller = await _pumpMirror(
        tester,
        calls: calls,
        runActions: true,
        keyIdFor: (request) =>
            request.event.logicalKey == LogicalKeyboardKey.keyA
            ? 'missing'
            : null,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedBindings.value, isEmpty);
      expect(calls, [(keyId: 'missing', isDown: true)]);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(controller.pressedBindings.value, isEmpty);
      expect(calls, [
        (keyId: 'missing', isDown: true),
        (keyId: 'missing', isDown: false),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an ArgumentError from a host behaviour is not swallowed', (
      tester,
    ) async {
      final calls = <_KeyCall>[];
      await _pumpMirror(
        tester,
        calls: calls,
        runActions: true,
        keymap: Keymap(
          name: 'mirror-throwing',
          defaultLayerName: 'base',
          layers: [
            KeyboardLayer.rows('base', [
              [KeyBinding.behavior(_ThrowingBehavior(), label: 'a')],
            ]),
          ],
        ),
      );

      Object? caught;
      try {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      } catch (error) {
        caught = error;
      }
      final reported = tester.takeException();
      expect(
        caught ?? reported,
        isArgumentError,
        reason: 'the host behaviour error reaches the caller',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets(
      'disposing while a key is held defers controller release post-frame',
      (tester) async {
        final controller = LayeredKeyboardController(keymap: _keymap());
        addTearDown(controller.dispose);
        var showMirror = true;
        late StateSetter setHostState;
        var listenerRebuilds = 0;

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return ValueListenableBuilder<Set<String>>(
                  valueListenable: controller.pressedKeyIds,
                  builder: (context, pressed, _) {
                    if (!showMirror) return const SizedBox.shrink();
                    return HardwareKeyMirror(
                      controller: controller,
                      child: const SizedBox(width: 200, height: 100),
                    );
                  },
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        void listener() {
          listenerRebuilds++;
          setHostState(() {});
        }

        controller.pressedKeyIds.addListener(listener);
        addTearDown(() => controller.pressedKeyIds.removeListener(listener));

        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
        expect(controller.pressedKeyIds.value, {'auto:0:0'});

        setHostState(() => showMirror = false);
        await tester.pump();
        // Released post-frame without throwing during tree teardown.
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(controller.pressedKeyIds.value, isEmpty);
        expect(listenerRebuilds, greaterThan(0));

        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
      },
    );
  });
}
