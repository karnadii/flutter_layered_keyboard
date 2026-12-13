import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Path _lShape(Rect rect) => Path()
  ..moveTo(rect.left, rect.top)
  ..lineTo(rect.left + rect.width / 2, rect.top)
  ..lineTo(rect.left + rect.width / 2, rect.top + rect.height / 2)
  ..lineTo(rect.right, rect.top + rect.height / 2)
  ..lineTo(rect.right, rect.bottom)
  ..lineTo(rect.left, rect.bottom)
  ..close();

const _circleGrid = KeyboardLayout(
  'circles',
  GridNode(
    columns: 2,
    rows: 2,
    cells: [
      GridCell(
        node: KeySlot('a', shape: KeyShape.ellipse()),
        column: 0,
        row: 0,
      ),
      GridCell(
        node: KeySlot('b', shape: KeyShape.ellipse()),
        column: 1,
        row: 0,
      ),
    ],
  ),
);

const _lRow = KeyboardLayout(
  'l-row',
  RowNode([
    LayoutChild.flex(KeySlot('l', shape: KeyShape.custom(_lShape)), 1),
    LayoutChild.flex(KeySlot('b', shape: KeyShape.ellipse()), 1),
  ]),
);

KeyboardKeymap _keymap(String name, KeyboardLayout layout) => KeyboardKeymap(
  name: name,
  defaultLayerName: 'default',
  layouts: [layout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: layout.id,
      bindings: {for (final id in layout.keyIds) id: KeyBinding.char(id)},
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
  KeyboardKeymap keymap, {
  KeyShapeHitPolicy policy = KeyShapeHitPolicy.nearest,
  double width = 400,
  double? height,
  bool enableFocusNavigation = false,
  bool showPressPopups = false,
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
              theme: KeyboardThemes.materialLight,
              feedback: KeyboardFeedback.none,
              behavior: KeyboardBehavior(
                showPressPopups: showPressPopups,
                shapeHitPolicy: policy,
                enableFocusNavigation: enableFocusNavigation,
              ),
              sizing: KeyboardSizing(height: height),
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
    (widget) =>
        widget is LayeredKeyboardKey && widget.definition.label == label,
  ),
);

void main() {
  testWidgets('a touch inside a round key presses it', (tester) async {
    final harness = await _pump(tester, _keymap('circles', _circleGrid));
    final cell = _cell(tester, 'a');

    await tester.tapAt(cell.center);
    await tester.pump();

    final taps = harness.ofType(LayeredKeyboardEventType.keyTap);
    expect(taps, hasLength(1));
    expect(taps.single.character, 'a');
    expect(harness.ofType(LayeredKeyboardEventType.keyDown), hasLength(1));
    expect(harness.ofType(LayeredKeyboardEventType.keyUp), hasLength(1));
  });

  testWidgets('a corner outside the circle does nothing when the policy is '
      'none', (tester) async {
    final harness = await _pump(
      tester,
      _keymap('circles', _circleGrid),
      policy: KeyShapeHitPolicy.none,
    );
    final cell = _cell(tester, 'a');

    await tester.tapAt(cell.topLeft + const Offset(2, 2));
    await tester.pump();

    expect(harness.events, isEmpty);
  });

  testWidgets('a corner outside the circle goes to the nearest key by '
      'default', (tester) async {
    final harness = await _pump(tester, _keymap('circles', _circleGrid));
    final cell = _cell(tester, 'a');

    await tester.tapAt(cell.topLeft + const Offset(2, 2));
    await tester.pump();

    expect(harness.ofType(LayeredKeyboardEventType.keyDown), hasLength(1));
    expect(harness.ofType(LayeredKeyboardEventType.keyUp), hasLength(1));
    expect(
      harness.ofType(LayeredKeyboardEventType.keyTap).single.character,
      'a',
    );
  });

  testWidgets('an L-shaped key leaves its notch to the nearest neighbour', (
    tester,
  ) async {
    final harness = await _pump(tester, _keymap('l-row', _lRow), height: 200);
    final lCell = _cell(tester, 'l');

    await tester.tapAt(Offset(lCell.right - 4, lCell.top + 4));
    await tester.pump();

    expect(
      harness.ofType(LayeredKeyboardEventType.keyTap).single.character,
      'b',
    );

    harness.events.clear();
    await tester.tapAt(Offset(lCell.left + 10, lCell.bottom - 10));
    await tester.pump();

    expect(
      harness.ofType(LayeredKeyboardEventType.keyTap).single.character,
      'l',
    );
  });

  testWidgets('the L notch does nothing when the policy is none', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      _keymap('l-row', _lRow),
      policy: KeyShapeHitPolicy.none,
      height: 200,
    );
    final lCell = _cell(tester, 'l');

    await tester.tapAt(Offset(lCell.right - 4, lCell.top + 4));
    await tester.pump();

    expect(harness.events, isEmpty);
  });

  testWidgets('a shaped key anchors its press popup to the shape', (
    tester,
  ) async {
    await _pump(tester, _keymap('circles', _circleGrid), showPressPopups: true);
    final cell = _cell(tester, 'a');
    final gesture = await tester.startGesture(cell.center);
    await tester.pump();

    final popup = tester.getRect(find.byType(KeyPopup));
    expect(popup.center.dx, moreOrLessEquals(cell.center.dx, epsilon: 1));
    expect(popup.bottom, lessThanOrEqualTo(cell.top + 1));

    await gesture.up();
    await tester.pump();
  });

  testWidgets('a shaped key paints a shape decoration and clips its '
      'content', (tester) async {
    await _pump(tester, _keymap('circles', _circleGrid));

    final decorations = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((container) => container.decoration)
        .whereType<ShapeDecoration>();
    expect(decorations, isNotEmpty);
    expect(find.byType(ClipPath), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plain rectangle keeps a box decoration', (tester) async {
    await _pump(tester, UsEnKeymap.standard);

    final decorations = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((container) => container.decoration)
        .whereType<ShapeDecoration>();
    expect(decorations, isEmpty);
  });

  testWidgets('a shaped key keeps its semantics and takes D-pad focus', (
    tester,
  ) async {
    await _pump(
      tester,
      _keymap('circles', _circleGrid),
      enableFocusNavigation: true,
    );
    final handle = tester.ensureSemantics();

    expect(find.semantics.byLabel('a'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, isNotNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, isNotNull);

    handle.dispose();
  });
}
