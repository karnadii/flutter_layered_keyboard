import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('every tab builds', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Flutter Layered Keyboard'), findsOneWidget);
    expect(find.text('Text field'), findsOneWidget);

    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();
    expect(find.text('Code (ProgrammerKeymap)'), findsOneWidget);
    expect(find.text('base (top)'), findsOneWidget);

    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    expect(find.text('EXPRESSION'), findsOneWidget);

    await tester.tap(find.text('D-pad'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Remote and D-pad'), findsOneWidget);
  });
}
