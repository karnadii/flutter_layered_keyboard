import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Popup positions are overlay-local and respect the top safe area.
void main() {
  /// Three rows of three keys. `e` (middle of the middle row) carries three
  /// alternates, so its popup has room above it inside a 300px-tall host.
  KeyboardKeymap testKeymap() {
    KeyBinding key(String label, {List<KeyAlternate> alternates = const []}) =>
        KeyBinding(
          action: KeyboardAction.character(label),
          label: label,
          alternates: alternates,
        );
    const alternates = [
      KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
      KeyAlternate(action: KeyboardAction.character('2'), label: '2'),
      KeyAlternate(action: KeyboardAction.character('3'), label: '3'),
    ];
    return KeyboardKeymap(
      name: 'host-test',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [key('a', alternates: alternates), key('b'), key('c')],
          [key('d'), key('e', alternates: alternates), key('f')],
          [key('g'), key('h'), key('i')],
        ]),
      ],
    );
  }

  testWidgets(
    'alternate popup anchors to the key inside an offset nested overlay',
    (tester) async {
      final controller = LayeredKeyboardController(keymap: testKeymap());
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 120,
                  top: 80,
                  width: 400,
                  height: 300,
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (context) => LayeredKeyboard(
                          controller: controller,
                          feedback: KeyboardFeedback.none,
                          behavior: const KeyboardBehavior(
                            showPressPopups: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Anchor assertions measure the painted keycap container inside the cell.
      final keycapFinder = find.descendant(
        of: find.ancestor(
          of: find.text('e'),
          matching: find.byType(KeyGestureHandler),
        ),
        matching: find.byType(AnimatedContainer),
      );
      expect(keycapFinder, findsOneWidget);
      final keyRect = tester.getRect(keycapFinder);
      // Sanity-check the host really is offset from the root origin.
      expect(keyRect.top, greaterThan(80));
      expect(keyRect.left, greaterThan(120));

      final gesture = await tester.startGesture(tester.getCenter(keycapFinder));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      // Let the entrance animation finish so the measured box matches the
      // positioned geometry exactly.
      await tester.pumpAndSettle();

      final popupRect = tester.getRect(find.byType(AlternatePopup));
      expect(
        popupRect.center.dx,
        closeTo(keyRect.center.dx, 2.0),
        reason:
            'popup center must stay above the key, not shift with the '
            'overlay origin',
      );
      expect(
        popupRect.bottom,
        closeTo(keyRect.top - 6.0, 2.0),
        reason: 'popup bottom must sit one 6px gap above the keycap',
      );

      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'alternate drag selection stays aligned in an offset nested overlay',
    (tester) async {
      final keymap = testKeymap();
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 120,
                  top: 80,
                  width: 400,
                  height: 300,
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (context) => LayeredKeyboard(
                          controller: controller,
                          feedback: KeyboardFeedback.none,
                          behavior: const KeyboardBehavior(
                            showPressPopups: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final keyFinder = find.ancestor(
        of: find.text('e'),
        matching: find.byType(KeyGestureHandler),
      );
      final gesture = await tester.startGesture(tester.getCenter(keyFinder));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlternatePopup), findsOneWidget);
      await tester.pumpAndSettle();

      final target = tester.getCenter(find.byKey(const Key('alternate_1')));
      await gesture.moveTo(target);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(taps, hasLength(1));
      expect(
        taps.single.alternate,
        keymap.layer('default')!.bindings['auto:1:1']!.alternates[1],
        reason:
            'dragging onto the visible cell must select that cell even '
            'when the keyboard is hosted in an offset overlay',
      );
    },
  );

  testWidgets('top safe-area inset keeps a top-row popup below the inset', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: testKeymap());
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        // The MediaQuery must be above the Overlay for overlay entries to
        // inherit the safe-area padding.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(padding: const EdgeInsets.only(top: 44)),
          child: child!,
        ),
        home: Scaffold(
          body: Column(
            children: [
              LayeredKeyboard(
                controller: controller,
                feedback: KeyboardFeedback.none,
                behavior: const KeyboardBehavior(showPressPopups: false),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final keyFinder = find.widgetWithText(LayeredKeyboardKey, 'a');
    expect(keyFinder, findsOneWidget);
    final keyRect = tester.getRect(keyFinder);
    expect(keyRect.top, lessThan(44.0), reason: 'key must be near the top');

    final gesture = await tester.startGesture(tester.getCenter(keyFinder));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlternatePopup), findsOneWidget);
    await tester.pumpAndSettle();

    final popupRect = tester.getRect(find.byType(AlternatePopup));
    // Without the inset the popup clamps to the 8px screen margin. With a
    // 44px inset the clamp becomes 44 + 8 = 52.
    expect(
      popupRect.top,
      greaterThanOrEqualTo(52.0 - 2.0),
      reason: 'popup must not render above the top safe-area inset',
    );
    expect(popupRect.top, closeTo(52.0, 2.0));

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
