import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/devices_example.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_layered_keyboard_example/pointing_stick_example.dart';
import 'package:flutter_layered_keyboard_example/scroll_strip_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('every tab builds', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Flutter Layered Keyboard'), findsOneWidget);
    expect(find.text('Use the app keyboard'), findsOneWidget);
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(find.byType(LayeredKeyboard), findsOneWidget);

    await tester.tap(find.byIcon(KeyboardIcons.language));
    await tester.pumpAndSettle();
    expect(find.byType(LayeredKeyboard), findsNothing);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Typing'));
    await tester.pumpAndSettle();
    expect(find.text('Text field'), findsOneWidget);

    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();
    expect(find.text('Code (ProgrammerKeymap)'), findsOneWidget);
    expect(find.text('base (top)'), findsOneWidget);

    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    expect(find.text('EXPRESSION'), findsOneWidget);

    await tester.tap(find.text('Gamepad'));
    await tester.pumpAndSettle();
    expect(find.text('Press a face button'), findsOneWidget);

    await tester.tap(find.text('D-pad'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Remote and D-pad'), findsOneWidget);
  });

  testWidgets('the letters keymap has a pointing stick that can move', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Typing'));
    await tester.pumpAndSettle();

    final stick = find.byKey(
      const ValueKey('region:${UsEnKeymap.pointingStickId}'),
    );
    final menu = find.byKey(const ValueKey('region:editMenu'));
    expect(stick, findsOneWidget);
    expect(menu, findsOneWidget);
    for (final (place, hasStick) in [
      ('Off', false),
      ('Own key', true),
      ('G H V B', true),
      ('F G C V', true),
    ]) {
      final chip = find.widgetWithText(ChoiceChip, place);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(stick, hasStick ? findsOneWidget : findsNothing, reason: place);
    }

    final before = tester.getSize(stick).width;
    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getRect(slider).centerRight - const Offset(30, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(stick).width, greaterThan(before));
  });

  testWidgets('each tab shows the page its label names', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Numpad'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ScrollStripExampleView), findsOneWidget);

    await tester.tap(find.text('Devices'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(DevicesExample), findsOneWidget);
  });

  testWidgets('a narrow screen reaches every page through the drawer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Examples'), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pointing stick'));
    await tester.pumpAndSettle();

    expect(find.byType(PointingStickExample), findsOneWidget);
  });

  testWidgets('Fn swaps what the pointing stick does', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PointingStickExample())),
    );
    await tester.pumpAndSettle();
    String output() => tester
        .widget<Text>(find.byKey(const Key('pointing-stick-output')))
        .data!;
    expect(output(), 'mouse');
    final fn = await tester.startGesture(tester.getCenter(find.text('Fn')));
    await tester.pump();
    expect(output(), 'arrows');
    expect(find.text('G'), findsOneWidget, reason: 'the keys stay');
    await fn.up();
    await tester.pump();
    expect(output(), 'mouse');
  });
}
