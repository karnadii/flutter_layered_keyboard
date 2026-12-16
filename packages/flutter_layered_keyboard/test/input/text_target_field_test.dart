import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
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

/// The target of the only text field on screen.
TextTarget focusedTarget(WidgetTester tester) => LayeredKeyboardInput.maybeOf(
  tester.element(find.byType(TextField)),
)!.textTarget.value!;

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

    final listenable = LayeredKeyboardInput.maybeOf(
      tester.element(find.byType(TextField)),
    )!.textTarget;
    final target = listenable.value;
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
    final target = focusedTarget(tester);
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
    final target = focusedTarget(tester);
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
    final target = focusedTarget(tester);

    target.performAction(TextInputAction.done);
    await tester.pump();

    expect(submitted, ['']);
  });

  testWidgets('intent driven changes are external changes', (tester) async {
    final controller = TextEditingController(text: 'ab');
    await tester.pumpWidget(inputApp(body: TextField(controller: controller)));
    await focusField(tester);
    final target = focusedTarget(tester);
    final seen = <TextEditingValue>[];
    target.externalChanges.listen(seen.add);

    final keyboardController = tester
        .widget<LayeredKeyboard>(keyboard)
        .controller;
    KeyboardRuntime.of(
      keyboardController,
    ).tapBinding(const KeyBinding(action: KeyboardAction.selectAll()));
    await tester.pumpAndSettle();

    expect(seen, isNotEmpty);
    expect(
      seen.last.selection,
      const TextSelection(baseOffset: 0, extentOffset: 2),
    );
  });

  testWidgets('a formatted write is not an external change', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(
      inputApp(
        body: TextField(
          controller: controller,
          inputFormatters: [_UpperCaseFormatter()],
        ),
      ),
    );
    await focusField(tester);
    final target = focusedTarget(tester);
    final seen = <TextEditingValue>[];
    target.externalChanges.listen(seen.add);

    target.commitText('abc');
    await tester.pump();
    await tester.pump();

    expect(controller.text, 'ABC');
    expect(seen, isEmpty);
  });

  testWidgets('the target listenable follows focus', (tester) async {
    await tester.pumpWidget(
      inputApp(
        body: const Column(
          children: [
            TextField(key: Key('a')),
            TextField(key: Key('b')),
          ],
        ),
      ),
    );
    final listenable = LayeredKeyboardInput.maybeOf(
      tester.element(find.byKey(const Key('a'))),
    )!.textTarget;
    expect(listenable.value, isNull);

    await focusField(tester, find.byKey(const Key('a')));
    final first = listenable.value;
    expect(first, isNotNull);

    await focusField(tester, find.byKey(const Key('b')));
    expect(listenable.value, isNotNull);
    expect(identical(listenable.value, first), isFalse);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(listenable.value, isNull);
  });

  testWidgets('maybeOf is null without an input', (tester) async {
    await tester.pumpWidget(const SizedBox());
    expect(
      LayeredKeyboardInput.maybeOf(tester.element(find.byType(SizedBox))),
      isNull,
    );
  });
}
