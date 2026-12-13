import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sensor_harness.dart';

/// [vector] turned [degrees] clockwise on screen.
Offset _turn(Offset vector, double degrees) {
  final radians = degrees * math.pi / 180;
  final cos = math.cos(radians);
  final sin = math.sin(radians);
  return Offset(
    vector.dx * cos - vector.dy * sin,
    vector.dx * sin + vector.dy * cos,
  );
}

/// A 2 by 2 cluster of keys turned 25 degrees about their shared centre.
const _cluster = CanvasNode(
  width: 4,
  height: 4,
  children: [
    CanvasChild(
      KeySlot('a'),
      x: 1,
      y: 1,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: Offset(2, 2),
    ),
    CanvasChild(
      KeySlot('b'),
      x: 2,
      y: 1,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: Offset(2, 2),
    ),
    CanvasChild(
      KeySlot('c'),
      x: 1,
      y: 2,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: Offset(2, 2),
    ),
    CanvasChild(
      KeySlot('d'),
      x: 2,
      y: 2,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: Offset(2, 2),
    ),
  ],
);

Keymap _clusterKeymap() => Keymap(
  name: 'rotated',
  defaultLayerName: 'default',
  layouts: const [KeyboardLayout('rotated', _cluster)],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'rotated',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
        'c': KeyBinding.character('c'),
        'd': KeyBinding.character('d'),
      },
    ),
  ],
);

Future<
  ({LayeredKeyboardController controller, List<LayeredKeyboardEvent> events})
>
_pump(
  WidgetTester tester, {
  required Keymap keymap,
  bool showPressPopups = false,
  bool enableFocusNavigation = false,
  KeyboardInteraction interaction = KeyboardInteraction.typing,
  ValueChanged<KeySelection>? onKeySelected,
  KeyMarks? marks,
  TextDirection textDirection = TextDirection.ltr,
}) async {
  final events = <LayeredKeyboardEvent>[];
  final controller = LayeredKeyboardController(
    keymap: keymap,
    onKeyEvent: events.add,
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: textDirection,
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 400,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
                interaction: interaction,
                onKeySelected: onKeySelected,
                marks: marks,
                behavior: KeyboardBehavior(
                  showPressPopups: showPressPopups,
                  enableFocusNavigation: enableFocusNavigation,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (controller: controller, events: events);
}

List<LayeredKeyboardEvent> _taps(List<LayeredKeyboardEvent> events) =>
    events.where((e) => e.type == LayeredKeyboardEventType.keyTap).toList();

Future<void> _tapAt(WidgetTester tester, Offset point) async {
  final gesture = await tester.startGesture(point);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

Keymap _singleKeyKeymap({
  required LayoutNode layout,
  required String slot,
  required KeyBinding binding,
}) => Keymap(
  name: 'rotated-single',
  defaultLayerName: 'default',
  layouts: [KeyboardLayout('rotated-single', layout)],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'rotated-single',
      bindings: {slot: binding},
    ),
  ],
);

void main() {
  group('hit testing a 25 degree cluster', () {
    testWidgets('a turned corner presses its key', (tester) async {
      final harness = await _pump(tester, keymap: _clusterKeymap());
      final centerA = tester.getCenter(find.text('a'));
      final centerB = tester.getCenter(find.text('b'));
      final unit = (centerB - centerA).distance;

      // Near a's turned top-right corner: inside the turned key, but
      // past its unrotated frame's bottom edge, so only the turn
      // explains the press.
      final corner = centerA + _turn(Offset(0.42 * unit, 0.42 * unit), 25);
      await _tapAt(tester, corner);

      final taps = _taps(harness.events);
      expect(taps, hasLength(1));
      expect(taps.single.character, 'a');
      expect(
        harness.events
            .where((e) => e.type == LayeredKeyboardEventType.keyDown)
            .length,
        1,
      );
      expect(
        harness.events
            .where((e) => e.type == LayeredKeyboardEventType.keyUp)
            .length,
        1,
      );
    });

    testWidgets('the gap between neighbours goes to the nearer key', (
      tester,
    ) async {
      final harness = await _pump(tester, keymap: _clusterKeymap());
      final centerA = tester.getCenter(find.text('a'));
      final centerB = tester.getCenter(find.text('b'));
      final unit = (centerB - centerA).distance;
      final direction = (centerB - centerA) / unit;

      // In the keycap gap on b's side of the shared edge.
      final gap = (centerA + centerB) / 2 + direction * (0.07 * unit);
      await _tapAt(tester, gap);

      final taps = _taps(harness.events);
      expect(taps, hasLength(1));
      expect(taps.single.character, 'b');
    });

    testWidgets('the later key wins where turned keys overlap', (tester) async {
      const layout = CanvasNode(
        width: 3,
        height: 3,
        children: [
          CanvasChild(KeySlot('a'), x: 1, y: 1, width: 1, height: 1),
          CanvasChild(
            KeySlot('b'),
            x: 1,
            y: 1,
            width: 1,
            height: 1,
            rotation: 45,
          ),
        ],
      );
      final harness = await _pump(
        tester,
        keymap: Keymap(
          name: 'overlap',
          defaultLayerName: 'default',
          layouts: const [KeyboardLayout('overlap', layout)],
          layers: [
            KeyboardLayer(
              name: 'default',
              layoutId: 'overlap',
              bindings: {
                'a': KeyBinding.character('a'),
                'b': KeyBinding.character('b'),
              },
            ),
          ],
        ),
      );
      expect(find.text('b'), findsOneWidget);

      final center = tester.getCenter(find.text('a'));
      final unit = tester.getSize(find.byType(LayeredKeyboardKey).first).width;

      await _tapAt(tester, center);
      await _tapAt(tester, center + Offset(0.42 * unit, -0.42 * unit));

      final taps = _taps(harness.events);
      expect(taps.map((tap) => tap.character), ['b', 'a']);
    });

    testWidgets('a corner outside a turned shape falls back to it', (
      tester,
    ) async {
      const layout = CanvasNode(
        width: 3,
        height: 3,
        children: [
          CanvasChild(
            KeySlot('a', shape: KeyShape.ellipse()),
            x: 1,
            y: 1,
            width: 1,
            height: 1,
            rotation: 45,
          ),
        ],
      );
      final harness = await _pump(
        tester,
        keymap: _singleKeyKeymap(
          layout: layout,
          slot: 'a',
          binding: KeyBinding.character('a'),
        ),
      );

      final center = tester.getCenter(find.text('a'));
      // The turned bounds are the cell's diagonal wide.
      final unit =
          tester.getSize(find.byType(LayeredKeyboardKey)).width /
          (2 * math.cos(math.pi / 4));
      // Inside the turned cell corner, outside the turned ellipse.
      final corner = center + _turn(Offset(0.45 * unit, 0.45 * unit), 45);
      await _tapAt(tester, corner);

      final taps = _taps(harness.events);
      expect(taps, hasLength(1));
      expect(taps.single.character, 'a');
    });
  });

  testWidgets('a slide down a key turned 90 degrees runs along the key', (
    tester,
  ) async {
    const layout = CanvasNode(
      width: 2,
      height: 2,
      children: [
        CanvasChild(
          KeySlot('e'),
          x: 0.5,
          y: 0.5,
          width: 1,
          height: 1,
          rotation: 90,
        ),
      ],
    );
    final key = KeyBinding.character(
      'e',
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
      ],
    );
    final harness = await _pump(
      tester,
      keymap: _singleKeyKeymap(layout: layout, slot: 'e', binding: key),
    );

    final center = tester.getCenter(find.text('e'));
    // The key's own down is the screen's left after a quarter turn.
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = _taps(harness.events);
    expect(taps, hasLength(1));
    expect(taps.single.alternate, key.alternates.first);
    expect(taps.single.character, 'é');
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyDown)
          .length,
      1,
    );
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );

    // A slide straight down the screen is across the turned key: it
    // picks no alternate.
    harness.events.clear();
    final across = await tester.startGesture(center);
    await tester.pump();
    await across.moveBy(const Offset(0, 30));
    await tester.pump();
    await across.up();
    await tester.pumpAndSettle();
    expect(
      _taps(harness.events).where((tap) => tap.alternate != null),
      isEmpty,
    );
  });

  testWidgets('a Backspace swipe on a key turned 30 degrees deletes a word', (
    tester,
  ) async {
    const layout = CanvasNode(
      width: 4,
      height: 2,
      children: [
        CanvasChild(
          KeySlot('backspace'),
          x: 1,
          y: 0.5,
          width: 2,
          height: 1,
          rotation: 30,
        ),
      ],
    );
    final harness = await _pump(
      tester,
      keymap: _singleKeyKeymap(
        layout: layout,
        slot: 'backspace',
        binding: const KeyBinding(action: KeyboardAction.backspace()),
      ),
    );

    final center = tester.getCenter(find.byType(LayeredKeyboardKey));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    // The key's own left, where its word swipe starts: up-left on screen.
    await gesture.moveBy(_turn(const Offset(-70, 0), 30));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = _taps(harness.events);
    expect(
      taps.where((tap) => tap.binding.action is DeleteWordAction),
      hasLength(1),
    );
    expect(taps.where((tap) => tap.binding.action is BackspaceAction), isEmpty);
    expect(
      harness.events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .length,
      1,
    );
  });

  testWidgets('the spacebar trackpad runs along a key turned 90 degrees', (
    tester,
  ) async {
    const layout = CanvasNode(
      width: 3,
      height: 2,
      children: [
        CanvasChild(
          KeySlot('space'),
          x: 0.5,
          y: 0.5,
          width: 2,
          height: 1,
          rotation: 90,
        ),
      ],
    );
    final harness = await _pump(
      tester,
      keymap: _singleKeyKeymap(
        layout: layout,
        slot: 'space',
        binding: const KeyBinding(action: KeyboardAction.space()),
      ),
    );

    final center = tester.getCenter(find.byType(LayeredKeyboardKey));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    // The key's own right is the screen's down after a quarter turn.
    await gesture.moveBy(const Offset(0, 25));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 25));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final taps = _taps(harness.events);
    expect(
      taps.where((tap) => tap.binding.action is ArrowRightAction),
      isNotEmpty,
    );
  });

  testWidgets('popups stay upright and on screen over a turned key', (
    tester,
  ) async {
    const layout = CanvasNode(
      width: 4,
      height: 4,
      children: [
        CanvasChild(
          KeySlot('e'),
          x: 1.5,
          y: 1.5,
          width: 1,
          height: 1,
          rotation: 25,
        ),
      ],
    );
    final key = KeyBinding.character(
      'e',
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
        KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
      ],
    );
    await _pump(
      tester,
      keymap: _singleKeyKeymap(layout: layout, slot: 'e', binding: key),
      showPressPopups: true,
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('e')));
    await tester.pump();
    final preview = find.byType(KeyPopup);
    expect(preview, findsOneWidget);
    final previewRect = tester.getRect(preview);
    final screen =
        Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
    expect(screen.contains(previewRect.topLeft), isTrue);
    expect(screen.contains(previewRect.bottomRight), isTrue);

    // Long press opens the alternates popup, still upright.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    final alternates = find.byType(AlternatePopup);
    expect(alternates, findsOneWidget);
    final popupRect = tester.getRect(alternates);
    expect(popupRect.width, greaterThan(popupRect.height));
    expect(screen.contains(popupRect.topLeft), isTrue);
    expect(screen.contains(popupRect.bottomRight), isTrue);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a floating sensor cuts turned keys without moving their touch', (
    tester,
  ) async {
    final keymap = Keymap(
      name: 'cut',
      defaultLayerName: 'default',
      layouts: const [
        KeyboardLayout(
          'cut',
          _cluster,
          floatingSensors: [
            FloatingSensor('stick', between: ['a', 'b', 'c', 'd']),
          ],
        ),
      ],
      sensors: const {'stick': PointingStickSensor()},
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'cut',
          bindings: {
            'a': KeyBinding.character('a'),
            'b': KeyBinding.character('b'),
            'c': KeyBinding.character('c'),
            'd': KeyBinding.character('d'),
          },
          sensorBindings: const {'stick': DirectionBinding.arrows()},
        ),
      ],
    );
    final harness = await _pump(tester, keymap: keymap);

    final centers = [
      tester.getCenter(find.text('a')),
      tester.getCenter(find.text('b')),
      tester.getCenter(find.text('c')),
      tester.getCenter(find.text('d')),
    ];
    final sensorCenter = centers.reduce((a, b) => a + b) / 4;
    final centerA = centers[0];
    final unit = (centers[1] - centerA).distance;

    // Inside the bite cut around the sensor, outside the sensor itself:
    // the touch still belongs to a, as a cutout never moves a touch area.
    final towardA = centerA - sensorCenter;
    final point = sensorCenter + towardA / towardA.distance * (0.31 * unit);
    await _tapAt(tester, point);

    final taps = _taps(harness.events);
    expect(taps, hasLength(1));
    expect(taps.single.character, 'a');
  });

  group('semantics and focus on a fan', () {
    // Three wide keys turned 45 degrees about one pivot, listed in
    // reverse: reading order by their turned centres is a, b, c.
    final fanLayout = CanvasNode.fitted(const [
      CanvasChild(
        KeySlot('c'),
        x: 4,
        y: 0,
        width: 2,
        height: 1,
        rotation: 45,
        pivot: Offset(0, 0),
        isLabelUpright: true,
      ),
      CanvasChild(
        KeySlot('b'),
        x: 2,
        y: 0,
        width: 2,
        height: 1,
        rotation: 45,
        pivot: Offset(0, 0),
        isLabelUpright: true,
      ),
      CanvasChild(
        KeySlot('a'),
        x: 0,
        y: 0,
        width: 2,
        height: 1,
        rotation: 45,
        pivot: Offset(0, 0),
        isLabelUpright: true,
      ),
    ], padding: 0.5);

    Keymap fanKeymap() => Keymap(
      name: 'fan',
      defaultLayerName: 'default',
      layouts: [KeyboardLayout('fan', fanLayout)],
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'fan',
          bindings: {
            'a': KeyBinding.character('a', label: 'A', semanticLabel: 'key-a'),
            'b': KeyBinding.character('b', label: 'B', semanticLabel: 'key-b'),
            'c': KeyBinding.character('c', label: 'C', semanticLabel: 'key-c'),
          },
        ),
      ],
    );

    testWidgets('semantics order and rects follow the turned bounds', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, keymap: fanKeymap(), enableFocusNavigation: true);

      final order = <String>[];
      void walk(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (const {'key-a', 'key-b', 'key-c'}.contains(data.label)) {
          order.add(data.label);
        }
        node.visitChildren((child) {
          walk(child);
          return true;
        });
      }

      walk(tester.getSemantics(find.byType(LayeredKeyboard)));
      expect(order, ['key-a', 'key-b', 'key-c']);

      final centerA = tester.getCenter(find.text('A'));
      final centerB = tester.getCenter(find.text('B'));
      final unit = (centerB - centerA).distance / 2;
      final rect = _globalSemanticsRect(
        tester.getSemantics(find.bySemanticsLabel('key-a')),
        tester.view.devicePixelRatio,
      );
      expect(rect.center.dx, closeTo(centerA.dx, 1));
      expect(rect.center.dy, closeTo(centerA.dy, 1));
      // A 2 by 1 key turned 45 degrees spans 3/sqrt(2) units each way.
      final expected = 3 / math.sqrt2 * unit;
      expect(rect.width, closeTo(expected, 2));
      expect(rect.height, closeTo(expected, 2));
      handle.dispose();
    });

    testWidgets('D-pad moves to the nearest turned centre below', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        keymap: fanKeymap(),
        enableFocusNavigation: true,
      );
      Focus.of(tester.element(find.text('A'))).requestFocus();
      await tester.pump();
      expect(harness.controller.focusedBinding?.semanticLabel, 'key-a');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(harness.controller.focusedBinding?.semanticLabel, 'key-b');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(harness.controller.focusedBinding?.semanticLabel, 'key-c');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(harness.controller.focusedBinding?.semanticLabel, 'key-b');
    });
  });

  testWidgets('a turned D-pad reads its own up', (tester) async {
    const layout = CanvasNode(
      width: 3,
      height: 3,
      children: [
        CanvasChild(
          SensorSlot('pad'),
          x: 0.5,
          y: 0.5,
          width: 2,
          height: 2,
          rotation: 90,
        ),
      ],
    );
    final harness = await pumpSensorKeyboard(
      tester,
      layout: const KeyboardLayout('pad', layout),
      controls: const {'pad': Control(DPadSensor(), DirectionBinding.arrows())},
    );
    final centre = sensorCenter(tester, 'pad');

    // The pad's own up is the screen's right after a quarter turn.
    final gesture = await tester.startGesture(centre + const Offset(30, 0));
    await tester.pump();
    await gesture.moveTo(centre + const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(centre + const Offset(-30, 0));
    await tester.pump();

    expect(harness.tappedActionsAfter(0), [
      const KeyboardAction.arrowUp(),
      const KeyboardAction.arrowRight(),
      const KeyboardAction.arrowDown(),
    ]);

    await gesture.up();
    await tester.pump();
  });

  testWidgets('select mode selects turned slots with their bounds', (
    tester,
  ) async {
    final selections = <KeySelection>[];
    final bound = KeyBinding.character('a');
    final keymap = Keymap(
      name: 'rotated-select',
      defaultLayerName: 'default',
      layouts: const [KeyboardLayout('rotated-select', _cluster)],
      layers: [
        KeyboardLayer(
          name: 'default',
          layoutId: 'rotated-select',
          // Only a is bound; b, c and d are empty slots to select.
          bindings: {'a': bound},
        ),
      ],
    );
    await _pump(
      tester,
      keymap: keymap,
      interaction: KeyboardInteraction.select,
      onKeySelected: selections.add,
      marks: KeyMarks({'a': const KeyMark.selected()}),
    );

    final semantics = tester.ensureSemantics();
    final centerA = tester.getCenter(find.text('a'));
    final centerB = tester.getCenter(find.bySemanticsLabel('b'));
    final unit = (centerB - centerA).distance;
    final diagonal =
        (math.cos(25 * math.pi / 180) + math.sin(25 * math.pi / 180)) * unit;

    await _tapAt(tester, centerA);
    // b has no widget at its centre in select mode beyond its slot;
    // tap where its turned corner lies.
    await _tapAt(
      tester,
      centerB + _turn(Offset(0.42 * unit, -0.42 * unit), 25),
    );

    expect(selections.map((s) => s.slotId), ['a', 'b']);
    for (final selection in selections) {
      expect(selection.bounds.width, closeTo(diagonal, 1));
      expect(selection.bounds.height, closeTo(diagonal, 1));
    }
    expect(selections.first.binding, bound);
    expect(selections.last.binding, isNull);
    semantics.dispose();
  });

  testWidgets('a turned cluster stays put in a right-to-left app', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      keymap: _clusterKeymap(),
      textDirection: TextDirection.rtl,
    );
    final centerA = tester.getCenter(find.text('a'));
    final centerB = tester.getCenter(find.text('b'));
    final unit = (centerB - centerA).distance;

    await _tapAt(tester, centerA + _turn(Offset(0.42 * unit, 0.42 * unit), 25));

    final taps = _taps(harness.events);
    expect(taps, hasLength(1));
    expect(taps.single.character, 'a');
  });

  testWidgets('true-unit sizing keeps a turned key’s proportions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KeymapView(
          keymap: _clusterKeymap(),
          theme: KeyboardTheme.materialLight,
          sizing: const KeyboardSizing.units(unitSize: 40),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // A 1u key turned 25 degrees spans (cos 25 + sin 25) units each way.
    final diagonal =
        (math.cos(25 * math.pi / 180) + math.sin(25 * math.pi / 180)) * 40;
    final size = tester.getSize(find.byType(LayeredKeyboardKey).first);
    expect(size.width, closeTo(diagonal, 1.5));
    expect(size.height, closeTo(diagonal, 1.5));
  });
}

/// [node]'s rectangle in global logical coordinates.
///
/// A node's rectangle is in its own coordinates and its transform maps
/// them into its parent's, up to the root, whose coordinates are
/// physical pixels; the composition is divided back by the device
/// pixel ratio.
Rect _globalSemanticsRect(SemanticsNode node, double devicePixelRatio) {
  var accumulated = Matrix4.identity();
  SemanticsNode? current = node;
  while (current != null) {
    final transform = current.transform;
    if (transform != null) {
      accumulated = transform.clone()..multiply(accumulated);
    }
    current = current.parent;
  }
  final transformed = MatrixUtils.transformRect(accumulated, node.rect);
  return Rect.fromLTRB(
    transformed.left / devicePixelRatio,
    transformed.top / devicePixelRatio,
    transformed.right / devicePixelRatio,
    transformed.bottom / devicePixelRatio,
  );
}
