import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _a = KeyDefinition(action: KeyboardAction.character('a'), label: 'a');
const _b = KeyDefinition(action: KeyboardAction.character('b'), label: 'b');
const _c = KeyDefinition(action: KeyboardAction.character('c'), label: 'c');
const _d = KeyDefinition(action: KeyboardAction.character('d'), label: 'd');
const _at = KeyDefinition(action: KeyboardAction.character('@'), label: '@');

KeyboardKeymap _layers(
  List<List<KeyDefinition>> first,
  List<List<KeyDefinition>> second,
) => KeyboardKeymap(
  name: 'two',
  defaultLayerName: 'first',
  layers: {
    'first': KeyboardLayer(name: 'first', rows: first),
    'second': KeyboardLayer(name: 'second', rows: second),
  },
);

/// Events of [type] emitted for [key], by identity of the binding.
List<LayeredKeyboardEvent> _eventsFor(
  KeyboardHarness harness,
  LayeredKeyboardEventType type,
  KeyDefinition key,
) => harness.events
    .where((event) => event.type == type && identical(event.key, key))
    .toList();

/// Asserts that [key] produced exactly one down and one up, and no tap.
void _expectOneRelease(
  KeyboardHarness harness,
  KeyDefinition key, {
  bool tap = false,
}) {
  expect(
    _eventsFor(harness, LayeredKeyboardEventType.keyDown, key),
    hasLength(1),
    reason: 'exactly one keyDown for ${key.label}',
  );
  expect(
    _eventsFor(harness, LayeredKeyboardEventType.keyUp, key),
    hasLength(1),
    reason: 'exactly one keyUp for ${key.label}',
  );
  expect(
    _eventsFor(harness, LayeredKeyboardEventType.keyTap, key),
    tap ? hasLength(1) : isEmpty,
    reason: '${tap ? 'one' : 'no'} keyTap for ${key.label}',
  );
}

void main() {
  group('layer change mid-press', () {
    testWidgets('releases the pressed binding, never the replacement key', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        _layers(
          [
            [_a],
          ],
          [
            [_at],
          ],
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('second');
      await tester.pumpAndSettle();
      expect(find.text('@'), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a);
      expect(
        harness.events.where((event) => identical(event.key, _at)),
        isEmpty,
        reason: 'the key that replaced it must see no event',
      );
    });

    testWidgets('switching back before release still names the original', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        _layers(
          [
            [_a],
          ],
          [
            [_at],
          ],
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('second');
      await tester.pumpAndSettle();
      harness.controller.switchLayer('first');
      await tester.pumpAndSettle();

      await gesture.up();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a);
      expect(
        harness.events.where((event) => identical(event.key, _at)),
        isEmpty,
      );
    });
  });

  group('keymap swap mid-press', () {
    testWidgets('releases the old binding under the new keymap', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        keymapOf([
          [_a],
        ]),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.keymap = keymapOf([
        [_b],
      ]);
      await tester.pumpAndSettle();
      expect(find.text('b'), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a);
      expect(
        harness.events.where((event) => identical(event.key, _b)),
        isEmpty,
      );
    });
  });

  group('key removed mid-press', () {
    KeyboardKeymap shrinking() => const KeyboardKeymap(
      name: 'shrinking',
      defaultLayerName: 'tall',
      layers: {
        'tall': KeyboardLayer(
          name: 'tall',
          rows: [
            [KeyDefinition(action: KeyboardAction.backspace(), label: 'del')],
          ],
        ),
        'short': KeyboardLayer(
          name: 'short',
          rows: [
            [KeyDefinition(action: KeyboardAction.noop(), label: 'gone')],
          ],
        ),
      },
    );

    testWidgets('stops repeat and tap, but still releases exactly once', (
      tester,
    ) async {
      final harness = await pumpKeymap(tester, shrinking());
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('del')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(harness.count(LayeredKeyboardEventType.keyRepeat), greaterThan(0));

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();
      final repeats = harness.count(LayeredKeyboardEventType.keyRepeat);

      await tester.pump(const Duration(seconds: 1));
      expect(
        harness.count(LayeredKeyboardEventType.keyRepeat),
        repeats,
        reason: 'a press without a key repeats no more',
      );
      expect(
        harness.count(LayeredKeyboardEventType.keyUp),
        0,
        reason: 'removal keeps the press until the pointer lifts',
      );

      await gesture.up();
      await tester.pumpAndSettle();

      final backspace = harness.events
          .firstWhere((event) => event.type == LayeredKeyboardEventType.keyDown)
          .key;
      _expectOneRelease(harness, backspace);
    });

    testWidgets('removes the alternate popup with the key', (tester) async {
      final withAlternates = const KeyDefinition(
        action: KeyboardAction.character('e'),
        label: 'e',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
          KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
        ],
      );
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'popup',
          defaultLayerName: 'tall',
          layers: {
            'tall': KeyboardLayer(
              name: 'tall',
              rows: [
                [withAlternates],
              ],
            ),
            'short': const KeyboardLayer(
              name: 'short',
              rows: [
                [KeyDefinition(action: KeyboardAction.noop(), label: 'gone')],
              ],
            ),
          },
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(LayeredKeyboardWidgetKeys.alternateCell(0)),
        findsOneWidget,
      );

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();
      expect(
        find.byKey(LayeredKeyboardWidgetKeys.alternateCell(0)),
        findsNothing,
        reason: 'the popup belongs to the press that lost its key',
      );
      expect(
        harness.count(LayeredKeyboardEventType.keyUp),
        0,
        reason: 'the popup is gone but the press is not released yet',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      _expectOneRelease(harness, withAlternates);
    });

    testWidgets('a plain key keeps its press until the pointer lifts', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        const KeyboardKeymap(
          name: 'plain',
          defaultLayerName: 'tall',
          layers: {
            'tall': KeyboardLayer(
              name: 'tall',
              rows: [
                [_a],
              ],
            ),
            'short': KeyboardLayer(
              name: 'short',
              rows: [
                [_b],
              ],
            ),
          },
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyUp), 0);

      await gesture.up();
      await tester.pumpAndSettle();
      _expectOneRelease(harness, _a);
      expect(
        harness.events.where((event) => identical(event.key, _b)),
        isEmpty,
      );
    });

    testWidgets('a held hold-tap modifier stays held until the lift', (
      tester,
    ) async {
      final holdCtrl = KeyDefinition.holdTap(
        label: 'tab',
        tap: const KeyboardAction.tab(),
        hold: const KeyboardAction.modifier(ModifierType.ctrl),
      );
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'hold-tap',
          defaultLayerName: 'tall',
          layers: {
            'tall': KeyboardLayer(
              name: 'tall',
              rows: [
                [holdCtrl],
              ],
            ),
            'short': const KeyboardLayer(
              name: 'short',
              rows: [
                [_b],
              ],
            ),
          },
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('tab')),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(harness.controller.isModifierActive(ModifierType.ctrl), isTrue);

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();
      expect(
        harness.controller.isModifierActive(ModifierType.ctrl),
        isTrue,
        reason: 'the modifier belongs to the pointer, not the key widget',
      );
      expect(harness.count(LayeredKeyboardEventType.keyUp), 0);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.controller.isModifierActive(ModifierType.ctrl), isFalse);
      _expectOneRelease(harness, holdCtrl);
    });

    testWidgets('a held momentary layer stays held until the lift', (
      tester,
    ) async {
      final momentary = KeyDefinition.layerMomentary('symbols', label: '?123');
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'momentary',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [_a],
                [momentary],
              ],
            ),
            // Only one row: the held key is unmounted on the switch.
            'symbols': const KeyboardLayer(
              name: 'symbols',
              rows: [
                [_b],
              ],
            ),
          },
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('?123')),
      );
      await tester.pumpAndSettle();
      expect(harness.controller.currentLayerName, 'symbols');
      expect(harness.controller.heldMomentaryKeys, hasLength(1));

      harness.controller.switchLayer('default');
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyUp), 0);
      expect(harness.controller.heldMomentaryKeys, hasLength(1));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.controller.heldMomentaryKeys, isEmpty);
      _expectOneRelease(harness, momentary);
    });
  });

  group('geometry change under a held pointer', () {
    testWidgets('a relayout never turns the press into a drag-off', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a, _b, _c, _d],
        ]),
      );
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);

      Future<void> pumpWidth(double width) async {
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => Overlay.wrap(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: width,
                  child: LayeredKeyboard(
                    controller: controller,
                    feedback: KeyboardFeedback.none,
                    showPressPopups: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpWidth(400);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      // The same key gets narrower and moves right, away from the finger.
      await pumpWidth(200);
      await gesture.moveBy(const Offset(1, 0));
      await tester.pump();

      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        hasLength(1),
        reason: 'the binding keeps the geometry it was pressed with',
      );
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });
  });

  group('two overlapping pointers', () {
    testWidgets('each binding releases once, in either order', (tester) async {
      final harness = await pumpRows(tester, const [
        [_a, _b],
      ]);
      final first = await tester.startGesture(tester.getCenter(find.text('a')));
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('b')),
      );
      await tester.pump();

      await first.up();
      await tester.pump();
      await second.up();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a, tap: true);
      _expectOneRelease(harness, _b, tap: true);
      expect(
        harness.events.where(
          (event) => event.type == LayeredKeyboardEventType.keyUp,
        ),
        hasLength(2),
      );
    });

    testWidgets('removing one key leaves the other pointer alone', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        const KeyboardKeymap(
          name: 'two',
          defaultLayerName: 'tall',
          layers: {
            'tall': KeyboardLayer(
              name: 'tall',
              rows: [
                [_a, _b],
              ],
            ),
            'short': KeyboardLayer(
              name: 'short',
              rows: [
                [_a, KeyDefinition(action: KeyboardAction.noop(), label: 'x')],
              ],
            ),
          },
        ),
      );
      final first = await tester.startGesture(tester.getCenter(find.text('a')));
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('b')),
      );
      await tester.pump();

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();

      await second.up();
      await tester.pump();
      await first.up();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a, tap: true);
      _expectOneRelease(harness, _b);
    });
  });

  group('pointer cancel', () {
    testWidgets('cancels without a tap and releases once', (tester) async {
      final harness = await pumpRows(tester, const [
        [_a],
      ]);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      await gesture.cancel();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a);
    });

    testWidgets('cancels after a layer change without retargeting', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        _layers(
          [
            [_a],
          ],
          [
            [_at],
          ],
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('second');
      await tester.pumpAndSettle();
      await gesture.cancel();
      await tester.pumpAndSettle();

      _expectOneRelease(harness, _a);
      expect(
        harness.events.where((event) => identical(event.key, _at)),
        isEmpty,
      );
    });
  });

  group('whole keyboard disposed mid-press', () {
    testWidgets('releases the binding once and ignores the later pointer up', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          feedback: KeyboardFeedback.none,
          showPressPopups: false,
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
        reason: 'the pointer up after disposal adds nothing',
      );
    });

    testWidgets('releases two held pointers once each', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a, _b],
        ]),
      );
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          feedback: KeyboardFeedback.none,
          showPressPopups: false,
        ),
      );

      final first = await tester.startGesture(tester.getCenter(find.text('a')));
      await tester.pump();
      final second = await tester.startGesture(
        tester.getCenter(find.text('b')),
      );
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      for (final key in [_a, _b]) {
        expect(
          events.where(
            (event) =>
                event.type == LayeredKeyboardEventType.keyUp &&
                identical(event.key, key),
          ),
          hasLength(1),
          reason: 'one release for ${key.label}',
        );
      }
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
      );

      await first.up();
      await second.up();
      await tester.pumpAndSettle();
      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
        hasLength(2),
      );
    });
  });
}
