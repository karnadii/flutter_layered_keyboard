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
}
