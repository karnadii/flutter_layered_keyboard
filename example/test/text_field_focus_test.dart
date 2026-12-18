import 'package:flutter/gestures.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolls the page list to [label] and taps its entry.
Future<void> _tapPage(WidgetTester tester, String label) async {
  final tile = find.widgetWithText(ListTile, label);
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
}

void main() {
  EditableTextState field(WidgetTester tester) =>
      tester.state<EditableTextState>(find.byType(EditableText));

  for (final tab in ['Typing', 'Layers', 'Math']) {
    testWidgets('$tab tab shows a cursor and keeps it while typing', (
      tester,
    ) async {
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      await _tapPage(tester, tab);
      await tester.pumpAndSettle();
      expect(field(tester).widget.focusNode.hasFocus, isTrue, reason: 'load');

      await tester.tapAt(
        tester.getCenter(find.byType(LayeredKeyboard)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(field(tester).widget.focusNode.hasFocus, isTrue, reason: 'key');

      await tester.tap(
        find.byTooltip('Toggle light and dark mode'),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(field(tester).widget.focusNode.hasFocus, isTrue, reason: 'other');
    });
  }

  testWidgets('typing with the field unfocused focuses it again', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await _tapPage(tester, 'Typing');
    await tester.pumpAndSettle();
    expect(field(tester).widget.focusNode.hasFocus, isTrue, reason: 'load');

    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(field(tester).widget.focusNode.hasFocus, isFalse, reason: 'unfocus');

    final qKey = find.byWidgetPredicate(
      (widget) => widget is LayeredKeyboardKey && widget.binding.label == 'q',
    );
    await tester.tap(qKey, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(
      field(tester).widget.controller.text.toLowerCase(),
      'q',
      reason: 'typed',
    );
    expect(field(tester).widget.focusNode.hasFocus, isTrue, reason: 'key');
  });

  testWidgets('the cursor scrolls into view as lines are added', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await _tapPage(tester, 'Typing');
    await tester.pumpAndSettle();
    final controller = field(tester).widget.controller;

    final keyboard = tester.widget<LayeredKeyboard>(
      find.byType(LayeredKeyboard),
    );
    for (var i = 0; i < 12; i++) {
      keyboard.controller.tapBinding(const KeyBinding.enter());
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(controller.text, '\n' * 12);

    final editable = field(tester).renderEditable;
    final caret = editable.getLocalRectForCaret(controller.selection.extent);
    expect(caret.top, greaterThanOrEqualTo(0));
    expect(caret.bottom, lessThanOrEqualTo(editable.size.height + 1));
  });

  testWidgets('the fields page toolbar toggles private mode', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // The default page is Fields, whose keyboard has the private mode
    // button next to the clipboard one.
    await tester.tap(
      find.byType(TextField).first,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final keyboard = tester.widget<LayeredKeyboard>(
      find.byType(LayeredKeyboard),
    );
    expect(keyboard.controller.isPrivateModeOn, isFalse);

    await tester.tap(
      find.byIcon(KeyboardIcons.privateMode),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(keyboard.controller.isPrivateModeOn, isTrue);

    await tester.tap(
      find.byIcon(KeyboardIcons.privateMode),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(keyboard.controller.isPrivateModeOn, isFalse);
  });
}
