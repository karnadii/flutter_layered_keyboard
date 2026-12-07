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
  late DateTime now;

  setUp(() => now = DateTime(2024, 1, 1, 12));

  Future<TextEditingController> pumpField(
    WidgetTester tester, {
    Widget Function(TextEditingController)? field,
    List<String>? changed,
  }) async {
    final controller = TextEditingController();
    await tester.pumpWidget(
      inputApp(
        textInputHandler: TextInputHandler(
          enableDoubleSpacePeriod: true,
          clock: () => now,
        ),
        body:
            field?.call(controller) ??
            TextField(controller: controller, onChanged: changed?.add),
      ),
    );
    await focusField(tester);
    return controller;
  }

  Future<void> type(WidgetTester tester, String keys) async {
    for (final key in keys.split('')) {
      await press(tester, charKey(key));
    }
  }

  testWidgets('a double space reaches the field as one update', (tester) async {
    final changed = <String>[];
    final controller = await pumpField(tester, changed: changed);
    await type(tester, 'hi');
    await press(tester, actionKey<SpaceAction>());
    now = now.add(const Duration(milliseconds: 100));
    changed.clear();
    await press(tester, actionKey<SpaceAction>());

    expect(controller.text, 'hi. ');
    expect(changed, ['hi. '], reason: 'one formatted update per key');
  });

  testWidgets('formatters run on composed edits', (tester) async {
    final changed = <String>[];
    final controller = await pumpField(
      tester,
      field: (controller) => TextField(
        controller: controller,
        inputFormatters: [_UpperCaseFormatter()],
        onChanged: changed.add,
      ),
    );
    await press(tester, charKey('a'));
    expect(controller.text, 'A');
    expect(changed, ['A']);
  });

  testWidgets('obscured fields get no period', (tester) async {
    final controller = await pumpField(
      tester,
      field: (controller) =>
          TextField(controller: controller, obscureText: true),
    );
    await type(tester, 'hi');
    await press(tester, actionKey<SpaceAction>());
    now = now.add(const Duration(milliseconds: 100));
    await press(tester, actionKey<SpaceAction>());
    expect(controller.text, 'hi  ');
  });

  testWidgets('email fields get no period', (tester) async {
    final controller = await pumpField(
      tester,
      field: (controller) => TextField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
      ),
    );
    await type(tester, 'hi');
    await press(tester, actionKey<SpaceAction>());
    now = now.add(const Duration(milliseconds: 100));
    await press(tester, actionKey<SpaceAction>());
    expect(controller.text, 'hi  ');
  });

  testWidgets('an outside edit between spaces starts over', (tester) async {
    final controller = await pumpField(tester);
    await type(tester, 'hi');
    await press(tester, actionKey<SpaceAction>());
    // Same text and cursor, but a change the composer did not make.
    controller.value = controller.value.copyWith(
      composing: const TextRange(start: 0, end: 1),
    );
    await tester.pumpAndSettle();
    now = now.add(const Duration(milliseconds: 100));
    await press(tester, actionKey<SpaceAction>());
    expect(controller.text, 'hi  ');
  });
}
