import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Keymap _keymap(String name, KeyboardLayout layout) => Keymap(
  name: name,
  defaultLayerName: 'default',
  layouts: [layout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: layout.id,
      bindings: {for (final id in layout.keyIds) id: KeyBinding.character(id)},
    ),
  ],
);

class _Harness {
  _Harness(this.controller, this.events);

  final LayeredKeyboardController controller;
  final List<LayeredKeyboardEvent> events;

  List<LayeredKeyboardEvent> ofType(LayeredKeyboardEventType type) =>
      events.where((event) => event.type == type).toList();
}

Future<_Harness> _pump(
  WidgetTester tester,
  Keymap keymap, {
  KeyShapeHitPolicy policy = KeyShapeHitPolicy.nearest,
  double width = 400,
  double? height,
  KeyBuilder? keyBuilder,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  final events = <LayeredKeyboardEvent>[];
  controller.addKeyEventListener(events.add);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
              behavior: KeyboardBehavior(shapeHitPolicy: policy),
              sizing: KeyboardSizing.stretched(height: height),
              keyBuilder: keyBuilder,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(controller, events);
}

Rect _cell(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate(
    (widget) => widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

List<String> _labels(WidgetTester tester) => tester
    .widgetList<LayeredKeyboardKey>(find.byType(LayeredKeyboardKey))
    .map((key) => key.binding.label!)
    .toList();

const _gamepad = KeyboardLayout(
  'gamepad',
  CanvasNode(
    width: 8,
    height: 6,
    children: [
      // D-pad cluster on the left.
      CanvasChild(KeySlot('up'), x: 1, y: 1, width: 1, height: 1),
      CanvasChild(KeySlot('left'), x: 0, y: 2, width: 1, height: 1),
      CanvasChild(KeySlot('right'), x: 2, y: 2, width: 1, height: 1),
      CanvasChild(KeySlot('down'), x: 1, y: 3, width: 1, height: 1),
      // Start and Select between the clusters.
      CanvasChild(
        KeySlot('select', shape: KeyShape.stadium()),
        x: 3.5,
        y: 2,
        width: 1,
        height: 0.75,
      ),
      CanvasChild(
        KeySlot('start', shape: KeyShape.stadium()),
        x: 3.5,
        y: 3.25,
        width: 1,
        height: 0.75,
      ),
      // Face buttons in a diamond on the right.
      CanvasChild(
        KeySlot('y', shape: KeyShape.ellipse()),
        x: 6,
        y: 1,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('x', shape: KeyShape.ellipse()),
        x: 5,
        y: 2,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('b', shape: KeyShape.ellipse()),
        x: 7,
        y: 2,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('a', shape: KeyShape.ellipse()),
        x: 6,
        y: 3,
        width: 1,
        height: 1,
      ),
    ],
  ),
);

void main() {
  testWidgets('a gamepad layout taps every button', (tester) async {
    final harness = await _pump(tester, _keymap('gamepad', _gamepad));

    for (final label in [
      'up',
      'left',
      'right',
      'down',
      'select',
      'start',
      'y',
      'x',
      'b',
      'a',
    ]) {
      final cell = _cell(tester, label);
      await tester.tapAt(cell.center);
      await tester.pump();
      expect(
        harness.ofType(LayeredKeyboardEventType.keyTap).last.character,
        label,
        reason: 'tap on $label',
      );
    }
    expect(harness.ofType(LayeredKeyboardEventType.keyTap), hasLength(10));
  });

  testWidgets('overlapping keys paint and hit in list order', (tester) async {
    final painted = <String>[];
    const layout = KeyboardLayout(
      'overlap',
      CanvasNode(
        width: 2,
        height: 1,
        children: [
          // Listed first, so it paints below.
          CanvasChild(KeySlot('under'), x: 0.5, y: 0, width: 1, height: 1),
          // Listed last, so it paints on top.
          CanvasChild(KeySlot('over'), x: 0, y: 0, width: 1, height: 1),
        ],
      ),
    );
    final harness = await _pump(
      tester,
      _keymap('overlap', layout),
      keyBuilder: (context, details) => CustomPaint(
        painter: _PaintRecorder(details.binding.label!, painted),
        child: details.child,
      ),
    );

    final firstPaintOf = <String>[];
    for (final label in painted) {
      if (!firstPaintOf.contains(label)) firstPaintOf.add(label);
    }
    expect(firstPaintOf, [
      'under',
      'over',
    ], reason: 'list order is stacking order, not reading order');
    expect(_labels(tester), [
      'over',
      'under',
    ], reason: 'focus is reading order');

    final over = _cell(tester, 'over');
    final under = _cell(tester, 'under');
    await tester.tapAt(Offset(over.right - 1, over.center.dy));
    await tester.pump();
    expect(
      harness.ofType(LayeredKeyboardEventType.keyTap).single.character,
      'over',
      reason: 'the later child wins the overlap',
    );

    harness.events.clear();
    await tester.tapAt(Offset(under.right - 1, under.center.dy));
    await tester.pump();
    expect(
      harness.ofType(LayeredKeyboardEventType.keyTap).single.character,
      'under',
    );
  });

  testWidgets('a shaped key in a canvas follows the hit policy', (
    tester,
  ) async {
    const layout = KeyboardLayout(
      'shapes',
      CanvasNode(
        width: 2,
        height: 1,
        children: [
          CanvasChild(
            KeySlot('circle', shape: KeyShape.ellipse()),
            x: 0,
            y: 0,
            width: 1,
            height: 1,
          ),
          CanvasChild(KeySlot('plain'), x: 1, y: 0, width: 1, height: 1),
        ],
      ),
    );
    final nearest = await _pump(tester, _keymap('shapes', layout));
    final circle = _cell(tester, 'circle');

    await tester.tapAt(circle.topLeft + const Offset(2, 2));
    await tester.pump();
    expect(
      nearest.ofType(LayeredKeyboardEventType.keyTap).single.character,
      'circle',
      reason: 'the corner of the cell belongs to the nearest shape',
    );

    final none = await _pump(
      tester,
      _keymap('shapes', layout),
      policy: KeyShapeHitPolicy.none,
    );
    await tester.tapAt(_cell(tester, 'circle').topLeft + const Offset(2, 2));
    await tester.pump();
    expect(none.events, isEmpty);
  });

  testWidgets('empty canvas space stays untappable with the nearest policy', (
    tester,
  ) async {
    const layout = KeyboardLayout(
      'sparse',
      CanvasNode(
        width: 4,
        height: 1,
        children: [
          CanvasChild(KeySlot('a'), x: 0, y: 0, width: 1, height: 1),
          CanvasChild(KeySlot('b'), x: 3, y: 0, width: 1, height: 1),
        ],
      ),
    );
    final harness = await _pump(tester, _keymap('sparse', layout));

    final slot = tester.getRect(find.byType(LayeredKeyboard));
    await tester.tapAt(Offset(slot.center.dx, slot.top + slot.height / 4));
    await tester.pump();

    expect(
      harness.events,
      isEmpty,
      reason: 'no key hit bounds cover the middle of the canvas',
    );
  });

  testWidgets('a canvas works next to a scroll strip', (tester) async {
    const layout = KeyboardLayout(
      'mixed',
      ColumnNode([
        LayoutChild.fixed(
          CanvasNode(
            width: 2,
            height: 1,
            children: [
              CanvasChild(KeySlot('canvas'), x: 0, y: 0, width: 2, height: 1),
            ],
          ),
          1,
        ),
        LayoutChild.fixed(
          ScrollNode(
            id: 'ops',
            axis: Axis.horizontal,
            visibleUnits: 2,
            children: [KeySlot('strip-a'), KeySlot('strip-b')],
          ),
          1,
        ),
      ]),
    );
    final harness = await _pump(tester, _keymap('mixed', layout));

    for (final label in ['canvas', 'strip-a', 'strip-b']) {
      await tester.tapAt(_cell(tester, label).center);
      await tester.pump();
      expect(
        harness.ofType(LayeredKeyboardEventType.keyTap).last.character,
        label,
      );
    }
  });
}

class _PaintRecorder extends CustomPainter {
  _PaintRecorder(this.label, this.log);

  final String label;
  final List<String> log;

  @override
  void paint(Canvas canvas, Size size) => log.add(label);

  @override
  bool shouldRepaint(_PaintRecorder oldDelegate) => false;
}
