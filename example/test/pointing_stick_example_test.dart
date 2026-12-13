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

String _text(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

String _output(WidgetTester tester) =>
    _text(tester, const Key('pointing-stick-output'));

String _layers(WidgetTester tester) =>
    _text(tester, const Key('pointing-stick-layer'));

void main() {
  testWidgets('the pointing stick page builds', (tester) async {
    await _pump(tester);
    expect(find.byType(LayeredKeyboard), findsOneWidget);
    expect(find.text('Pointing stick'), findsOneWidget);
    expect(_output(tester), 'mouse');
    expect(_layers(tester), 'base');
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

  testWidgets('holding Fn swaps what the stick does', (tester) async {
    await _pump(tester);

    final fn = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Fn')),
    );
    await tester.pump();
    expect(_output(tester), 'arrows');
    expect(_layers(tester), contains('fn'));
    // The Fn layer is numbers and symbols, mouse buttons included: the
    // letter keys are gone, the buttons are not.
    expect(find.text('q'), findsNothing);
    expect(find.bySemanticsLabel('Middle button'), findsOneWidget);
    expect(find.bySemanticsLabel('Left button'), findsOneWidget);

    await fn.up();
    await tester.pump();
    expect(_output(tester), 'mouse');
    expect(find.text('q'), findsOneWidget);
  });

  testWidgets('every stick placement can be picked', (tester) async {
    await _pump(tester);
    for (final label in ['G V', 'F G C V', 'Own key', 'G H V B']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_output(tester), 'mouse');
      if (label == 'Own key') {
        // No end spacers: the home row starts where the top row starts.
        final top = tester.getCenter(find.text('q')).dx;
        final home = tester.getCenter(find.text('a')).dx;
        expect(home, closeTo(top, 1));
      }
    }
  });

  testWidgets('the size slider resizes a floating stick only', (tester) async {
    await _pump(tester);
    double sliderValue() => tester.widget<Slider>(find.byType(Slider)).value;
    expect(sliderValue(), UsEnKeymap.defaultPointingStickSize);

    await tester.ensureVisible(find.byType(Slider));
    await tester.drag(find.byType(Slider), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(sliderValue(), greaterThan(UsEnKeymap.defaultPointingStickSize));
    expect(tester.takeException(), isNull);

    // Its own key is full-sized, so the slider goes away there.
    await tester.ensureVisible(find.text('Own key'));
    await tester.tap(find.text('Own key'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
  });

  testWidgets('a middle tap shows the delayed click in the event log', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.bySemanticsLabel('Middle button'));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('mouse middle down'), findsOneWidget);
    expect(find.text('mouse middle up'), findsOneWidget);
  });

  testWidgets('byTarget presses the middle button at once', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Middle button')),
    );
    await tester.pump();
    expect(find.text('mouse middle down'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(find.text('mouse middle up'), findsOneWidget);
  });
}
