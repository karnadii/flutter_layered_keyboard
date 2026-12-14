import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _theme = KeyboardTheme.materialLight.copyWith(
  keySpacing: 10,
  horizontalKeySpacing: 10,
  verticalKeySpacing: 10,
);

Keymap _tessellationKeymap(CanvasNode canvas, List<String> labels) => Keymap(
  name: 'polygons',
  defaultLayerName: 'default',
  layouts: [KeyboardLayout('polygons', canvas)],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'polygons',
      bindings: {
        for (var i = 0; i < labels.length; i++)
          canvasKeyId(canvas, i): KeyBinding.character(
            labels[i].toLowerCase(),
            label: labels[i],
          ),
      },
    ),
  ],
);

String canvasKeyId(CanvasNode canvas, int index) =>
    (canvas.children[index].node as KeySlot).id;

class _Harness {
  _Harness(this.controller, this.events);

  final LayeredKeyboardController controller;
  final List<LayeredKeyboardEvent> events;

  List<String> get typed => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyTap)
        if (event.effectiveAction case CharacterAction(character: final value))
          value,
  ];
}

Future<_Harness> _pump(
  WidgetTester tester,
  Keymap keymap, {
  KeyShapeHitPolicy policy = KeyShapeHitPolicy.nearest,
  KeyboardSizing sizing = const KeyboardSizing.stretched(),
  KeyboardInteraction interaction = KeyboardInteraction.typing,
  ValueChanged<KeySelection>? onKeySelected,
  KeyMarks? marks,
  double width = 400,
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
              theme: _theme,
              feedback: KeyboardFeedback.none,
              behavior: KeyboardBehavior(
                showPressPopups: false,
                shapeHitPolicy: policy,
              ),
              sizing: sizing,
              interaction: interaction,
              onKeySelected: onKeySelected,
              marks: marks,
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

Future<void> _tap(WidgetTester tester, Offset point) async {
  await tester.tapAt(point);
  await tester.pump();
}

void main() {
  testWidgets('triangle centres type their keys', (tester) async {
    final canvas = Tessellations.triangles(rows: 2, columns: 3);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B', 'C', 'D', 'E', 'F']),
    );

    // Centroids: up triangles point up, down triangles point down.
    Offset centroid(Rect cell, bool isUp) => Offset(
      cell.center.dx,
      isUp ? cell.top + cell.height * 2 / 3 : cell.top + cell.height / 3,
    );
    await _tap(tester, centroid(_cell(tester, 'A'), true));
    await _tap(tester, centroid(_cell(tester, 'B'), false));
    await _tap(tester, centroid(_cell(tester, 'E'), false));

    expect(harness.typed, ['a', 'b', 'e']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the gap on a shared triangle edge goes to the nearer key', (
    tester,
  ) async {
    final canvas = Tessellations.triangles(rows: 1, columns: 2);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B']),
    );
    final a = _cell(tester, 'A');
    // A's right edge runs from its top centre to its bottom right corner;
    // B's cell starts half a unit right and shares that edge.
    final onEdge = Offset(a.center.dx + a.width / 4, a.center.dy);

    await _tap(tester, onEdge + const Offset(-3, 2));
    expect(harness.typed, ['a']);

    harness.events.clear();
    await _tap(tester, onEdge + const Offset(3, -2));
    expect(harness.typed, ['b']);

    // Exactly on the edge is in neither outline, but still one of them.
    harness.events.clear();
    await _tap(tester, onEdge);
    expect(harness.typed, hasLength(1));
    expect(harness.typed.single, isIn(['a', 'b']));
  });

  testWidgets('a vertex where three keys meet belongs to the key nudged to', (
    tester,
  ) async {
    final canvas = Tessellations.triangles(rows: 2, columns: 3);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B', 'C', 'D', 'E', 'F']),
    );
    final a = _cell(tester, 'A');
    // A's bottom right corner: A's corner, B's bottom point, and a point
    // on E's top edge meet there.
    final vertex = Offset(a.right, a.bottom);
    Offset centroidOf(String label, bool isUp) {
      final cell = _cell(tester, label);
      return Offset(
        cell.center.dx,
        isUp ? cell.top + cell.height * 2 / 3 : cell.top + cell.height / 3,
      );
    }

    Offset toward(Offset target) => vertex + (target - vertex) * 0.45;

    await _tap(tester, toward(centroidOf('A', true)));
    expect(harness.typed, ['a']);

    harness.events.clear();
    await _tap(tester, toward(centroidOf('B', false)));
    expect(harness.typed, ['b']);

    harness.events.clear();
    await _tap(tester, toward(centroidOf('E', false)));
    expect(harness.typed, ['e']);

    // The vertex itself is in the spacing gap of all three outlines.
    harness.events.clear();
    await _tap(tester, vertex);
    expect(harness.typed, hasLength(1));
    expect(harness.typed.single, isIn(['a', 'b', 'e']));
  });

  testWidgets('hexagon neighbours share a flat edge with one spacing gap', (
    tester,
  ) async {
    final canvas = Tessellations.hexagons(rows: 1, columns: 2);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B']),
    );
    final a = _cell(tester, 'A');
    final b = _cell(tester, 'B');
    expect(b.left, closeTo(a.right, 1));

    final onEdge = Offset(a.right, a.center.dy);
    await _tap(tester, onEdge + const Offset(-3, 0));
    expect(harness.typed, ['a']);

    harness.events.clear();
    await _tap(tester, onEdge + const Offset(3, 0));
    expect(harness.typed, ['b']);
  });

  testWidgets('the spacing gap does nothing when the policy is none', (
    tester,
  ) async {
    final canvas = Tessellations.hexagons(rows: 1, columns: 2);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B']),
      policy: KeyShapeHitPolicy.none,
    );
    final a = _cell(tester, 'A');
    await _tap(tester, Offset(a.right, a.center.dy));
    expect(harness.events, isEmpty);
  });

  testWidgets('an L-shaped polygon key types in its foot, not its notch', (
    tester,
  ) async {
    final keymap = _isoEnterKeymap();
    final harness = await _pump(tester, keymap);
    final enter = _cell(tester, 'Enter');

    // The foot of the L, bottom left of its cell.
    await _tap(
      tester,
      Offset(enter.left + enter.width * 0.15, enter.bottom - 10),
    );
    final taps = harness.events
        .where((event) => event.type == LayeredKeyboardEventType.keyTap)
        .toList();
    expect(taps, hasLength(1));
    expect(taps.single.effectiveAction, const KeyboardAction.enter());

    // The notch does nothing under the none policy.
    final strict = await _pump(
      tester,
      _isoEnterKeymap(),
      policy: KeyShapeHitPolicy.none,
    );
    final strictEnter = _cell(tester, 'Enter');
    await _tap(
      tester,
      Offset(strictEnter.left + strictEnter.width * 0.1, strictEnter.top + 10),
    );
    expect(strict.events, isEmpty);
  });

  testWidgets('a regular polygon key keeps its corners out', (tester) async {
    final keymap = Keymap(
      name: 'hexkey',
      defaultLayerName: 'default',
      layouts: const [
        KeyboardLayout(
          'hexkey',
          RowNode([
            LayoutChild.flex(
              KeySlot('hex', shape: KeyShape.regularPolygon(sides: 6)),
              1,
            ),
          ]),
        ),
      ],
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'hexkey',
          bindings: {'hex': KeyBinding.character('h', label: 'H')},
        ),
      ],
    );
    final harness = await _pump(tester, keymap, policy: KeyShapeHitPolicy.none);
    final cell = _cell(tester, 'H');

    await _tap(tester, cell.center);
    expect(harness.typed, ['h']);

    harness.events.clear();
    await _tap(tester, cell.topLeft + const Offset(2, 2));
    expect(harness.events, isEmpty);
  });

  testWidgets('a custom outline shape is spaced by its inset', (tester) async {
    final insets = <double>[];
    Path diamond(Rect cell, double inset) {
      insets.add(inset);
      final box = cell.deflate(inset);
      return Path()
        ..moveTo(box.center.dx, box.top)
        ..lineTo(box.right, box.center.dy)
        ..lineTo(box.center.dx, box.bottom)
        ..lineTo(box.left, box.center.dy)
        ..close();
    }

    final keymap = Keymap(
      name: 'diamond',
      defaultLayerName: 'default',
      layouts: [
        KeyboardLayout(
          'diamond',
          RowNode([
            LayoutChild.flex(
              KeySlot('diamond', shape: CustomKeyShape.outline(diamond)),
              1,
            ),
            const LayoutChild.flex(KeySlot('b'), 1),
          ]),
        ),
      ],
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'diamond',
          bindings: {
            'diamond': KeyBinding.character('d', label: 'D'),
            'b': KeyBinding.character('b', label: 'B'),
          },
        ),
      ],
    );
    final harness = await _pump(tester, keymap);

    // The builder saw the outline spacing (half the 10px gap, scaled),
    // not just zero insets.
    expect(insets, contains(greaterThan(0)));
    final cell = _cell(tester, 'D');
    await _tap(tester, cell.center);
    expect(harness.typed, ['d']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rotated polygon key is touched where it lies', (tester) async {
    final canvas = CanvasNode.fitted([
      const CanvasChild(
        KeySlot(
          'tri',
          shape: KeyShape.polygon([Offset(0.5, 0), Offset(1, 1), Offset(0, 1)]),
        ),
        x: 0,
        y: 0,
        width: 1,
        height: 1,
        rotation: 30,
        pivot: Offset(0.5, 0.5),
      ),
    ], padding: 0.25);
    final harness = await _pump(tester, _tessellationKeymap(canvas, ['A']));

    await _tap(tester, _cell(tester, 'A').center);
    expect(harness.typed, ['a']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a floating sensor cuts polygon keys and they still type', (
    tester,
  ) async {
    final canvas = Tessellations.triangles(rows: 1, columns: 2);
    final keymap = Keymap(
      name: 'cut-triangles',
      defaultLayerName: 'default',
      layouts: [
        KeyboardLayout(
          'cut-triangles',
          canvas,
          floatingSensors: const [
            FloatingSensor('stick', between: ['t:0:0', 't:0:1'], size: 0.5),
          ],
        ),
      ],
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'cut-triangles',
          bindings: {
            't:0:0': KeyBinding.character('a', label: 'A'),
            't:0:1': KeyBinding.character('b', label: 'B'),
          },
          sensorBindings: const {'stick': DirectionBinding.arrows()},
        ),
      ],
      sensors: const {'stick': PointingStickSensor()},
    );
    final harness = await _pump(tester, keymap);

    expect(find.byKey(const ValueKey('sensor:stick')), findsOneWidget);
    final a = _cell(tester, 'A');
    await _tap(tester, Offset(a.center.dx, a.top + a.height * 2 / 3));
    expect(harness.typed, ['a']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection bounds are the outline, and marks keep working', (
    tester,
  ) async {
    final canvas = Tessellations.triangles(rows: 1, columns: 2);
    final selections = <KeySelection>[];
    final marks = KeyMarks({
      't:0:0': const KeyMark.selected(),
      't:0:1': const KeyMark.success(),
    });
    addTearDown(marks.dispose);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B']),
      interaction: KeyboardInteraction.select,
      onKeySelected: selections.add,
      marks: marks,
    );

    final a = _cell(tester, 'A');
    await _tap(tester, Offset(a.center.dx, a.top + a.height * 2 / 3));

    expect(selections, hasLength(1));
    expect(selections.single.slotId, 't:0:0');
    // The reported bounds are the inset outline's, inside the cell, in
    // keyboard-body coordinates like every key's keycap.
    final body = tester.getRect(find.byType(KeyboardBody));
    final cellInBody = a.shift(-body.topLeft);
    final bounds = selections.single.bounds;
    expect(bounds.left, greaterThan(cellInBody.left));
    expect(bounds.right, lessThan(cellInBody.right));
    expect(bounds.top, greaterThan(cellInBody.top));
    expect(bounds.width, lessThan(a.width));
    expect(harness.typed, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks are spoken on polygon keys', (tester) async {
    final canvas = Tessellations.hexagons(rows: 1, columns: 2);
    final marks = KeyMarks({'t:0:0': const KeyMark.selected()});
    addTearDown(marks.dispose);
    await _pump(tester, _tessellationKeymap(canvas, ['A', 'B']), marks: marks);
    final handle = tester.ensureSemantics();

    expect(find.bySemanticsLabel(RegExp('selected')), findsOneWidget);
    await _tap(tester, _cell(tester, 'A').center);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('true-unit sizing spaces polygon outlines by the unit gap', (
    tester,
  ) async {
    final canvas = Tessellations.hexagons(rows: 1, columns: 2);
    final harness = await _pump(
      tester,
      _tessellationKeymap(canvas, ['A', 'B']),
      sizing: const KeyboardSizing.units(unitSize: 60, spacing: 0.1),
    );
    final a = _cell(tester, 'A');
    final b = _cell(tester, 'B');
    // One unit is 60px and the gap a tenth of it, so neighbouring flats sit
    // 6px apart; a touch 2px into the gap from A's side is A's, and 2px
    // from B's side is B's.
    final onEdge = Offset(a.right, a.center.dy);
    await _tap(tester, onEdge - const Offset(2, 0));
    expect(harness.typed, ['a']);

    harness.events.clear();
    await _tap(tester, onEdge + const Offset(2, 0));
    expect(harness.typed, ['b']);
    expect(b.left - a.right, closeTo(0, 1));
    expect(tester.takeException(), isNull);
  });
}

Keymap _isoEnterKeymap() => Keymap(
  name: 'iso-enter',
  defaultLayerName: 'default',
  layouts: const [
    KeyboardLayout(
      'iso-enter',
      CanvasNode(
        width: 2.5,
        height: 2,
        children: [
          CanvasChild(
            KeySlot(
              'enter',
              shape: KeyShape.polygon([
                Offset(0.33, 0),
                Offset(1, 0),
                Offset(1, 1),
                Offset(0, 1),
                Offset(0, 0.5),
                Offset(0.33, 0.5),
              ]),
            ),
            x: 0,
            y: 0,
            width: 1.5,
            height: 2,
          ),
          CanvasChild(KeySlot('a'), x: 1.5, y: 0, width: 1, height: 1),
          CanvasChild(KeySlot('b'), x: 1.5, y: 1, width: 1, height: 1),
        ],
      ),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'iso-enter',
      bindings: {
        'enter': const KeyBinding.enter(label: 'Enter'),
        'a': KeyBinding.character('a', label: 'A'),
        'b': KeyBinding.character('b', label: 'B'),
      },
    ),
  ],
);
