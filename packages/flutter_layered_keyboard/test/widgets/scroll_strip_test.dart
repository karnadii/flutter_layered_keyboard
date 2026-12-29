import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

KeyBinding _char(String value) => KeyBinding(
  action: KeyboardAction.character(value),
  label: value,
  fallThroughId: value,
);

const _plus = KeyBinding(
  action: KeyboardAction.character('+'),
  label: '+',
  fallThroughId: '+',
);
const _minus = KeyBinding(
  action: KeyboardAction.character('-'),
  label: '-',
  fallThroughId: '-',
);
const _times = KeyBinding(
  action: KeyboardAction.character('*'),
  label: '*',
  fallThroughId: '*',
);
const _divide = KeyBinding(
  action: KeyboardAction.character('/'),
  label: '/',
  fallThroughId: '/',
);
const _delete = KeyBinding(
  action: KeyboardAction.backspace(),
  label: 'del',
  fallThroughId: 'del',
);

/// The key widget showing [label].
Finder _key(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(LayeredKeyboardKey),
);

Keymap _stripKeymap({
  List<KeyBinding> keys = const [_plus, _minus, _times, _divide],
  Axis axis = Axis.vertical,
  double visibleUnits = 2,
  bool shouldSnapToPages = false,
}) {
  final ids = [for (final key in keys) key.fallThroughId!];
  return Keymap(
    name: 'strip',
    defaultLayerName: 'default',
    layouts: [
      KeyboardLayout.validated(
        'default',
        ColumnNode([
          LayoutChild.flex(
            ScrollNode(
              id: 'strip',
              axis: axis,
              visibleUnits: visibleUnits,
              shouldSnapToPages: shouldSnapToPages,
              children: [for (final id in ids) KeySlot(id)],
            ),
            1,
          ),
        ]),
      ),
    ],
    layers: [
      KeyboardLayer(
        name: 'default',
        layoutId: 'default',
        bindings: {for (var i = 0; i < keys.length; i++) ids[i]: keys[i]},
      ),
    ],
  );
}

Keymap _plainRowKeymap(int count) {
  final keys = [for (var i = 0; i < count; i++) _char('p$i')];
  final ids = [for (final key in keys) key.fallThroughId!];
  return Keymap(
    name: 'plain',
    defaultLayerName: 'default',
    layouts: [
      KeyboardLayout.validated(
        'default',
        ColumnNode([
          LayoutChild.flex(
            RowNode([for (final id in ids) LayoutChild.flex(KeySlot(id), 1)]),
            1,
          ),
        ]),
      ),
    ],
    layers: [
      KeyboardLayer(
        name: 'default',
        layoutId: 'default',
        bindings: {for (var i = 0; i < count; i++) ids[i]: keys[i]},
      ),
    ],
  );
}

Future<KeyboardHarness> _pump(
  WidgetTester tester,
  Keymap keymap, {
  double? height,
  double? bodyUnits,
  bool enableFocusNavigation = false,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: KeyboardTheme.materialLight,
      feedback: KeyboardFeedback.none,
      sizing: KeyboardSizing.stretched(height: height, bodyUnits: bodyUnits),
      behavior: KeyboardBehavior(enableFocusNavigation: enableFocusNavigation),
    ),
  );
  return KeyboardHarness(controller);
}

ScrollPosition _stripPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(KeyboardScrollStrip).first,
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Starts a drag on [label] along [offset] in two steps.
Future<TestGesture> _startDrag(
  WidgetTester tester,
  String label,
  Offset offset, {
  int pointer = 31,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(_key(label)),
    pointer: pointer,
  );
  await gesture.moveBy(offset / 2);
  await tester.pump();
  await gesture.moveBy(offset / 2);
  await tester.pump();
  return gesture;
}

void main() {
  group('scroll strip', () {
    testWidgets('a tap on a visible key types it', (tester) async {
      final harness = await _pump(tester, _stripKeymap());

      await tester.tap(_key('+'));
      await tester.pumpAndSettle();

      expect(harness.count(LayeredKeyboardEventType.keyTap), 1);
      expect(
        harness.events
            .singleWhere(
              (event) => event.type == LayeredKeyboardEventType.keyTap,
            )
            .character,
        '+',
      );
    });

    testWidgets('a key scrolled out of view is not hit', (tester) async {
      final harness = await _pump(tester, _stripKeymap());

      await tester.tap(_key('*'));
      await tester.pumpAndSettle();

      expect(
        harness.count(LayeredKeyboardEventType.keyTap),
        0,
        reason: 'the third key is below the two-unit viewport',
      );
    });

    testWidgets('a partly visible key is hit only on the visible part', (
      tester,
    ) async {
      final harness = await _pump(tester, _stripKeymap());
      final unit = tester.getSize(_key('+')).height;
      final viewport = tester.getRect(find.byType(KeyboardScrollStrip));
      _stripPosition(tester).jumpTo(unit / 2);
      await tester.pump();

      // The third key starts at 1.5 units and the viewport ends at 2.
      await tester.tapAt(Offset(viewport.center.dx, viewport.top + unit * 1.7));
      await tester.pumpAndSettle();
      expect(
        harness.events
            .where((event) => event.type == LayeredKeyboardEventType.keyTap)
            .map((event) => event.character),
        ['*'],
      );

      harness.events.clear();
      await tester.tapAt(
        Offset(viewport.center.dx, viewport.bottom + unit / 4),
      );
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
    });

    testWidgets('a drag along the axis scrolls and releases the press once', (
      tester,
    ) async {
      final harness = await _pump(tester, _stripKeymap());
      final gesture = await _startDrag(tester, '+', const Offset(0, -60));

      expect(_stripPosition(tester).pixels, greaterThan(0));
      expect(
        harness.controller.pressedBindings.value,
        isEmpty,
        reason: 'the scrolling finger gives up its press at once',
      );

      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
      expect(harness.count(LayeredKeyboardEventType.keyDown), 1);
      expect(
        harness.count(LayeredKeyboardEventType.keyUp),
        1,
        reason: 'one keyDown gets exactly one keyUp',
      );
    });

    testWidgets('a drag that scrolls stops the key repeat', (tester) async {
      final harness = await _pump(
        tester,
        _stripKeymap(keys: const [_delete, _minus, _times, _divide]),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(_key('del')),
        pointer: 32,
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(harness.count(LayeredKeyboardEventType.keyRepeat), greaterThan(0));

      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      final shouldRepeat = harness.count(LayeredKeyboardEventType.keyRepeat);

      await tester.pump(const Duration(seconds: 1));
      expect(
        harness.count(LayeredKeyboardEventType.keyRepeat),
        shouldRepeat,
        reason: 'a drag that scrolls is not a held key',
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a second finger scrolls without cancelling a held key', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        _stripKeymap(keys: const [_delete, _minus, _times, _divide]),
      );
      final held = await tester.startGesture(
        tester.getCenter(_key('del')),
        pointer: 1,
      );
      await tester.pump(const Duration(milliseconds: 700));
      final before = harness.count(LayeredKeyboardEventType.keyRepeat);
      expect(before, greaterThan(0));

      final scroll = await tester.startGesture(
        tester.getCenter(_key('-')),
        pointer: 9,
      );
      await scroll.moveBy(const Offset(0, -30));
      await tester.pump();
      await scroll.moveBy(const Offset(0, -30));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(
        harness.count(LayeredKeyboardEventType.keyRepeat),
        greaterThan(before),
        reason: 'only the pointer that scrolls gives up its press',
      );

      await held.up();
      await scroll.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a long press still opens alternates', (tester) async {
      const withAlternates = KeyBinding(
        action: KeyboardAction.character('+'),
        label: '+',
        fallThroughId: '+',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('='), label: '='),
        ],
      );
      await _pump(
        tester,
        _stripKeymap(keys: const [withAlternates, _minus, _times, _divide]),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(_key('+')),
        pointer: 41,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(
        find.byKey(LayeredKeyboardWidgetKeys.alternateCell(0)),
        findsOneWidget,
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a horizontal strip scrolls sideways', (tester) async {
      final harness = await _pump(
        tester,
        _stripKeymap(
          axis: Axis.horizontal,
          visibleUnits: 2,
          keys: [for (var i = 0; i < 10; i++) _char('k$i')],
        ),
      );
      final before = _stripPosition(tester).pixels;
      final gesture = await _startDrag(tester, 'k0', const Offset(-60, 0));

      expect(_stripPosition(tester).pixels, greaterThan(before));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
    });

    testWidgets('a horizontal strip of ten matches a plain ten-key row', (
      tester,
    ) async {
      await _pump(tester, _plainRowKeymap(10));
      final plainWidth = tester.getSize(_key('p0')).width;

      await _pump(
        tester,
        _stripKeymap(
          axis: Axis.horizontal,
          visibleUnits: 10,
          keys: [for (var i = 0; i < 20; i++) _char('k$i')],
        ),
      );
      final stripWidth = tester.getSize(_key('k0')).width;

      expect(stripWidth, moreOrLessEquals(plainWidth, epsilon: 0.001));
    });

    testWidgets('a horizontal strip stays left to right in an RTL app', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: _stripKeymap(
          axis: Axis.horizontal,
          visibleUnits: 2,
          keys: [for (var i = 0; i < 10; i++) _char('k$i')],
        ),
      );
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        Directionality(
          textDirection: TextDirection.rtl,
          child: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            feedback: KeyboardFeedback.none,
          ),
        ),
      );

      expect(
        tester.getRect(_key('k0')).left,
        lessThan(tester.getRect(_key('k1')).left),
      );
      expect(_stripPosition(tester).pixels, 0);
    });

    testWidgets('a drag across the axis is left to the key', (tester) async {
      final harness = await _pump(tester, _stripKeymap(axis: Axis.vertical));
      final width = tester.getSize(_key('+')).width;
      final gesture = await _startDrag(tester, '+', Offset(width, 0));

      expect(_stripPosition(tester).pixels, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        harness.count(LayeredKeyboardEventType.keyTap),
        0,
        reason: 'a drag off the key cancels its tap',
      );
    });

    testWidgets('a drift across the axis that stays on the key types it', (
      tester,
    ) async {
      final harness = await _pump(tester, _stripKeymap(axis: Axis.vertical));
      final width = tester.getSize(_key('+')).width;
      expect(width / 2, greaterThan(30));
      final gesture = await _startDrag(tester, '+', const Offset(30, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyTap), 1);
    });

    testWidgets('page snapping settles on whole pages', (tester) async {
      final harness = await _pump(
        tester,
        _stripKeymap(
          axis: Axis.horizontal,
          visibleUnits: 2,
          shouldSnapToPages: true,
          keys: [for (var i = 0; i < 12; i++) _char('k$i')],
        ),
      );
      final position = _stripPosition(tester);
      final page = position.viewportDimension;
      final gesture = await _startDrag(tester, 'k0', const Offset(-600, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      final pixels = position.pixels;
      expect(pixels, greaterThan(0));
      expect(
        pixels == position.maxScrollExtent || (pixels % page).abs() < 0.01,
        isTrue,
        reason: 'a snapped strip rests on a page boundary or at its end',
      );
      final keyWidth = tester.getSize(_key('k0')).width;
      expect(
        (pixels % keyWidth).abs(),
        lessThan(0.01),
        reason: 'a page holds whole keys, so it ends on a key boundary',
      );
      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
    });

    testWidgets('a strip that fits does not take the drag', (tester) async {
      final harness = await _pump(tester, _stripKeymap(visibleUnits: 4));
      final gesture = await _startDrag(tester, '+', const Offset(0, -60));

      expect(
        _stripPosition(tester).pixels,
        0,
        reason: 'nothing is hidden, so the strip does not scroll',
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
    });

    testWidgets('strip scrolling does not reach a host listener', (
      tester,
    ) async {
      final seen = <ScrollNotification>[];
      final controller = LayeredKeyboardController(keymap: _stripKeymap());
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            seen.add(notification);
            return false;
          },
          child: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            feedback: KeyboardFeedback.none,
          ),
        ),
      );

      final gesture = await _startDrag(tester, '+', const Offset(0, -60));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(seen, isEmpty);
    });
  });

  group('scroll strip position', () {
    testWidgets('survives a rebuild of the keyboard', (tester) async {
      final keymap = _stripKeymap();
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      Future<void> pump() => pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
        ),
      );
      await pump();
      _stripPosition(tester).jumpTo(30);
      await tester.pump();
      final before = _stripPosition(tester).pixels;

      await pump();

      expect(_stripPosition(tester).pixels, before);
    });

    testWidgets('survives a layer switch while the strip is there', (
      tester,
    ) async {
      final first = _stripKeymap();
      final second = _stripKeymap(keys: const [_divide, _times, _minus, _plus]);
      final secondLayout = second.layout('default')!;
      final keymap = Keymap(
        name: 'layers',
        defaultLayerName: 'one',
        layouts: [
          ...first.layouts,
          KeyboardLayout.validated(
            'second',
            secondLayout.root,
            pinnedRoot: secondLayout.pinnedRoot,
            floatingSensors: secondLayout.floatingSensors,
          ),
        ],
        layers: [
          first.defaultLayer.copyWith(name: 'one'),
          KeyboardLayer(
            name: 'two',
            layoutId: 'second',
            bindings: second.defaultLayer.bindings,
          ),
        ],
      );
      final harness = await _pump(tester, keymap);
      _stripPosition(tester).jumpTo(30);
      await tester.pump();

      harness.controller.switchLayer('two');
      await tester.pumpAndSettle();

      expect(_stripPosition(tester).pixels, 30);
    });

    testWidgets('survives a move between the grid and the pinned rows', (
      tester,
    ) async {
      const strip = ScrollNode(
        id: 'strip',
        axis: Axis.vertical,
        visibleUnits: 2,
        children: [KeySlot('+'), KeySlot('-'), KeySlot('*'), KeySlot('/')],
      );
      const bindings = {'+': _plus, '-': _minus, '*': _times, '/': _divide};
      final keymap = Keymap(
        name: 'move',
        defaultLayerName: 'grid',
        layouts: [
          KeyboardLayout.validated(
            'grid',
            const ColumnNode([LayoutChild.flex(strip, 1)]),
          ),
          KeyboardLayout.validated(
            'pinned',
            const ColumnNode([
              LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot('x'), 1)]), 1),
            ]),
            pinnedRoot: const RowNode([LayoutChild.flex(strip, 1)]),
          ),
        ],
        layers: [
          const KeyboardLayer(
            name: 'grid',
            layoutId: 'grid',
            bindings: bindings,
          ),
          const KeyboardLayer(
            name: 'pinned',
            layoutId: 'pinned',
            bindings: {...bindings, 'x': _plus},
          ),
        ],
      );
      final harness = await _pump(tester, keymap);
      _stripPosition(tester).jumpTo(30);
      await tester.pump();

      harness.controller.switchLayer('pinned');
      await tester.pumpAndSettle();

      expect(_stripPosition(tester).pixels, 30);
    });

    testWidgets('resets when the strip goes away and comes back', (
      tester,
    ) async {
      final withStrip = _stripKeymap();
      final withoutStrip = Keymap(
        name: 'plain',
        defaultLayerName: 'plain',
        layouts: [
          KeyboardLayout.validated(
            'plain',
            const ColumnNode([
              LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot('+'), 1)]), 1),
            ]),
          ),
        ],
        layers: [
          const KeyboardLayer(
            name: 'plain',
            layoutId: 'plain',
            bindings: {'+': _plus},
          ),
        ],
      );
      final keymap = Keymap(
        name: 'mixed',
        defaultLayerName: 'strip',
        layouts: [...withStrip.layouts, ...withoutStrip.layouts],
        layers: [
          withStrip.defaultLayer.copyWith(name: 'strip'),
          withoutStrip.defaultLayer,
        ],
      );
      final harness = await _pump(tester, keymap);
      _stripPosition(tester).jumpTo(30);
      await tester.pump();

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(find.byType(KeyboardScrollStrip), findsNothing);

      harness.controller.switchLayer('strip');
      await tester.pumpAndSettle();
      expect(_stripPosition(tester).pixels, 0);
    });

    testWidgets('focus scrolls a hidden key into view', (tester) async {
      await _pump(tester, _stripKeymap(), enableFocusNavigation: true);
      expect(_stripPosition(tester).pixels, 0);

      // The third key starts below the viewport.
      Focus.of(tester.element(find.text('*'))).requestFocus();
      await tester.pumpAndSettle();

      expect(
        _stripPosition(tester).pixels,
        greaterThan(0),
        reason: 'focusing a hidden key scrolls the strip to it',
      );
    });
  });

  group('nested scroll strips', () {
    Keymap nestedStrips() => Keymap(
      name: 'nested strips',
      defaultLayerName: 'default',
      layouts: [
        KeyboardLayout.validated(
          'default',
          ColumnNode([
            LayoutChild.fixed(
              ScrollNode(
                id: 'outer',
                axis: Axis.vertical,
                visibleUnits: 2.5,
                children: [
                  const KeySlot('a'),
                  ScrollNode(
                    id: 'inner',
                    axis: Axis.horizontal,
                    visibleUnits: 1,
                    children: [for (var i = 0; i < 10; i++) KeySlot('i$i')],
                  ),
                  const KeySlot('d'),
                ],
              ),
              2.5,
            ),
          ]),
        ),
      ],
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'default',
          bindings: {
            'a': _char('a'),
            for (var i = 0; i < 10; i++) 'i$i': _char('i$i'),
            'd': _char('d'),
          },
        ),
      ],
    );

    ScrollPosition innerPosition(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(KeyboardScrollStrip).last,
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    testWidgets('the inner strip scrolls without moving the outer one', (
      tester,
    ) async {
      await _pump(tester, nestedStrips());
      expect(find.byType(KeyboardScrollStrip), findsNWidgets(2));
      final outer = _stripPosition(tester);

      final gesture = await _startDrag(tester, 'i0', const Offset(-60, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(innerPosition(tester).pixels, greaterThan(0));
      expect(outer.pixels, 0);
    });

    testWidgets('a vertical drag on the outer content scrolls it', (
      tester,
    ) async {
      await _pump(tester, nestedStrips());

      final gesture = await _startDrag(tester, 'a', const Offset(0, -40));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(_stripPosition(tester).pixels, greaterThan(0));
    });
  });

  group('scroll strip in the pinned grid', () {
    Keymap nestedKeymap({double visibleUnits = 2}) {
      return Keymap(
        name: 'nested',
        defaultLayerName: 'default',
        layouts: [
          KeyboardLayout.validated(
            'default',
            ColumnNode([
              LayoutChild.flex(
                RowNode([
                  LayoutChild.fixed(
                    ScrollNode(
                      id: 'strip',
                      axis: Axis.vertical,
                      visibleUnits: visibleUnits,
                      children: const [
                        KeySlot('+'),
                        KeySlot('-'),
                        KeySlot('*'),
                        KeySlot('/'),
                      ],
                    ),
                    1,
                  ),
                  LayoutChild.flex(
                    GridNode(
                      columns: 1,
                      rows: 3,
                      cells: [
                        for (var row = 0; row < 3; row++)
                          GridCell(
                            node: KeySlot('row$row'),
                            column: 0,
                            row: row,
                          ),
                      ],
                    ),
                    2,
                  ),
                ]),
                3,
              ),
            ]),
            pinnedRoot: const RowNode([LayoutChild.flex(KeySlot('pin'), 1)]),
          ),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'default',
            bindings: {
              '+': _plus,
              '-': _minus,
              '*': _times,
              '/': _divide,
              for (var row = 0; row < 3; row++) 'row$row': _char('$row'),
              'pin': _char('p'),
            },
          ),
        ],
      );
    }

    testWidgets('the strip wins the drag while it can scroll', (tester) async {
      await _pump(tester, nestedKeymap(), height: 120);
      final grid = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final gridBefore = grid.pixels;

      final gesture = await _startDrag(tester, '+', const Offset(0, -40));
      final stripPixels = _stripPosition(tester).pixels;
      await gesture.up();
      await tester.pumpAndSettle();

      expect(stripPixels, greaterThan(0));
      expect(grid.pixels, gridBefore);
    });

    testWidgets('a drag outside the strip scrolls the grid', (tester) async {
      await _pump(tester, nestedKeymap(), height: 120);
      final grid = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final before = grid.pixels;

      final gesture = await _startDrag(tester, '0', const Offset(0, -40));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(grid.pixels, greaterThan(before));
    });

    testWidgets('a strip that fits leaves the drag to the grid', (
      tester,
    ) async {
      await _pump(tester, nestedKeymap(visibleUnits: 4), height: 120);
      final grid = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final before = grid.pixels;

      final gesture = await _startDrag(tester, '+', const Offset(0, -40));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(_stripPosition(tester).pixels, 0);
      expect(grid.pixels, greaterThan(before));
    });
  });

  group('scroll strip hit testing', () {
    testWidgets('a tap past the strip end does nothing', (tester) async {
      final harness = await _pump(tester, _stripKeymap());
      final viewport = tester.getRect(find.byType(KeyboardScrollStrip));

      await tester.tapAt(
        Offset(viewport.center.dx, viewport.top + viewport.height / 2),
      );
      await tester.pumpAndSettle();
      // The second key is visible at the centre; this proves the coordinate.
      expect(harness.count(LayeredKeyboardEventType.keyTap), 1);

      harness.events.clear();
      await tester.tapAt(
        Offset(viewport.center.dx, viewport.bottom + kTouchSlop),
      );
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
    });
  });
}
