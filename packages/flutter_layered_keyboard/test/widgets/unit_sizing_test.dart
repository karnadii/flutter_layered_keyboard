import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _proportionsKeymap() => Keymap(
  name: 'units',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        KeyBinding.character('a'),
        RowSpan(KeyBinding.character('b'), 1.25),
        RowSpan(KeyBinding.character('c'), 1.5),
        RowSpan(KeyBinding.character('d'), 2.25),
      ],
    ]),
  ],
);

Future<LayeredKeyboardController> _pumpUnits(
  WidgetTester tester, {
  required Keymap keymap,
  required KeyboardSizing sizing,
  double width = 400,
  double? height,
  KeyboardInteraction interaction = KeyboardInteraction.display,
  List<LayeredKeyboardEvent>? events,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  if (events != null) controller.addKeyEventListener(events.add);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          height: height,
          child: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            feedback: KeyboardFeedback.none,
            sizing: sizing,
            interaction: interaction,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Size _keySize(WidgetTester tester, int index) =>
    tester.getSize(find.byType(LayeredKeyboardKey).at(index));

Rect _bodyRect(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('layered-keyboard-body')));

/// The body's left edge inside the centred box of [width] the tester
/// view (800 wide by default) gives the keyboard.
double _bodyLeftInBox(WidgetTester tester, double width) =>
    _bodyRect(tester).left - (800 - width) / 2;

Rect _keycapRect(WidgetTester tester, int index) {
  final keycap = find.descendant(
    of: find.byType(LayeredKeyboardKey).at(index),
    matching: find.byType(AnimatedContainer),
  );
  return tester.getRect(keycap.first);
}

void main() {
  test('a units sizing copies as a units sizing', () {
    const UnitKeyboardSizing sizing = UnitKeyboardSizing(unitSize: 40);
    expect(sizing, isA<UnitKeyboardSizing>());
    expect(const KeyboardSizing.stretched(), isA<StretchedKeyboardSizing>());

    final copied = sizing.copyWith(spacing: 0.1);
    expect(copied, isA<UnitKeyboardSizing>());
    expect(copied.unitSize, 40);
    expect(copied.spacing, 0.1);
    expect(sizing.copyWith(unitSize: null).unitSize, isNull);
    expect(
      sizing.copyWith(unitSize: null).overflow,
      KeyboardUnitOverflow.scale,
    );
  });

  group('true-unit sizing', () {
    testWidgets('1u is square and wider keys are exact multiples', (
      tester,
    ) async {
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(unitSize: 40, spacing: 0.1),
      );

      expect(_keySize(tester, 0), const Size(40, 40));
      expect(_keySize(tester, 1).width, closeTo(50, 0.5));
      expect(_keySize(tester, 1).height, closeTo(40, 0.5));
      expect(_keySize(tester, 2).width, closeTo(60, 0.5));
      expect(_keySize(tester, 3).width, closeTo(90, 0.5));

      final body = _bodyRect(tester);
      expect(body.width, closeTo(240, 0.5));
      expect(body.height, closeTo(40, 0.5));
      // Centred in the 400-wide space, never stretched to fill it.
      expect(_bodyLeftInBox(tester, 400), closeTo(80, 0.5));
    });

    testWidgets('the aspect ratio sets the height of 1u', (tester) async {
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(unitSize: 40, unitAspectRatio: 0.95),
      );

      expect(_keySize(tester, 0).width, closeTo(40, 0.5));
      expect(_keySize(tester, 0).height, closeTo(38, 0.5));
      expect(_bodyRect(tester).height, closeTo(38, 0.5));
    });

    testWidgets('fitting the width divides the space by the units', (
      tester,
    ) async {
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(),
        width: 300,
      );

      expect(_keySize(tester, 0).width, closeTo(50, 0.5));
      expect(_bodyRect(tester).width, closeTo(300, 0.5));
    });

    testWidgets('the maximum unit size leaves the keyboard narrower', (
      tester,
    ) async {
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(),
        width: 400,
      );

      // 400 / 6 units would be over the 64 maximum.
      expect(_keySize(tester, 0).width, closeTo(64, 0.5));
      expect(_bodyRect(tester).width, closeTo(384, 0.5));
      expect(_bodyLeftInBox(tester, 400), closeTo(8, 0.5));
    });

    testWidgets('scale shrinks below the minimum unit to fit', (tester) async {
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(unitSize: 40),
        width: 120,
      );

      expect(_keySize(tester, 0).width, closeTo(20, 0.5));
      expect(_bodyRect(tester).width, closeTo(120, 0.5));
    });

    testWidgets('scroll keeps the minimum unit and scrolls sideways', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(
          overflow: KeyboardUnitOverflow.scroll,
        ),
        width: 120,
        interaction: KeyboardInteraction.typing,
        events: events,
      );

      expect(_keySize(tester, 0).width, closeTo(24, 0.5));
      final body = _bodyRect(tester);
      expect(body.width, closeTo(144, 0.5));

      final firstBefore = tester.getTopLeft(find.text('a'));
      await tester.dragFrom(
        tester.getCenter(find.text('a')),
        const Offset(-80, 0),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('a')).dx,
        lessThan(firstBefore.dx - 20),
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
      );
    });

    testWidgets('spacing is a fraction of the unit and scales with it', (
      tester,
    ) async {
      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(unitSize: 20, spacing: 0.1),
        width: 200,
      );
      final smallGap =
          _keycapRect(tester, 1).left - _keycapRect(tester, 0).right;
      final smallFont = tester
          .widget<Text>(find.text('a').first)
          .style!
          .fontSize!;

      await _pumpUnits(
        tester,
        keymap: _proportionsKeymap(),
        sizing: const KeyboardSizing.units(unitSize: 40, spacing: 0.1),
        width: 400,
      );
      final largeGap =
          _keycapRect(tester, 1).left - _keycapRect(tester, 0).right;
      final largeFont = tester
          .widget<Text>(find.text('a').first)
          .style!
          .fontSize!;

      expect(smallGap, closeTo(2, 0.5));
      expect(largeGap, closeTo(4, 0.5));
      expect(largeFont / smallFont, closeTo(2, 0.01));
    });

    testWidgets('LayeredKeyboardInput passes a units sizing through', (
      tester,
    ) async {
      final textController = TextEditingController();
      addTearDown(textController.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => LayeredKeyboardInput(
            resolveKeymap: (_, _) => _proportionsKeymap(),
            sizing: const KeyboardSizing.units(unitSize: 40),
            footer: const SizedBox.shrink(),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 400,
                child: EditableText(
                  controller: textController,
                  focusNode: focusNode,
                  style: const TextStyle(color: Color(0xFF000000)),
                  cursorColor: const Color(0xFF000000),
                  backgroundCursorColor: const Color(0xFFFFFFFF),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(EditableText));
      await tester.pumpAndSettle();

      expect(_keySize(tester, 0), const Size(40, 40));
      expect(_bodyRect(tester).width, closeTo(240, 0.5));
      expect(_bodyRect(tester).height, closeTo(40, 0.5));
    });

    testWidgets('an ordinary sizing is unchanged by units fields', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: _proportionsKeymap(),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 300,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
                sizing: const KeyboardSizing.stretched(height: 120),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The row fills the width and the explicit height, stretched:
      // the first of six flex shares is about a sixth of 300.
      expect(_keySize(tester, 0).width, closeTo(50, 1));
      expect(_bodyRect(tester).width, closeTo(300, 0.5));
      expect(_bodyRect(tester).height, closeTo(120, 0.5));
    });

    testWidgets('horizontal scroll cancels presses on pinned rows', (
      tester,
    ) async {
      final keymap = Keymap(
        name: 'pinned-scroll',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', const [
            [
              KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
              KeyBinding(action: KeyboardAction.character('b'), label: 'b'),
              KeyBinding(action: KeyboardAction.character('c'), label: 'c'),
              KeyBinding(action: KeyboardAction.character('d'), label: 'd'),
              KeyBinding(action: KeyboardAction.character('e'), label: 'e'),
              KeyBinding(action: KeyboardAction.character('f'), label: 'f'),
            ],
            [
              KeyBinding(action: KeyboardAction.character('p'), label: 'p'),
              KeyBinding(action: KeyboardAction.character('q'), label: 'q'),
              KeyBinding(action: KeyboardAction.character('r'), label: 'r'),
              KeyBinding(action: KeyboardAction.character('s'), label: 's'),
              KeyBinding(action: KeyboardAction.character('t'), label: 't'),
              KeyBinding(action: KeyboardAction.character('u'), label: 'u'),
            ],
          ], pinnedRowCount: 1),
        ],
      );
      final events = <LayeredKeyboardEvent>[];
      await _pumpUnits(
        tester,
        keymap: keymap,
        sizing: const KeyboardSizing.units(
          overflow: KeyboardUnitOverflow.scroll,
        ),
        width: 100,
        interaction: KeyboardInteraction.typing,
        events: events,
      );

      // Dragging from a pinned-row key scrolls sideways and cancels its tap.
      await tester.dragFrom(
        tester.getCenter(find.text('p')),
        const Offset(-60, 0),
      );
      await tester.pumpAndSettle();

      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyTap),
        isEmpty,
      );
    });
  });
}
