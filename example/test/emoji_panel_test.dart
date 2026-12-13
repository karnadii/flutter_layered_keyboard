import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the emoji key opens the emoji panel for a text field', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Emoji'));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPanel), findsOneWidget);

    await tester.tap(find.text('😀'));
    await tester.pumpAndSettle();
    final field = tester.state<EditableTextState>(
      find.byType(EditableText).first,
    );
    expect(field.widget.controller.text, '😀');
  });

  testWidgets('an email field offers no emoji', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Backspace'), findsWidgets);
    expect(find.bySemanticsLabel('Emoji'), findsNothing);
  });
}
