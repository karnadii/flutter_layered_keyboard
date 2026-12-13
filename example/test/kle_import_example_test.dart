import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/kle_import_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the KLE page imports its starting layout', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KleImportExample())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Imported 21 keys'), findsOneWidget);
    expect(find.text('Caps Lock'), findsOneWidget);
    expect(find.byType(KeymapView), findsOneWidget);
  });

  testWidgets('a bad paste reports its row and key', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KleImportExample())),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('kle-source-field')),
      '[["A",{"r":25},"B"]]',
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.textContaining('row 0, key 1'), findsOneWidget);
    expect(find.textContaining('rotation'), findsOneWidget);
    expect(find.text('Imported 21 keys'), findsNothing);
  });
}
