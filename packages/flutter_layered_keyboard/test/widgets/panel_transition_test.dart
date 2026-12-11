import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/panel_transition.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

void main() {
  const tallPanelId = 'tall';
  final panels = {
    'panel': KeyboardPanel(
      builder: (_, _) => const ColoredBox(color: Color(0xFFFF0000)),
    ),
    tallPanelId: KeyboardPanel(
      keyLayerName: 'default',
      headerHeight: 120,
      builder: (_, _) => const ColoredBox(color: Color(0xFF00FF00)),
    ),
  };

  Future<LayeredKeyboardController> pump(WidgetTester tester) async {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      // A column leaves the height to the keyboard, as an app's body does.
      Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          LayeredKeyboard(
            controller: controller,
            theme: KeyboardThemes.materialLight,
            feedback: KeyboardFeedback.none,
            panels: panels,
          ),
        ],
      ),
    );
    return controller;
  }

  Rect keyboard(WidgetTester tester) =>
      tester.getRect(find.byType(PanelTransition));

  testWidgets('a taller panel grows the keyboard upwards, step by step', (
    tester,
  ) async {
    final controller = await pump(tester);
    final before = keyboard(tester);
    final key = tester.getRect(find.text('g'));

    controller.openPanel(tallPanelId);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final during = keyboard(tester);
    expect(during.height, greaterThan(before.height));
    expect(during.height, lessThan(before.height + 110));
    expect(during.bottom, before.bottom);
    expect(tester.getRect(find.text('g')), key);

    await tester.pumpAndSettle();
    expect(keyboard(tester).height, greaterThan(during.height));
    expect(tester.getRect(find.text('g')), key);

    controller.closePanel();
    await tester.pumpAndSettle();
    expect(keyboard(tester), before);
  });

  testWidgets('keys type while the panel over them is still closing', (
    tester,
  ) async {
    final controller = await pump(tester);
    final events = KeyboardHarness(controller);
    controller.openPanel('panel');
    await tester.pumpAndSettle();

    controller.closePanel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.tap(find.text('g'));
    await tester.pumpAndSettle();

    expect(events.count(LayeredKeyboardEventType.keyTap), 1);
  });

  testWidgets('a change during a transition settles on the last one', (
    tester,
  ) async {
    final controller = await pump(tester);
    final before = keyboard(tester);
    controller.openPanel('panel');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    controller.openPanel(tallPanelId);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    controller
      ..closePanel()
      ..closePanel();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(keyboard(tester), before);
    expect(find.text('g'), findsOneWidget);
  });
}
