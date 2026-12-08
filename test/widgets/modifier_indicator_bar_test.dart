import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  LayeredKeyboardController createController() {
    // ignore: prefer_const_constructors
    final layer = KeyboardLayer.rows('default', []);
    final keymap = KeyboardKeymap(
      name: 'test',
      layers: {'default': layer},
      defaultLayerName: 'default',
    );
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    return controller;
  }

  Widget hosted(
    LayeredKeyboardController controller,
    Widget bar, {
    double scaleFactor = 1,
  }) => LayeredKeyboardHost(
    controller: controller,
    theme: KeyboardThemes.gboardLight,
    scaleFactor: scaleFactor,
    child: bar,
  );

  const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');

  testWidgets('renders a SHIFT chip when shift is active', (tester) async {
    final controller = createController();
    controller.tapKey(shiftKey);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: hosted(controller, const ModifierIndicatorBar())),
      ),
    );

    expect(find.text('SHIFT'), findsOneWidget);
  });

  testWidgets('reserveSpace reserves 24 * scaleFactor height when idle', (
    tester,
  ) async {
    final controller = createController();
    const scaleFactor = 1.5;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: hosted(
            controller,
            const ModifierIndicatorBar(),
            scaleFactor: scaleFactor,
          ),
        ),
      ),
    );

    final sizedBoxes = tester.widgetList<SizedBox>(find.byType(SizedBox));
    expect(
      sizedBoxes.any((box) => box.height == 24.0 * scaleFactor),
      isTrue,
      reason: 'Expected a SizedBox with height 24 * scaleFactor when idle',
    );
  });

  testWidgets(
    'reserveSpace keeps rendered bar height stable between idle and active',
    (tester) async {
      final controller = createController();
      const scaleFactor = 1.5;
      const barKey = Key('modifier-indicator-bar');

      // The bar lives inside a Column(mainAxisSize: MainAxisSize.min) in the
      // real keyboard, which gives it unbounded vertical constraints.
      Widget buildApp() => MaterialApp(
        home: Scaffold(
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              hosted(
                controller,
                const ModifierIndicatorBar(key: barKey),
                scaleFactor: scaleFactor,
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(buildApp());
      final idleHeight = tester.getSize(find.byKey(barKey)).height;
      expect(idleHeight, 24.0 * scaleFactor);

      controller.tapKey(shiftKey);
      await tester.pump();
      expect(find.text('SHIFT'), findsOneWidget);

      final activeHeight = tester.getSize(find.byKey(barKey)).height;
      expect(
        activeHeight,
        idleHeight,
        reason: 'Activating a modifier must not shift layout vertically',
      );

      final constrainedBoxes = tester.widgetList<ConstrainedBox>(
        find.descendant(
          of: find.byKey(barKey),
          matching: find.byType(ConstrainedBox),
        ),
      );
      expect(
        constrainedBoxes.any(
          (box) => box.constraints.minHeight == 24.0 * scaleFactor,
        ),
        isTrue,
        reason: 'Active bar must enforce a 24 * scaleFactor minimum height',
      );
    },
  );

  testWidgets('reserved height follows TextScaler without clipping chips', (
    tester,
  ) async {
    final controller = createController();
    const scaleFactor = 1.5;
    const barKey = Key('modifier-indicator-bar');

    Widget buildApp(TextScaler textScaler) => MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Scaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                hosted(
                  controller,
                  const ModifierIndicatorBar(key: barKey),
                  scaleFactor: scaleFactor,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildApp(TextScaler.noScaling));
    final normalHeight = tester.getSize(find.byKey(barKey)).height;
    expect(normalHeight, 24.0 * scaleFactor);

    await tester.pumpWidget(buildApp(const TextScaler.linear(2.0)));
    final scaledHeight = tester.getSize(find.byKey(barKey)).height;
    expect(scaledHeight, 2 * normalHeight);
    expect(scaledHeight, 72.0); // 24 * 2.0 * 1.5

    // The idle placeholder reserves the same scaled height.
    final idleSizedBoxes = tester.widgetList<SizedBox>(
      find.descendant(of: find.byKey(barKey), matching: find.byType(SizedBox)),
    );
    expect(idleSizedBoxes.any((box) => box.height == 72.0), isTrue);

    // Activate a modifier: the chip's Text is scaled by Flutter, and must fit
    // inside the enlarged slot.
    controller.tapKey(shiftKey);
    await tester.pump();
    expect(find.text('SHIFT'), findsOneWidget);

    final constrainedBoxes = tester.widgetList<ConstrainedBox>(
      find.descendant(
        of: find.byKey(barKey),
        matching: find.byType(ConstrainedBox),
      ),
    );
    expect(
      constrainedBoxes.any((box) => box.constraints.minHeight == 72.0),
      isTrue,
    );

    final barRect = tester.getRect(find.byKey(barKey));
    final chipRect = tester.getRect(find.text('SHIFT'));
    expect(barRect.height, 72.0);
    expect(barRect.top, lessThanOrEqualTo(chipRect.top));
    expect(barRect.bottom, greaterThanOrEqualTo(chipRect.bottom));
    expect(tester.takeException(), isNull);
  });
}
