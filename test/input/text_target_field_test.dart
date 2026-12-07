import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}

void main() {
  testWidgets('the focused field target runs formatters and callbacks', (
    tester,
  ) async {
    final controller = TextEditingController();
    final changed = <String>[];
    await tester.pumpWidget(
      inputApp(
        body: TextField(
          controller: controller,
          inputFormatters: [_UpperCaseFormatter()],
          onChanged: changed.add,
        ),
      ),
    );
    await focusField(tester);

    final target = LayeredKeyboardInput.textTargetOf(
      tester.element(find.byType(TextField)),
    );
    expect(target, isNotNull);

    target!.commitText('abc');
    await tester.pump();

    expect(controller.text, 'ABC');
    expect(changed, ['ABC']);
  });

  testWidgets('edits made through the target are not external changes', (
    tester,
  ) async {
    final controller = TextEditingController();
    await tester.pumpWidget(inputApp(body: TextField(controller: controller)));
    await focusField(tester);
    final target = LayeredKeyboardInput.textTargetOf(
      tester.element(find.byType(TextField)),
    )!;
    final seen = <String>[];
    target.externalChanges.listen((value) => seen.add(value.text));

    target.commitText('mine');
    await tester.pump();
    await tester.pump();

    expect(seen, isEmpty);
  });

  testWidgets('outside field edits reach externalChanges', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(inputApp(body: TextField(controller: controller)));
    await focusField(tester);
    final target = LayeredKeyboardInput.textTargetOf(
      tester.element(find.byType(TextField)),
    )!;
    final seen = <String>[];
    target.externalChanges.listen((value) => seen.add(value.text));

    controller.text = 'outside';
    await tester.pump();
    await tester.pump();

    expect(seen, contains('outside'));
  });

  testWidgets('performing an action reaches the field', (tester) async {
    final submitted = <String>[];
    await tester.pumpWidget(
      inputApp(body: TextField(onSubmitted: submitted.add)),
    );
    await focusField(tester);
    final target = LayeredKeyboardInput.textTargetOf(
      tester.element(find.byType(TextField)),
    )!;

    target.performAction(TextInputAction.done);
    await tester.pump();

    expect(submitted, ['']);
  });
}
