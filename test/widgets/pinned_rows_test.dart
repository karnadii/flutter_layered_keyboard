import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _row0 = [
  KeyBinding(action: KeyboardAction.character('q'), label: 'q'),
  KeyBinding(action: KeyboardAction.character('w'), label: 'w'),
];
const _row1 = [
  KeyBinding(action: KeyboardAction.space(), label: 'space'),
  KeyBinding(action: KeyboardAction.backspace(), label: 'del'),
];
const _row2 = [
  KeyBinding(action: KeyboardAction.character('e'), label: 'e'),
  KeyBinding(action: KeyboardAction.character('r'), label: 'r'),
];
const _pin = KeyBinding(action: KeyboardAction.enter(), label: 'pin');

KeyboardKeymap _pinnedKeymap({
  int pinnedRowCount = 1,
  List<List<KeyBinding>> grid = const [_row0, _row1, _row2],
  KeyBinding pinned = _pin,
}) => KeyboardKeymap(
  name: 'pinned',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer.rows('default', [
      ...grid,
      [pinned],
    ], pinnedRowCount: pinnedRowCount),
  },
);

/// The key widget showing [label].
Finder _key(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(LayeredKeyboardKey),
);

/// The vertical scroll position of the key grid.
ScrollPosition _scrollPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

/// Pumps [keymap] at [width] and [height], with the harness recording events.
Future<KeyboardHarness> _pump(
  WidgetTester tester,
  KeyboardKeymap keymap, {
  double width = 400,
  double height = 150,
  double? bodyUnits,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      feedback: KeyboardFeedback.none,
      height: height,
      bodyUnits: bodyUnits,
    ),
    width: width,
  );
  return KeyboardHarness(controller);
}

/// Starts a drag on the key [label] and moves it by [dy] in two steps, the
/// way a real drag crosses the gesture slop and then scrolls.
Future<TestGesture> _startScrollDrag(
  WidgetTester tester,
  String label, {
  double dy = -60,
  int pointer = 31,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(_key(label)),
    pointer: pointer,
  );
  await gesture.moveBy(Offset(0, dy / 2));
  await tester.pump();
  await gesture.moveBy(Offset(0, dy / 2));
  await tester.pump();
  return gesture;
}

Future<void> _scroll(
  WidgetTester tester,
  String label, {
  double dy = -60,
}) async {
  final gesture = await _startScrollDrag(tester, label, dy: dy);
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  group('pinned rows', () {
    testWidgets('a pinned row stays put while the grid scrolls', (
      tester,
    ) async {
      await _pump(tester, _pinnedKeymap());
      final gridKey = _key('q');
      final pinKey = _key('pin');
      final gridBefore = tester.getRect(gridKey);
      final pinBefore = tester.getRect(pinKey);
      expect(
        _scrollPosition(tester).maxScrollExtent,
        greaterThan(0),
        reason: 'the grid is taller than its viewport',
      );

      await _scroll(tester, 'q');

      expect(tester.getRect(gridKey).top, lessThan(gridBefore.top - 10));
      expect(
        tester.getRect(pinKey),
        pinBefore,
        reason: 'the pinned row does not move with the grid',
      );
    });

    testWidgets('a drag that scrolls does not type the key', (tester) async {
      final harness = await _pump(tester, _pinnedKeymap());

      await _scroll(tester, 'w');

      expect(
        harness.events.where(
          (event) => event.type == LayeredKeyboardEventType.keyTap,
        ),
        isEmpty,
      );
      expect(harness.controller.pressedKeys.value, isEmpty);
    });

    testWidgets('a scrolling drag stops the key repeat', (tester) async {
      final harness = await _pump(tester, _pinnedKeymap());
      final gesture = await _startScrollDrag(tester, 'del', dy: -30);

      await tester.pump(const Duration(seconds: 2));

      expect(
        harness.count(LayeredKeyboardEventType.keyRepeat),
        0,
        reason: 'a drag that scrolls is not a held key',
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a scrolling drag stops the spacebar trackpad', (tester) async {
      final harness = await _pump(tester, _pinnedKeymap());
      final gesture = await _startScrollDrag(tester, 'space', dy: -30);

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();

      expect(
        harness.events.where(
          (event) =>
              event.effectiveAction is ArrowLeftAction ||
              event.effectiveAction is ArrowRightAction,
        ),
        isEmpty,
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a tap after scrolling hits the key where it is now', (
      tester,
    ) async {
      final harness = await _pump(tester, _pinnedKeymap());
      await _scroll(tester, 'q', dy: -40);
      harness.events.clear();

      await tester.tap(_key('w'));
      await tester.pumpAndSettle();

      expect(
        harness.events
            .singleWhere(
              (event) => event.type == LayeredKeyboardEventType.keyTap,
            )
            .character,
        'w',
      );
    });

    testWidgets('a long press after scrolling opens the popup above the key', (
      tester,
    ) async {
      const withAlternates = KeyBinding(
        action: KeyboardAction.character('e'),
        label: 'e',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
          KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
        ],
      );
      await _pump(
        tester,
        _pinnedKeymap(
          grid: [
            _row0,
            _row1,
            [withAlternates, _row2[1]],
          ],
        ),
        height: 200,
      );
      await _scroll(tester, 'q', dy: -40);

      final keyRect = tester.getRect(_key('e'));
      final gesture = await tester.startGesture(
        tester.getCenter(_key('e')),
        pointer: 41,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      final cell = tester.getRect(
        find.byKey(LayeredKeyboardWidgetKeys.alternateCell(0)),
      );
      expect(
        cell.bottom,
        lessThanOrEqualTo(keyRect.top),
        reason: 'the popup is placed above the key at its scrolled position',
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a press preview after scrolling sits above the key', (
      tester,
    ) async {
      await _pump(tester, _pinnedKeymap(), height: 200);
      await _scroll(tester, 'q', dy: -40);

      final keyRect = tester.getRect(_key('e'));
      final gesture = await tester.startGesture(
        tester.getCenter(_key('e')),
        pointer: 42,
      );
      await tester.pump(const Duration(milliseconds: 50));

      final popup = tester.getRect(
        find.byKey(LayeredKeyboardWidgetKeys.pressPopup),
      );
      expect(
        popup.bottom,
        lessThanOrEqualTo(keyRect.top),
        reason: 'the preview is placed above the key at its scrolled position',
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('each layer pins its own rows, or none', (tester) async {
      final keymap = KeyboardKeymap(
        name: 'two',
        defaultLayerName: 'one',
        layers: {
          'one': KeyboardLayer.rows('one', const [
            _row0,
            _row1,
            _row2,
            [_pin],
          ], pinnedRowCount: 1),
          'two': KeyboardLayer.rows('two', const [
            _row0,
            _row1,
            _row2,
            [_pin],
          ]),
        },
      );
      final harness = await _pump(tester, keymap);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      final pinned = tester.getRect(_key('pin'));

      harness.controller.switchLayer('two');
      await tester.pumpAndSettle();

      expect(
        find.byType(SingleChildScrollView),
        findsNothing,
        reason: 'a layer without pinned rows keeps the old rendering',
      );
      expect(tester.getRect(_key('pin')), isNot(pinned));
    });

    testWidgets('a press across a layer change releases once', (tester) async {
      final keymap = KeyboardKeymap(
        name: 'two',
        defaultLayerName: 'one',
        layers: {
          'one': KeyboardLayer.rows('one', const [
            _row0,
            _row1,
            _row2,
            [_pin],
          ], pinnedRowCount: 1),
          'two': KeyboardLayer.rows('two', const [_row0]),
        },
      );
      final harness = await _pump(tester, keymap);
      final gesture = await tester.startGesture(
        tester.getCenter(_key('pin')),
        pointer: 51,
      );
      await tester.pump();

      harness.controller.switchLayer('two');
      await tester.pumpAndSettle();
      expect(
        harness.events.where(
          (event) => event.type == LayeredKeyboardEventType.keyUp,
        ),
        isEmpty,
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        harness.events.where(
          (event) =>
              event.type == LayeredKeyboardEventType.keyUp &&
              identical(event.key, _pin),
        ),
        hasLength(1),
      );
    });
  });
}
