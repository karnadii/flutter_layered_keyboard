import 'package:flutter_layered_keyboard_example_app/main.dart';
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

void main() {
  testWidgets('keys type into the field and the custom layer answers', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('q'), findsOneWidget);

    await tester.tap(find.text('h'));
    await tester.pump();
    expect(_typedText(tester), contains('h'));

    // The ★ key is the built-in comma key, rebound to the custom
    // layer; its Hello key expands a macro.
    await tester.tap(find.text('★'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hello'));
    await tester.pumpAndSettle();

    expect(_typedText(tester), contains('Hello! '));
  });
}
