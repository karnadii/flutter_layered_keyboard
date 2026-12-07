import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_container.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Real-IME UX features', () {
    testWidgets('tapping inside visual keycap gap still hits the cell', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final keymap = KeyboardKeymap(
        name: 'gap-hit',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            rows: [
              [KeyDefinition.char('a'), KeyDefinition.char('b')],
            ],
          ),
        },
      );
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: KeyboardThemes.gboardLight.copyWith(
                horizontalKeySpacing: 16,
                verticalKeySpacing: 16,
              ),
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final keyCell = find.byWidgetPredicate(
        (w) => w is LayeredKeyboardKey && w.definition.label == 'a',
      );
      final rect = tester.getRect(keyCell);
      // Tap 2px inside the outer cell margin (outside the painted keycap).
      await tester.tapAt(Offset(rect.left + 2, rect.top + 2));
      await tester.pump();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(taps, hasLength(1));
      expect(taps.single.character, 'a');
    });

    testWidgets('TextInputAction adapts Enter icon & semantics', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);

      Future<void> pumpWithAction(TextInputAction action) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LayeredKeyboard(
                controller: controller,
                textInputAction: action,
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpWithAction(TextInputAction.search);
      expect(find.byIcon(KeyboardIcons.search), findsOneWidget);

      await pumpWithAction(TextInputAction.send);
      expect(find.byIcon(KeyboardIcons.send), findsOneWidget);

      await pumpWithAction(TextInputAction.done);
      expect(find.byIcon(KeyboardIcons.done), findsOneWidget);
    });

    testWidgets('toolbar, spacebarLabel and showKeyHints are applied', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: ProgrammerKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              spacebarLabel: 'Dart ZMK',
              showKeyHints: false,
              modifierBar: const ModifierIndicatorBar(showActiveLayers: true),
              toolbar: Container(
                key: const Key('custom-toolbar'),
                height: 36,
                alignment: Alignment.centerLeft,
                child: const Text('Accessory Bar'),
              ),
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-toolbar')), findsOneWidget);
      expect(find.text('Accessory Bar'), findsOneWidget);
      expect(find.text('Dart ZMK'), findsOneWidget);
      // showKeyHints: false hides the 'NAV' corner badge on the spacebar.
      expect(find.text('NAV'), findsNothing);

      // Toggle 'lower' layer and verify active layer chip renders in ModifierIndicatorBar.
      controller.toggleLayer(ProgrammerKeymap.lowerLayerName);
      await tester.pumpAndSettle();
      expect(find.text('LOWER'), findsOneWidget);
    });

    testWidgets(
      'Gboard, Material, and fromSeed themes use full rounded pill/circle popup corners',
      (tester) async {
        const offset = Offset(200, 500);
        const size = Size(36, 52);
        const screenSize = Size(400, 800);
        final alternates = [
          KeyAlternate.char('à'),
          KeyAlternate.char('á'),
          KeyAlternate.char('â'),
        ];

        final themes = <String, KeyboardTheme>{
          'gboardLight': KeyboardThemes.gboardLight,
          'gboardDark': KeyboardThemes.gboardDark,
          'materialLight': KeyboardThemes.materialLight,
          'materialDark': KeyboardThemes.materialDark,
          'fromSeedLight': KeyboardTheme.fromSeed(
            seedColor: const Color(0xFF1A73E8),
          ),
          'fromSeedDark': KeyboardTheme.fromSeed(
            seedColor: const Color(0xFF1A73E8),
            brightness: Brightness.dark,
          ),
        };

        for (final entry in themes.entries) {
          final geometrySingle = PopupGeometry(
            keySize: size,
            keyGlobalOffset: offset,
            screenWidth: screenSize.width,
            screenHeight: screenSize.height,
            itemCount: 1,
          );
          final expectedRadius = BorderRadius.circular(
            ((geometrySingle.itemSize - 8.0) / 2) * 1.15 +
                geometrySingle.popupPadding,
          );

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(size: screenSize),
                child: Scaffold(
                  body: Stack(
                    children: [
                      KeyPopup(
                        label: 'A',
                        theme: entry.value,
                        keyGlobalOffset: offset,
                        keySize: size,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          final pressContainer = tester.widget<PopupContainer>(
            find.byType(PopupContainer),
          );
          expect(
            pressContainer.borderRadius,
            expectedRadius,
            reason: '${entry.key} KeyPopup should use rounded pill/circle',
          );

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(size: screenSize),
                child: Scaffold(
                  body: Stack(
                    children: [
                      AlternatePopup(
                        alternates: alternates,
                        highlightedIndex: 0,
                        theme: entry.value,
                        keyGlobalOffset: offset,
                        keySize: size,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          final altContainer = tester.widget<PopupContainer>(
            find.byType(PopupContainer),
          );
          expect(
            altContainer.borderRadius,
            expectedRadius,
            reason: '${entry.key} AlternatePopup should use full pill corners',
          );
        }
      },
    );

    testWidgets(
      'AlternatePopup renders selected alternate as circle with high-contrast highlightTextColor',
      (tester) async {
        const offset = Offset(200, 500);
        const size = Size(36, 52);
        const screenSize = Size(400, 800);
        final alternates = [
          KeyAlternate.char('à'),
          KeyAlternate.char('á'),
          KeyAlternate.char('â'),
        ];

        for (final theme in [
          KeyboardThemes.gboardLight,
          KeyboardThemes.gboardDark,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(size: screenSize),
                child: Scaffold(
                  body: Stack(
                    children: [
                      AlternatePopup(
                        alternates: alternates,
                        highlightedIndex: 1,
                        theme: theme,
                        keyGlobalOffset: offset,
                        keySize: size,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          Container circleFor(int idx) => tester.widget<Container>(
            find.descendant(
              of: find.byKey(Key('alternate_$idx')),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).shape == BoxShape.circle,
              ),
            ),
          );

          final selectedBox = circleFor(1).decoration! as BoxDecoration;
          final unselectedBox = circleFor(0).decoration! as BoxDecoration;
          expect(selectedBox.shape, BoxShape.circle);
          expect(selectedBox.color, theme.effectivePopup.highlightColor);
          expect(unselectedBox.shape, BoxShape.circle);
          expect(unselectedBox.color, const Color(0x00000000));

          final selectedText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('alternate_1')),
              matching: find.byType(Text),
            ),
          );
          final unselectedText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('alternate_0')),
              matching: find.byType(Text),
            ),
          );
          expect(
            selectedText.style?.color,
            theme.effectivePopup.highlightTextColor,
          );
          expect(unselectedText.style?.color, theme.effectivePopup.textColor);
        }
      },
    );

    testWidgets(
      'dim overlay covers full left and right outer margins beyond maxWidth',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = LayeredKeyboardController(
          keymap: UsEnKeymap.defaultKeymap,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 1200,
                  child: LayeredKeyboard(
                    controller: controller,
                    maxWidth: 600,
                    feedback: KeyboardFeedback.none,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        controller.incrementDimmedPopupCount();
        await tester.pump(const Duration(milliseconds: 300));

        final bodyRect = tester.getRect(
          find.byKey(const ValueKey('layered-keyboard-body')),
        );
        final dimRect = tester.getRect(
          find.byKey(const ValueKey('layered-keyboard-dim')),
        );
        final outerRect = tester.getRect(
          find.byKey(const ValueKey('layered-keyboard-outer')),
        );

        expect(bodyRect.width, closeTo(600, 1.0));
        expect(bodyRect.left, closeTo(300, 1.0));
        expect(bodyRect.right, closeTo(900, 1.0));

        expect(outerRect.width, closeTo(1200, 1.0));
        expect(dimRect.left, closeTo(0, 1.0));
        expect(dimRect.right, closeTo(1200, 1.0));
        expect(dimRect.width, closeTo(1200, 1.0));
        expect(dimRect.top, closeTo(outerRect.top, 1.0));
        expect(dimRect.bottom, closeTo(outerRect.bottom, 1.0));

        final dimContainer = tester.widget<AnimatedContainer>(
          find.byKey(const ValueKey('layered-keyboard-dim')),
        );
        final dimColor = (dimContainer.decoration as BoxDecoration?)?.color;
        expect(dimColor, isNotNull);
        expect(dimColor!.a, greaterThan(0));
      },
    );

    testWidgets(
      'main key label remains vertically centered regardless of corner hint',
      (tester) async {
        final keymap = KeyboardKeymap(
          name: 'center-check',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [
                  KeyDefinition.char('q', alternates: [KeyAlternate.char('1')]),
                  KeyDefinition.char('z'),
                ],
              ],
            ),
          },
        );
        final controller = LayeredKeyboardController(keymap: keymap);
        addTearDown(controller.dispose);

        Future<void> pumpKeyboard({required bool showHints}) async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: LayeredKeyboard(
                  controller: controller,
                  showKeyHints: showHints,
                  feedback: KeyboardFeedback.none,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpKeyboard(showHints: true);
        expect(find.text('1'), findsOneWidget);

        final qCenterWithHint = tester.getCenter(find.text('q'));
        final zCenterWithHint = tester.getCenter(find.text('z'));
        final qKeycapRect = tester.getRect(
          find.descendant(
            of: find.byWidgetPredicate(
              (w) => w is LayeredKeyboardKey && w.definition.label == 'q',
            ),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final zKeycapRect = tester.getRect(
          find.descendant(
            of: find.byWidgetPredicate(
              (w) => w is LayeredKeyboardKey && w.definition.label == 'z',
            ),
            matching: find.byType(AnimatedContainer),
          ),
        );

        expect(qCenterWithHint.dy, closeTo(zCenterWithHint.dy, 0.5));
        expect(qCenterWithHint.dy, closeTo(qKeycapRect.center.dy, 0.5));
        expect(zCenterWithHint.dy, closeTo(zKeycapRect.center.dy, 0.5));

        await pumpKeyboard(showHints: false);
        expect(find.text('1'), findsNothing);

        final qCenterWithoutHint = tester.getCenter(find.text('q'));
        expect(qCenterWithoutHint.dy, closeTo(qCenterWithHint.dy, 0.1));
      },
    );
  });
}
