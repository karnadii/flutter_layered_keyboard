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

/// A tall enough view for the panels, chips and log to be onstage.
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

String _chip(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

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
      _tallView(tester);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: HostTypingExample())),
      );
      await tester.ensureVisible(find.widgetWithText(InkWell, button).first);
      await tester.tap(find.widgetWithText(InkWell, button).first);
      await tester.pumpAndSettle();
      expect(_chip(tester, const Key('pc-output')), button);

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
      // Device-bound modes log the last key sent; text-only sends none.
      expect(
        find.text('Bksp up'),
        onHost.isEmpty ? findsNothing : findsOneWidget,
      );
      expect(_chip(tester, const Key('pc-caps')), 'off');
    });
  }

  testWidgets('Clear empties both screens', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HostTypingExample())),
    );
    await _type(tester, [_letter('q'), _letter('w')]);
    expect(
      tester.widget<Text>(find.byKey(const Key('host-text'))).data,
      isNotEmpty,
    );

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byKey(const Key('app-text')));
    expect(field.controller!.text, isEmpty);
    expect(tester.widget<Text>(find.byKey(const Key('host-text'))).data, '');
  });
}
