import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/hhkb_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: HhkbExample())),
  );
  await tester.pumpAndSettle();
}

String _typed(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('hhkb-typed'))).data!;

void main() {
  testWidgets('a wide screen shows the board and typing lands', (tester) async {
    await _pump(tester, const Size(900, 1200));

    expect(find.byType(LayeredKeyboard), findsOneWidget);
    expect(find.byKey(const Key('hhkb-too-small')), findsNothing);
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();
    expect(_typed(tester), 'q');
  });

  testWidgets('holding Fn shows the F-row and keeps the mouse buttons', (
    tester,
  ) async {
    await _pump(tester, const Size(900, 1200));

    final fn = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Fn')),
    );
    await tester.pump();
    expect(find.text('F1'), findsOneWidget);
    expect(find.text('F12'), findsOneWidget);
    expect(find.bySemanticsLabel('Left mouse button'), findsOneWidget);
    expect(find.bySemanticsLabel('Middle mouse button'), findsOneWidget);

    await fn.up();
    await tester.pumpAndSettle();
    expect(find.text('F1'), findsNothing);
    expect(find.text('Q'), findsOneWidget);
  });

  testWidgets('a narrow screen hides the board instead of squeezing it', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 900));

    expect(find.byKey(const Key('hhkb-too-small')), findsOneWidget);
    expect(find.byType(LayeredKeyboard), findsNothing);
  });

  testWidgets('shrinking below the width hides a shown board', (tester) async {
    await _pump(tester, const Size(900, 1200));
    expect(find.byType(LayeredKeyboard), findsOneWidget);

    tester.view.physicalSize = const Size(400, 900);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hhkb-too-small')), findsOneWidget);
    expect(find.byType(LayeredKeyboard), findsNothing);
  });
}
