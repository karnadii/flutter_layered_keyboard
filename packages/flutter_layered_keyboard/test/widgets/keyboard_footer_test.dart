import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The strip of buttons below the keys.
void main() {
  late LayeredKeyboardController controller;
  late List<KeyboardAction> actions;

  setUp(() {
    actions = [];
    controller = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      onKeyEvent: (event) {
        if (event.type == LayeredKeyboardEventType.keyTap) {
          actions.add(event.effectiveAction);
        }
      },
    );
  });
  tearDown(() => controller.dispose());

  Future<void> pump(
    WidgetTester tester, {
    Widget? footer,
    double inset = 0,
    double? height,
    TextDirection direction = TextDirection.ltr,
    Map<String, KeyboardPanel> panels = const {},
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(padding: EdgeInsets.only(bottom: inset)),
          child: Directionality(
            textDirection: direction,
            child: Column(
              children: [
                const Spacer(),
                SizedBox(
                  width: 400,
                  child: LayeredKeyboard(
                    controller: controller,
                    feedback: KeyboardFeedback.none,
                    footer: footer,
                    sizing: KeyboardSizing.stretched(height: height),
                    panels: panels,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder hide() => find.bySemanticsLabel('Hide keyboard');
  Finder change() => find.bySemanticsLabel('Use device keyboard');
  Finder lastKey() => find.byType(LayeredKeyboardKey).last;

  group('the footer of a platform', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final direction in TextDirection.values) {
        testWidgets('$platform in ${direction.name}', (tester) async {
          var changes = 0;
          await pump(
            tester,
            direction: direction,
            footer: KeyboardFooter.forPlatform(
              platform,
              onSwitchKeyboard: () => changes++,
            ),
          );
          final hidesOnLeft =
              tester.getCenter(hide()).dx < tester.getCenter(change()).dx;
          expect(hidesOnLeft, platform == TargetPlatform.android);

          await tester.tap(hide());
          await tester.tap(change());
          await tester.pumpAndSettle();
          expect(actions, [const KeyboardAction.dismissKeyboard()]);
          expect(changes, 1);
        });
      }
    }

    test('is absent on desktops', () {
      for (final platform in const [
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        expect(KeyboardFooter.forPlatform(platform), isNull);
      }
    });

    testWidgets('offers no switch without a callback', (tester) async {
      await pump(
        tester,
        footer: KeyboardFooter.forPlatform(TargetPlatform.android),
      );
      expect(hide(), findsOneWidget);
      expect(change(), findsNothing);
    });
  });

  group('the bottom edge', () {
    final footer = KeyboardFooter.forPlatform(TargetPlatform.android);

    testWidgets('a home indicator shares its room with the buttons', (
      tester,
    ) async {
      await pump(tester, footer: footer, inset: 20);
      final screen = tester.getSize(find.byType(MaterialApp)).height;
      expect(tester.getRect(hide()).bottom, screen - 10);
      expect(
        tester.getRect(hide()).top,
        greaterThanOrEqualTo(tester.getRect(lastKey()).bottom),
      );
    });

    testWidgets('a bar of system buttons stays clear', (tester) async {
      await pump(tester, footer: footer, inset: 48);
      final screen = tester.getSize(find.byType(MaterialApp)).height;
      expect(tester.getRect(hide()).bottom, screen - 48);
    });

    testWidgets('an exact height includes the footer', (tester) async {
      await pump(tester, footer: footer, inset: 20, height: 300);
      expect(tester.getSize(find.byType(LayeredKeyboard)).height, 300);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the footer stays in place while a panel is open', (
    tester,
  ) async {
    await pump(
      tester,
      footer: KeyboardFooter.forPlatform(TargetPlatform.android),
      panels: {
        'test': KeyboardPanel(
          builder: (context, panel) => const SizedBox.expand(),
        ),
      },
    );
    final before = tester.getRect(hide());
    controller.panels.open('test');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getRect(hide()), before);
    await tester.pumpAndSettle();
    expect(tester.getRect(hide()), before);
  });
}
