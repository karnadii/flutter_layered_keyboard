import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _typedText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpKeyboard(WidgetTester tester) async {
  _phoneView(tester);
  await tester.pumpWidget(const ExampleApp());
  await tester.pumpAndSettle();

  await tester.tap(find.byType(TextField));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('typing works and the clipboard panel shows its entries', (
    tester,
  ) async {
    await _pumpKeyboard(tester);

    await tester.tap(find.text('a'));
    await tester.pump();
    expect(_typedText(tester), contains('a'));

    // The clipboard panel shows the entry seeded in the store.
    await tester.tap(find.byIcon(KeyboardIcons.assignment));
    await tester.pumpAndSettle();
    expect(find.text('Saved note from the example'), findsOneWidget);
  });

  testWidgets('the emoji panel opens from the toolbar', (tester) async {
    await _pumpKeyboard(tester);

    // The toolbar button comes first; the emoji key beside the
    // spacebar opens the same panel.
    await tester.tap(find.byIcon(KeyboardIcons.sentimentSatisfied).first);
    await tester.pumpAndSettle();
    expect(find.text('😀'), findsWidgets);
  });
}
