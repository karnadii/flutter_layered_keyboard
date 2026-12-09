import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/touchpad_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: TouchpadExample())),
  );
  await tester.pumpAndSettle();
}

String _layers(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('touchpad-layer'))).data!;

void main() {
  testWidgets('the touchpad page builds', (tester) async {
    await _pump(tester);
    expect(find.byType(LayeredKeyboard), findsOneWidget);
    expect(find.text('Touchpad'), findsOneWidget);
    expect(_layers(tester), 'base');
  });

  testWidgets('holding Fn hands the pad over to scroll mode', (tester) async {
    await _pump(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Fn')),
    );
    await tester.pump();
    expect(_layers(tester), contains('fn'));

    await gesture.up();
    await tester.pump();
    expect(_layers(tester), 'base');
  });

  testWidgets('Vol toggles the volume wheel layer', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Vol'));
    await tester.pump();
    expect(_layers(tester), contains('volume'));

    await tester.tap(find.text('Vol'));
    await tester.pump();
    expect(_layers(tester), 'base');
  });

  testWidgets('a pinch on the pad scales the card', (tester) async {
    await _pump(tester);
    double scale() => tester
        .widget<Transform>(find.byKey(const Key('touchpad-card')))
        .transform
        .getMaxScaleOnAxis();
    expect(scale(), 1);

    final pad = tester.getCenter(find.byKey(const ValueKey('region:pad')));
    final left = await tester.startGesture(pad - const Offset(30, 0));
    final right = await tester.startGesture(pad + const Offset(30, 0));
    for (var step = 0; step < 10; step++) {
      await left.moveBy(const Offset(-8, 0));
      await right.moveBy(const Offset(8, 0));
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(scale(), greaterThan(1.5));
    expect(
      tester.widget<Text>(find.byKey(const Key('touchpad-gesture'))).data,
      startsWith('2 fingers pinch'),
    );
  });

  testWidgets('the gestures of another system can be picked', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('GNOME'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_layers(tester), 'base');
  });
}
