// Picking a suggestion replaces the whole word the cursor is in.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _Provider with SuggestionProvider {
  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async => const [Suggestion('hello')];
}

Future<TextEditingController> _pick(
  WidgetTester tester, {
  required String text,
  required int cursor,
  int? maxLines = 1,
}) async {
  final field = TextEditingController();
  addTearDown(field.dispose);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) =>
          LayeredKeyboardInput(suggestionProvider: _Provider(), child: child!),
      home: Scaffold(
        body: TextField(controller: field, maxLines: maxLines),
      ),
    ),
  );
  await tester.tap(find.byType(TextField));
  await tester.pumpAndSettle();
  field.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: cursor),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('hello').last);
  await tester.pumpAndSettle();
  return field;
}

void main() {
  testWidgets('a pick inside a word replaces the whole word', (tester) async {
    final field = await _pick(tester, text: 'hallo', cursor: 3);
    expect(field.text.trimRight(), 'hello');
  });

  testWidgets('a pick before a space does not double the space', (
    tester,
  ) async {
    final field = await _pick(tester, text: 'hel world', cursor: 3);
    expect(field.text, 'hello world');
  });

  testWidgets('the cursor stands where the next word begins', (tester) async {
    final field = await _pick(tester, text: 'hel world', cursor: 3);
    expect(field.selection, const TextSelection.collapsed(offset: 6));
  });

  testWidgets('a pick before a comma adds no space', (tester) async {
    final field = await _pick(tester, text: 'hel, world', cursor: 3);
    expect(field.text, 'hello, world');
  });

  testWidgets('a pick at the end of a line adds one', (tester) async {
    final field = await _pick(
      tester,
      text: 'hel\nworld',
      cursor: 3,
      maxLines: null,
    );
    expect(field.text, 'hello \nworld');
  });

  testWidgets('a pick before Chinese leaves it', (tester) async {
    final field = await _pick(tester, text: 'hel文字', cursor: 3);
    expect(field.text, 'hello文字');
  });

  test('a selected part of the text is no word to ask about', () {
    const value = TextEditingValue(
      text: 'hello',
      selection: TextSelection(baseOffset: 1, extentOffset: 4),
    );
    expect(SuggestionQuery.forValue(value), isNull);
  });
}
