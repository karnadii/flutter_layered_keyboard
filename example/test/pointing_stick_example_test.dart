import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/pointing_stick_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: PointingStickExample())),
  );
  await tester.pumpAndSettle();
}

String _output(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('pointing-stick-output'))).data!;

void main() {
  testWidgets('the pointing stick page builds', (tester) async {
    await _pump(tester);
    expect(find.byType(LayeredKeyboard), findsOneWidget);
    expect(find.text('Pointing stick'), findsOneWidget);
    expect(_output(tester), 'mouse');
  });

  testWidgets('the output toggles between mouse and arrows', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Arrows'));
    await tester.pumpAndSettle();
    expect(_output(tester), 'arrows');

    await tester.tap(find.text('Mouse'));
    await tester.pumpAndSettle();
    expect(_output(tester), 'mouse');
  });

  testWidgets('a middle tap shows the delayed click in the event log', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('MMB'));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('mouse middle down'), findsOneWidget);
    expect(find.text('mouse middle up'), findsOneWidget);
  });

  testWidgets('byHost presses the middle button at once', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('MMB')),
    );
    await tester.pump();
    expect(find.text('mouse middle down'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(find.text('mouse middle up'), findsOneWidget);
  });
}
