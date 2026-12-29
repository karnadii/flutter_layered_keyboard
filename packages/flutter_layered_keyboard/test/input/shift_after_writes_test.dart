// Automatic Shift follows text that no key typed: a picked suggestion, a paste, a
// voice result.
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

Finder _char(String c) => find.byWidgetPredicate(
  (w) =>
      w is LayeredKeyboardKey &&
      switch (w.binding.action) {
        CharacterAction(:final character) => character == c,
        _ => false,
      },
);

Future<TextEditingController> _pump(
  WidgetTester tester,
  TextCapitalization capitalization,
) async {
  final field = TextEditingController();
  addTearDown(field.dispose);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) =>
          LayeredKeyboardInput(suggestionProvider: _Provider(), child: child!),
      home: Scaffold(
        body: TextField(controller: field, textCapitalization: capitalization),
      ),
    ),
  );
  await tester.tap(find.byType(TextField));
  await tester.pumpAndSettle();
  return field;
}

void main() {
  testWidgets('a picked suggestion turns Shift on for the next word', (
    tester,
  ) async {
    final field = await _pump(tester, TextCapitalization.words);
    await tester.tap(_char('h'));
    await tester.pumpAndSettle();
    await tester.tap(_char('e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('hello').last);
    await tester.pumpAndSettle();
    expect(field.text, 'hello ');

    await tester.tap(_char('w'));
    await tester.pumpAndSettle();
    expect(field.text, 'hello W');
  });

  testWidgets('text committed through the target turns Shift off', (
    tester,
  ) async {
    final field = await _pump(tester, TextCapitalization.sentences);
    final handle = LayeredKeyboardInput.of(
      tester.element(find.byType(TextField)),
    );
    expect(handle.controller.isShifted, isTrue);

    // What the package's own paste and a voice input would do.
    handle.textTarget.value!.commitText('Hello');
    await tester.pumpAndSettle();
    await tester.tap(_char('s'));
    await tester.pumpAndSettle();
    expect(field.text, 'Hellos');
  });

  testWidgets("the user's own Shift stays on after such a write", (
    tester,
  ) async {
    await _pump(tester, TextCapitalization.sentences);
    final handle = LayeredKeyboardInput.of(
      tester.element(find.byType(TextField)),
    );
    handle.controller
      ..setShift(false)
      ..setShift(true);
    handle.textTarget.value!.commitText('Hello ');
    await tester.pumpAndSettle();
    expect(handle.controller.isShifted, isTrue);
  });

  test('attachTarget follows a write to its target too', () {
    final text = TextEditingController();
    final target = TextEditingControllerTarget(text);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      text.dispose();
    });
    final attachment = keyboard.attachTarget(
      target,
      capitalization: TextCapitalization.sentences,
    );
    expect(keyboard.isShifted, isTrue);
    target.commitText('Hello');
    expect(keyboard.isShifted, isFalse);
    target.commitText('. ');
    expect(keyboard.isShifted, isTrue);

    attachment.detach();
    target.commitText('x');
    expect(keyboard.isShifted, isTrue, reason: 'detached');
  });
}
