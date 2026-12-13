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
    'hiding': KeyboardPanel(
      keepsToolbar: false,
      builder: (_, _) => const ColoredBox(color: Color(0xFF0000FF)),
    ),
  };

  Future<LayeredKeyboardController> pump(
    WidgetTester tester, {
    Widget? toolbar,
    KeyboardTheme? theme,
  }) async {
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
            theme: theme ?? KeyboardThemes.materialLight,
            feedback: KeyboardFeedback.none,
            toolbar: toolbar,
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

    controller.panels.open(tallPanelId);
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

    controller.panels.close();
    await tester.pumpAndSettle();
    expect(keyboard(tester), before);
  });

  testWidgets('hiding the toolbar never overshoots the keyboard height on the '
      'way in or out', (tester) async {
    final controller = await pump(
      tester,
      toolbar: const KeyboardToolbar(
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Panel',
            label: 'P',
            action: KeyboardAction.openPanel('hiding'),
          ),
        ],
      ),
    );
    final before = keyboard(tester);

    Future<void> watchHeight() async {
      await tester.pump();
      for (var elapsed = 20; elapsed <= 260; elapsed += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        final during = keyboard(tester);
        expect(
          during.height,
          lessThanOrEqualTo(before.height + 0.5),
          reason: '${elapsed}ms into the transition',
        );
        expect(during.bottom, before.bottom);
      }
      await tester.pumpAndSettle();
      expect(keyboard(tester).height, closeTo(before.height, 0.5));
    }

    controller.panels.open('hiding');
    await watchHeight();

    controller.panels.close();
    await watchHeight();
  });

  testWidgets('the panel open duration comes from the motion theme', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      theme: KeyboardThemes.materialLight.copyWith(
        motion: const KeyboardMotionTheme(
          panelOpenDuration: Duration(milliseconds: 1000),
        ),
      ),
    );
    final before = keyboard(tester);

    controller.panels.open(tallPanelId);
    await tester.pump();
    // Half-way through the slow open the height is still travelling,
    // past where the built-in 240ms would already have settled.
    await tester.pump(const Duration(milliseconds: 500));
    final during = keyboard(tester);
    expect(during.height, greaterThan(before.height));
    expect(during.height, lessThan(before.height + 110));

    await tester.pumpAndSettle();
    expect(keyboard(tester).height, greaterThan(during.height));
  });

  testWidgets('keys type while the panel over them is still closing', (
    tester,
  ) async {
    final controller = await pump(tester);
    final events = KeyboardHarness(controller);
    controller.panels.open('panel');
    await tester.pumpAndSettle();

    controller.panels.close();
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
    controller.panels.open('panel');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    controller.panels.open(tallPanelId);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    controller.panels
      ..close()
      ..close();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(keyboard(tester), before);
    expect(find.text('g'), findsOneWidget);
  });
}
