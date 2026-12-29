import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/radial_menu_geometry.dart';
import 'package:flutter_layered_keyboard/src/widgets/sensor_painters.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';
import 'sensor_harness.dart';

const _pad = 'radial';

const _layout = KeyboardLayout(
  'sensors',
  RowNode([LayoutChild.flex(SensorSlot(_pad), 1)]),
);

const _items = [
  RadialMenuItem(action: KeyboardAction.character('a'), label: 'A'),
  RadialMenuItem(action: KeyboardAction.character('b'), label: 'B'),
  RadialMenuItem(action: KeyboardAction.character('c'), label: 'C'),
];

final _menuKey = LayeredKeyboardWidgetKeys.radialMenu;

Future<SensorHarness> _pump(
  WidgetTester tester, {
  Control sensor = const Control(RadialMenuSensor(), RadialMenuBinding(_items)),
  KeyboardFeedback feedback = KeyboardFeedback.none,
  KeyboardLayout layout = _layout,
  double textScale = 1,
  bool disableAnimations = false,
}) => pumpSensorKeyboard(
  tester,
  layout: layout,
  controls: {_pad: sensor},
  feedback: feedback,
  textScale: textScale,
  disableAnimations: disableAnimations,
);

Finder _item(int index) =>
    find.byKey(LayeredKeyboardWidgetKeys.radialMenuItem(index));

void main() {
  group('radial menu sensor', () {
    testWidgets('a flick opens the arc and the lift sends the item', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      expect(find.byKey(_menuKey), findsNothing);

      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();
      expect(find.byKey(_menuKey), findsOneWidget);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isTrue);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.character('b'),
      ]);
      expect(find.byKey(_menuKey), findsNothing);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);
    });

    testWidgets('a hold opens the arc and a centre lift cancels', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump(const Duration(milliseconds: 310));
      expect(find.byKey(_menuKey), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.tappedActionsAfter(0), isEmpty);
      expect(find.byKey(_menuKey), findsNothing);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);
    });

    testWidgets('a hold then a slide picks the item', (tester) async {
      final harness = await _pump(tester);
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump(const Duration(milliseconds: 310));
      // Up-left points at the first item.
      await gesture.moveBy(const Offset(-60, -20));
      await tester.pump();

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.character('a'),
      ]);
    });

    testWidgets('the dead zone and the outside of the arc highlight nothing', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = sensorCenter(tester, _pad);

      var gesture = await tester.startGesture(centre);
      await tester.pump(const Duration(milliseconds: 310));
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.tappedActionsAfter(0), isEmpty);

      final mark = harness.keyEvents.length;
      gesture = await tester.startGesture(centre);
      await tester.pump(const Duration(milliseconds: 310));
      // Straight down is outside the upward half circle.
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.keyEventsAfter(mark), isEmpty);
    });

    testWidgets('a layer action switches layers', (tester) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          RadialMenuSensor(),
          RadialMenuBinding([
            RadialMenuItem(
              action: KeyboardAction.layerTo('plain'),
              label: 'Plain',
            ),
            RadialMenuItem(action: KeyboardAction.character('x'), label: 'X'),
          ]),
        ),
      );
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.controller.currentLayerName, 'plain');
    });

    testWidgets('a custom action reaches the host', (tester) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          RadialMenuSensor(),
          RadialMenuBinding([
            RadialMenuItem(
              action: KeyboardAction.custom('copy'),
              label: 'Copy',
            ),
            RadialMenuItem(action: KeyboardAction.character('x'), label: 'X'),
          ]),
        ),
      );
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.custom('copy'),
      ]);
    });

    testWidgets('the dim is released when the sensor is removed mid-gesture', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isTrue);

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(sensorBox(_pad), findsNothing);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);
      expect(find.byKey(_menuKey), findsNothing);

      expect(harness.engineFor(_pad)?.hasContacts, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.tappedActionsAfter(0), isEmpty);
      expect(harness.engineFor(_pad)!.isSequenceActive, isFalse);
    });

    testWidgets('the dim is released when the keyboard is disposed', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: layeredSensorKeymap(
          _layout,
          const {_pad: RadialMenuSensor()},
          [
            sensorLayer('default', const {_pad: RadialMenuBinding(_items)}),
          ],
        ),
      );
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
        ),
      );

      final gesture = await tester.startGesture(sensorCenter(tester, _pad));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();
      expect(KeyboardRuntime.of(controller).shouldDim, isTrue);
      expect(find.byKey(_menuKey), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(KeyboardRuntime.of(controller).shouldDim, isFalse);
      expect(
        KeyboardRuntime.of(
              controller,
            ).sensorEngines.engineFor(_pad)?.hasContacts ??
            false,
        isFalse,
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        KeyboardRuntime.of(
              controller,
            ).sensorEngines.engineFor(_pad)?.hasContacts ??
            false,
        isFalse,
      );
    });

    testWidgets('screen readers trigger items without focus', (tester) async {
      final harness = await _pump(tester);
      final handle = tester.ensureSemantics();
      final semantics = find.descendant(
        of: sensorBox(_pad),
        matching: find.byType(Semantics),
      );
      final node = tester.getSemantics(semantics);
      final data = node.getSemanticsData();
      final actionIds = data.customSemanticsActionIds ?? const <int>[];
      final labels = actionIds
          .map(CustomSemanticsAction.getAction)
          .map((action) => action?.label)
          .toSet();

      expect(data.label, 'Radial menu');
      expect(labels, containsAll(['A', 'B', 'C']));
      expect(data.hasAction(SemanticsAction.focus), isFalse);

      final bId = actionIds.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)?.label == 'B',
      );
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.customAction,
        bId,
      );
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.character('b'),
      ]);

      handle.dispose();
    });

    testWidgets('item labels follow text scaling', (tester) async {
      await _pump(tester, textScale: 2);
      final centre = sensorCenter(tester, _pad);
      final gesture = await tester.startGesture(centre);
      await tester.pump(const Duration(milliseconds: 310));

      final label = tester.widget<Text>(
        find.descendant(of: _item(0), matching: find.byType(Text)),
      );
      expect(label.style?.fontSize, const TextScaler.linear(2).scale(12));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('reduced motion drops the open animation', (tester) async {
      await _pump(tester, disableAnimations: true);
      final centre = sensorCenter(tester, _pad);
      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();

      final opacities = tester
          .widgetList<Opacity>(
            find.descendant(
              of: find.byKey(_menuKey),
              matching: find.byType(Opacity),
            ),
          )
          .map((opacity) => opacity.opacity);
      expect(opacities, isNotEmpty);
      expect(opacities, everyElement(1.0));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('records the open and highlight feedback', (tester) async {
      final feedback = RecordingFeedback();
      await _pump(tester, feedback: feedback);
      final centre = sensorCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();
      expect(feedback.types, contains(KeyboardFeedbackType.longPress));

      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(feedback.types, contains(KeyboardFeedbackType.alternateHover));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('radial menu model', () {
    test('items, sensors and bindings compare by value', () {
      expect(
        const RadialMenuItem(action: KeyboardAction.character('a'), label: 'A'),
        const RadialMenuItem(action: KeyboardAction.character('a'), label: 'A'),
      );
      expect(
        const RadialMenuItem(action: KeyboardAction.character('a')),
        isNot(const RadialMenuItem(action: KeyboardAction.character('b'))),
      );
      expect(
        RadialMenuBinding(List.of(_items)),
        const RadialMenuBinding(_items),
      );
      expect(
        const RadialMenuSensor(radius: 80),
        isNot(const RadialMenuSensor()),
      );
    });

    test('rejects empty, oversized and non-finite options', () {
      const empty = RadialMenuBinding([]);
      expect(empty.validate, throwsArgumentError);
      expect(
        RadialMenuBinding(
          List.generate(
            RadialMenuBinding.maxItems + 1,
            (i) => RadialMenuItem(action: KeyboardAction.character('$i')),
          ),
        ).validate,
        throwsArgumentError,
      );
      expect(
        layeredSensorKeymap(
          _layout,
          const {_pad: RadialMenuSensor()},
          [
            sensorLayer('default', const {_pad: empty}),
          ],
        ).validate,
        throwsArgumentError,
      );
      for (final sensor in const [
        RadialMenuSensor(sweepAngle: 0),
        // An angle in radians, as it was before, is far too small.
        RadialMenuSensor(sweepAngle: 3.14),
        RadialMenuSensor(sweepAngle: 361),
        RadialMenuSensor(sweepAngle: double.nan),
        RadialMenuSensor(radius: double.infinity),
        RadialMenuSensor(deadZone: -1),
        RadialMenuSensor(openThreshold: double.nan),
      ]) {
        expect(sensor.validate, throwsArgumentError, reason: '$sensor');
      }
    });
  });

  group('radial menu geometry', () {
    const host = Rect.fromLTWH(0, 0, 400, 400);

    RadialMenuGeometry geometryAt(
      Offset down, {
      int itemCount = 5,
      double sweepAngle = 3.141592653589793,
    }) => RadialMenuGeometry(
      downPosition: down,
      popupRect: host,
      topInset: 0,
      itemCount: itemCount,
      sweepAngle: sweepAngle,
      radius: 96,
      itemSize: 48,
    );

    test('opens upward with room above and flips near the top', () {
      expect(geometryAt(const Offset(200, 300)).isFlipped, isFalse);
      final flipped = geometryAt(const Offset(200, 20));
      expect(flipped.isFlipped, isTrue);
      // Straight below the centre is the middle item once flipped.
      expect(flipped.highlightedIndex(const Offset(200, 120), deadZone: 16), 2);
    });

    test('keeps every item box inside the host', () {
      for (final down in const [
        Offset(2, 2),
        Offset(398, 2),
        Offset(2, 398),
        Offset(398, 398),
      ]) {
        final geometry = geometryAt(down);
        for (var i = 0; i < 5; i++) {
          final rect = geometry.rectOf(i);
          expect(host.contains(rect.topLeft), isTrue, reason: '$down $i');
          expect(
            host.contains(rect.bottomRight - const Offset(0.1, 0.1)),
            isTrue,
            reason: '$down $i',
          );
        }
      }
    });

    test('highlights the nearest item by angle, outside the dead zone', () {
      final geometry = geometryAt(const Offset(200, 300));
      expect(
        geometry.highlightedIndex(const Offset(200, 290), deadZone: 16),
        -1,
      );
      // Straight up is the middle item of five.
      expect(
        geometry.highlightedIndex(const Offset(200, 240), deadZone: 16),
        2,
      );
      // Far left is the first item.
      expect(
        geometry.highlightedIndex(const Offset(100, 300), deadZone: 16),
        0,
      );
      // Straight down is outside the arc.
      expect(
        geometry.highlightedIndex(const Offset(200, 380), deadZone: 16),
        -1,
      );
    });
  });

  group('radial menu button', () {
    RadialMenuButtonPainter button(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<RadialMenuButtonPainter>()
        .single;

    testWidgets('shows the icon and label of the sensor', (tester) async {
      await _pump(
        tester,
        sensor: const Control(
          RadialMenuSensor(icon: KeyboardIcons.search, label: 'Edit'),
          RadialMenuBinding(_items),
        ),
      );

      expect(button(tester).glyph, (icon: KeyboardIcons.search, label: 'Edit'));
      expect(button(tester).style, RadialMenuButtonStyle.fan);
    });

    testWidgets('a binding shows its own label instead', (tester) async {
      await _pump(
        tester,
        sensor: const Control(
          RadialMenuSensor(icon: KeyboardIcons.search),
          RadialMenuBinding(_items, label: 'Fn'),
        ),
      );

      expect(button(tester).glyph, (icon: null, label: 'Fn'));
    });

    testWidgets('opens between two keys and as a key', (tester) async {
      final places = {
        RadialMenuButtonStyle.round: UsEnKeymap.standard.withFloatingSensor(
          const FloatingSensor(_pad, between: ['g', 'v']),
          const RadialMenuSensor(),
          binding: const RadialMenuBinding(_items),
        ),
        RadialMenuButtonStyle.key: Keymap(
          name: 'key',
          defaultLayerName: 'default',
          sensors: const {_pad: RadialMenuSensor()},
          layers: [
            KeyboardLayer.rows(
              'default',
              [
                [
                  KeyBinding.character('x'),
                  const RowSensor(_pad),
                  KeyBinding.character('y'),
                ],
              ],
              sensorBindings: const {_pad: RadialMenuBinding(_items)},
            ),
          ],
        ),
      };
      for (final MapEntry(key: style, value: keymap) in places.entries) {
        final harness = await pumpKeymap(tester, keymap);
        expect(button(tester).style, style);

        final gesture = await tester.startGesture(sensorCenter(tester, _pad));
        await gesture.moveBy(const Offset(0, -50));
        await tester.pump();
        expect(find.byKey(_menuKey), findsOneWidget);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          harness.events
              .where((event) => event.type == LayeredKeyboardEventType.keyTap)
              .map((event) => event.character),
          ['b'],
        );
      }
    });
  });
}
