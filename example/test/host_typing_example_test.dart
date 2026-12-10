import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/host_typing_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _key(bool Function(KeyboardAction action) test) =>
    find.byWidgetPredicate(
      (widget) =>
          widget is LayeredKeyboardKey && test(widget.definition.action),
    );

Finder _letter(String letter) =>
    _key((action) => action == KeyboardAction.character(letter));

Future<void> _type(WidgetTester tester, List<Finder> keys) async {
  for (final key in keys) {
    await tester.tap(key);
    // Longer than a Shift double tap takes, and than a device tap lasts.
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

void main() {
  for (final (button, inApp, onHost) in [
    ('This app', 'Qw', ''),
    ('PC', '', 'Qw'),
    ('Both', 'Qw', 'Qw'),
  ]) {
    testWidgets('"$button" types there only', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: HostTypingExample())),
      );
      await tester.tap(find.widgetWithText(InkWell, button).first);
      await tester.pumpAndSettle();

      await _type(tester, [
        _key((action) => action is ShiftAction),
        _letter('q'),
        _letter('w'),
        _letter('e'),
        _key((action) => action is BackspaceAction),
      ]);

      final field = tester.widget<TextField>(find.byKey(const Key('app-text')));
      expect(field.controller!.text, inApp);
      expect(
        tester.widget<Text>(find.byKey(const Key('host-text'))).data,
        onHost,
      );
    });
  }
}
