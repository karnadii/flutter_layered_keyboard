import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A vertical alternates popup is one column that opens above its key, or
/// below it at the top edge, and selects by physical finger position in every
/// text direction.
void main() {
  const screenWidth = 400.0;
  const screenHeight = 800.0;
  const keySize = Size(36.0, 52.0);
  const keyOffset = Offset(182.0, 700.0);

  PopupGeometry verticalGeometry({
    int itemCount = 4,
    Offset offset = keyOffset,
    Size size = keySize,
  }) {
    return PopupGeometry(
      keySize: size,
      keyGlobalOffset: offset,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      itemCount: itemCount,
      orientation: AlternatePopupOrientation.vertical,
    );
  }

  const alternates = [
    KeyAlternate(action: KeyboardAction.character('a'), label: 'a'),
    KeyAlternate(action: KeyboardAction.character('b'), label: 'b'),
    KeyAlternate(action: KeyboardAction.character('c'), label: 'c'),
    KeyAlternate(action: KeyboardAction.character('d'), label: 'd'),
  ];

  group('vertical geometry', () {
    test('lays the items out as one column', () {
      final geometry = verticalGeometry();
      expect(geometry.isVertical, isTrue);
      expect(geometry.itemsPerRow, 1);
      expect(geometry.rowCount, 4);
    });

    test('opens above the key and grows upward when there is room', () {
      final geometry = verticalGeometry();
      expect(
        geometry.topPosition + geometry.popupHeight,
        lessThanOrEqualTo(keyOffset.dy),
      );
      expect(geometry.topPosition, greaterThanOrEqualTo(8.0));
    });

    test('flips below the key at the top edge', () {
      final geometry = verticalGeometry(offset: const Offset(182.0, 20.0));
      expect(
        geometry.topPosition,
        greaterThanOrEqualTo(20.0 + keySize.height),
        reason: 'no room above means the column opens below the key',
      );
      expect(
        geometry.topPosition + geometry.popupHeight,
        lessThanOrEqualTo(screenHeight - 8.0),
      );
    });

    test('stays inside the screen when neither side has room', () {
      final geometry = verticalGeometry(
        itemCount: 8,
        offset: const Offset(182.0, 380.0),
        size: const Size(36.0, 52.0),
      );
      expect(geometry.topPosition, greaterThanOrEqualTo(8.0));
      expect(
        geometry.topPosition + geometry.popupHeight,
        lessThanOrEqualTo(screenHeight - 8.0),
      );
    });

    test('the first alternate sits nearest the key when opened above', () {
      final geometry = verticalGeometry();
      final dx =
          geometry.leftPosition -
          keyOffset.dx +
          geometry.popupPadding +
          geometry.itemSize / 2;
      final top = geometry.topPosition - keyOffset.dy;
      for (var i = 0; i < 4; i++) {
        // Row 0 is the top of the column, so alternate i is (rows - 1 - i).
        final row = geometry.rowCount - 1 - i;
        final dy =
            top +
            geometry.popupPadding +
            row * geometry.itemSize +
            geometry.itemSize / 2;
        expect(
          geometry.computeHighlightedIndex(Offset(dx, dy)),
          i,
          reason: 'alternate $i must be the ${i + 1}th cell from the key',
        );
      }
    });

    test('the first alternate sits nearest the key when opened below', () {
      final geometry = verticalGeometry(offset: const Offset(182.0, 20.0));
      final dx =
          geometry.leftPosition -
          182.0 +
          geometry.popupPadding +
          geometry.itemSize / 2;
      final top = geometry.topPosition - 20.0;
      for (var i = 0; i < 4; i++) {
        final dy =
            top +
            geometry.popupPadding +
            i * geometry.itemSize +
            geometry.itemSize / 2;
        expect(geometry.computeHighlightedIndex(Offset(dx, dy)), i);
      }
    });

    test('a per-key pivot is placed nearest the key', () {
      final geometry = PopupGeometry(
        keySize: keySize,
        keyGlobalOffset: keyOffset,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        itemCount: 3,
        pivotIndex: 1,
        orientation: AlternatePopupOrientation.vertical,
      );
      final order = geometry.itemOrder;
      expect(order.last, 1, reason: 'the pivot is the bottom row above');
    });
  });

  group('vertical popup widget', () {
    testWidgets('draws the cells in one column', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                AlternatePopup(
                  alternates: alternates,
                  highlightedIndex: 0,
                  theme: KeyboardThemes.materialLight,
                  keyGlobalOffset: keyOffset,
                  keySize: keySize,
                  orientation: AlternatePopupOrientation.vertical,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final centers = [
        for (var i = 0; i < alternates.length; i++)
          tester.getCenter(find.byKey(Key('alternate_$i'))),
      ];
      expect(centers.map((o) => o.dx).toSet().length, 1);
      expect(centers.map((o) => o.dy).toSet().length, alternates.length);
      // Visible order runs top to bottom, so the nearest choice is lowest.
      expect(centers.first.dy, greaterThan(centers.last.dy));
    });

    testWidgets('exposes button semantics and a tap action', (tester) async {
      final selected = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                AlternatePopup(
                  alternates: alternates,
                  highlightedIndex: 0,
                  theme: KeyboardThemes.materialLight,
                  keyGlobalOffset: keyOffset,
                  keySize: keySize,
                  orientation: AlternatePopupOrientation.vertical,
                  onAlternateSelected: selected.add,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();

      expect(find.semantics.byLabel('a'), findsOneWidget);
      expect(find.semantics.byLabel('d'), findsOneWidget);
      tester.semantics.tap(find.semantics.byLabel('c'));
      await tester.pump();
      expect(selected, [2]);
      handle.dispose();
    });

    testWidgets('collapses its entrance animation when animations are '
        'disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(400, 800), disableAnimations: true),
            child: Scaffold(
              body: Stack(
                children: [
                  AlternatePopup(
                    alternates: alternates,
                    highlightedIndex: 0,
                    theme: KeyboardThemes.materialLight,
                    keyGlobalOffset: keyOffset,
                    keySize: keySize,
                    orientation: AlternatePopupOrientation.vertical,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final tweens = tester.widgetList<TweenAnimationBuilder<double>>(
        find.byWidgetPredicate((widget) => widget is TweenAnimationBuilder),
      );
      expect(tweens, isNotEmpty);
      expect(
        tweens.map((tween) => tween.duration),
        everyElement(Duration.zero),
      );
    });
  });

  group('vertical selection in a keyboard', () {
    KeyboardKeymap keymap({
      KeyBinding? owner,
      List<KeyboardLayer>? extraLayers,
    }) {
      return KeyboardKeymap(
        name: 'vertical',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [
              owner ??
                  const KeyBinding(
                    action: KeyboardAction.character('e'),
                    label: 'e',
                    alternates: alternates,
                  ),
            ],
          ]),
          ...?extraLayers,
        ],
      );
    }

    Future<LayeredKeyboardController> pumpKeyboard(
      WidgetTester tester, {
      required KeyboardKeymap map,
      required List<LayeredKeyboardEvent> events,
      AlternatePopupOrientation orientation =
          AlternatePopupOrientation.vertical,
      TextDirection direction = TextDirection.ltr,
    }) async {
      final controller = LayeredKeyboardController(
        keymap: map,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              Directionality(textDirection: direction, child: child!),
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              behavior: KeyboardBehavior(
                showPressPopups: false,
                alternatePopupOrientation: orientation,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('RTL app selects the cell physically under the finger', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      await pumpKeyboard(
        tester,
        map: keymap(),
        events: events,
        direction: TextDirection.rtl,
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      final target = tester.getCenter(find.byKey(const Key('alternate_2')));
      await gesture.moveTo(target);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(taps, hasLength(1));
      expect(taps.single.alternate, alternates[2]);
    });

    testWidgets('a per-key orientation overrides the keyboard default', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      await pumpKeyboard(
        tester,
        map: keymap(
          owner: const KeyBinding(
            action: KeyboardAction.character('e'),
            label: 'e',
            alternates: alternates,
            alternatePopupOrientation: AlternatePopupOrientation.vertical,
          ),
        ),
        events: events,
        orientation: AlternatePopupOrientation.horizontal,
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('e')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final centers = [
        for (var i = 0; i < alternates.length; i++)
          tester.getCenter(find.byKey(Key('alternate_$i'))),
      ];
      expect(centers.map((o) => o.dx).toSet().length, 1);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    for (final orientation in AlternatePopupOrientation.values) {
      testWidgets(
        'a layer-switch alternate works from a ${orientation.name} popup',
        (tester) async {
          final events = <LayeredKeyboardEvent>[];
          final layerAlternate = const KeyAlternate(
            action: KeyboardAction.layerTo('symbols'),
            label: 'SYM',
          );
          final controller = await pumpKeyboard(
            tester,
            map: keymap(
              owner: KeyBinding(
                action: const KeyboardAction.character('e'),
                label: 'e',
                alternates: [layerAlternate],
              ),
              extraLayers: [
                KeyboardLayer.rows('symbols', [
                  [
                    const KeyBinding(
                      action: KeyboardAction.character('!'),
                      label: '!',
                    ),
                  ],
                ]),
              ],
            ),
            events: events,
            orientation: orientation,
          );

          final gesture = await tester.startGesture(
            tester.getCenter(find.text('e')),
          );
          await tester.pump(const Duration(milliseconds: 400));
          final target = tester.getCenter(find.byKey(const Key('alternate_0')));
          await gesture.moveTo(target);
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();

          expect(controller.currentLayerName, 'symbols');
          final taps = events
              .where((e) => e.type == LayeredKeyboardEventType.keyTap)
              .toList();
          expect(taps, hasLength(1));
          expect(taps.single.alternate, layerAlternate);
        },
      );

      testWidgets(
        'a custom-action alternate works from a ${orientation.name} popup',
        (tester) async {
          final events = <LayeredKeyboardEvent>[];
          final customAlternate = const KeyAlternate(
            action: KeyboardAction.custom('launch'),
            label: 'Go',
          );
          await pumpKeyboard(
            tester,
            map: keymap(
              owner: KeyBinding(
                action: const KeyboardAction.character('e'),
                label: 'e',
                alternates: [customAlternate],
              ),
            ),
            events: events,
            orientation: orientation,
          );

          final gesture = await tester.startGesture(
            tester.getCenter(find.text('e')),
          );
          await tester.pump(const Duration(milliseconds: 400));
          final target = tester.getCenter(find.byKey(const Key('alternate_0')));
          await gesture.moveTo(target);
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();

          final taps = events
              .where((e) => e.type == LayeredKeyboardEventType.keyTap)
              .toList();
          expect(taps, hasLength(1));
          expect(taps.single.alternate, customAlternate);
          expect(taps.single.alternate!.action, isA<CustomAction>());
        },
      );
    }
  });
}
