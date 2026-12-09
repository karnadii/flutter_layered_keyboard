import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/knobs_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('the light fader drives the lamp and can be reset', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KnobsExample())),
    );
    await tester.pumpAndSettle();
    expect(_text(tester, 'light-value'), '60%');

    await tester.drag(
      find.byKey(const ValueKey('region:light')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(_text(tester, 'light-value'), '100%');

    await tester.ensureVisible(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(_text(tester, 'light-value'), '60%');
  });

  testWidgets('the volume encoder changes tracks while it is held down', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KnobsExample())),
    );
    await tester.pumpAndSettle();
    final encoder = tester.getRect(find.byKey(const ValueKey('region:volume')));
    final gesture = await tester.startGesture(encoder.topCenter);
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.moveTo(encoder.centerRight);
    await gesture.moveTo(encoder.bottomCenter);
    await tester.pump(const Duration(seconds: 1));
    final next = emulatedKeyLabel(ConsumerKeys.scanNext)!.label;
    expect(find.textContaining(next), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await gesture.up();
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(encoder.center);
    await tester.pumpAndSettle();
    final mute = emulatedKeyLabel(ConsumerKeys.mute)!.label;
    expect(find.textContaining(mute), findsOneWidget);
  });
}
