import 'package:flutter_layered_keyboard_example/tester/keyboard_tester_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the tester marks a key group on its plate', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KeyboardTesterPage())),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Mark the D-pad group'));
    await tester.tap(find.text('Mark the D-pad group'));
    await tester.pumpAndSettle();

    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('D-pad, tested'), findsOneWidget);
    handle.dispose();
    expect(tester.takeException(), isNull);
  });
}
