import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the Number row switch puts digits above the letters', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Number row'));
    await tester.tap(find.text('Number row'));
    await tester.pumpAndSettle();

    // The key above Q is now 1: tapping there types it.
    final q = tester.getRect(find.text('q').first);
    await tester.tapAt(Offset(q.center.dx, q.top - q.height / 2));
    await tester.pumpAndSettle();

    final field = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(field.controller.text, '1');
  });
}
