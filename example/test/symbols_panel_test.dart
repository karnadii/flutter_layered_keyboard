import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_layered_keyboard_example/symbols_panel_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<TextEditingController> openSymbols(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final name = find.byType(TextField).first;
    await tester.tap(name);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Symbols').last);
    await tester.pumpAndSettle();
    expect(find.byType(SymbolsPanel), findsOneWidget);
    return tester.widget<TextField>(name).controller ??
        tester
            .state<EditableTextState>(find.byType(EditableText).first)
            .widget
            .controller;
  }

  LayeredKeyboardController keyboard(WidgetTester tester) =>
      tester.widget<LayeredKeyboard>(find.byType(LayeredKeyboard)).controller;

  testWidgets('a tapped symbol goes into the field being edited', (
    tester,
  ) async {
    final field = await openSymbols(tester);

    await tester.tap(find.bySemanticsLabel('dollar sign'));
    await tester.pumpAndSettle();

    expect(field.text, r'$');
    expect(find.byType(SymbolsPanel), findsOneWidget);
  });

  testWidgets('the letters search the symbols by name', (tester) async {
    final field = await openSymbols(tester);

    for (final letter in ['d', 'o', 'l']) {
      keyboard(tester).tapKey(KeyBinding.char(letter));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(field.text, isEmpty);
    // The Name field capitalizes words, so Shift may start the query.
    expect(
      find.text('dol').evaluate().length + find.text('Dol').evaluate().length,
      1,
    );
    expect(find.bySemanticsLabel('dollar sign'), findsOneWidget);
    expect(find.bySemanticsLabel('percent sign'), findsNothing);
  });
}
