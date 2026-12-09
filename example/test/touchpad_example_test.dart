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
}
