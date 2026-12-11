import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/tv_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // The TV cursor blinks forever, so pumpAndSettle would time out;
  // a couple of bounded pumps are enough for focus and presses.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> tapWidget(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TVExampleView())),
    );
    await settle(tester);
  }

  testWidgets('the focus theme comes from the keyboard theme', (tester) async {
    await pumpPage(tester);

    final keyboard = tester.widget<LayeredKeyboard>(
      find.byType(LayeredKeyboard),
    );
    final theme = keyboard.theme!;
    final focus = theme.effectiveFocus;
    // Same colors as the board: pressed-key fill, red accent border.
    expect(focus.keyColor, theme.keyPressedColor);
    expect(focus.border?.color, theme.primaryKeyColor);
    expect(focus.border?.color, const Color(0xFFC1272D));
  });

  testWidgets('the remote moves focus and OK presses the key', (tester) async {
    await pumpPage(tester);

    expect(find.text('Key: —'), findsOneWidget);
    expect(find.text('Pressed: 0'), findsOneWidget);

    // Focus starts on the TV, so the first arrow lands on a key.
    await tapWidget(tester, find.byIcon(Icons.arrow_downward));
    expect(find.text('Key: —'), findsNothing);
    expect(find.textContaining('Key:'), findsOneWidget);

    final focused = find.textContaining('Key:').evaluate().single;
    final focusedLabel = (focused.widget as Text).data!.substring(5);
    expect(focusedLabel, isNotEmpty);

    await tapWidget(tester, find.text('OK'));
    expect(find.text('Pressed: 1'), findsOneWidget);
    expect(find.text('Pressed $focusedLabel'), findsOneWidget);
  });

  testWidgets('clear empties the TV', (tester) async {
    await pumpPage(tester);

    await tapWidget(tester, find.byIcon(Icons.arrow_downward));
    await tapWidget(tester, find.text('OK'));
    expect(find.text('Pressed: 1'), findsOneWidget);

    await tapWidget(tester, find.text('Clear'));
    expect(find.text('Cursor: 0'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('Nothing typed yet'),
      ),
      findsOneWidget,
    );
    expect(find.text('Cleared'), findsOneWidget);
  });
}
