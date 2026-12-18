import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the menu Appearance item opens the picker and applies a theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    // Narrow screens navigate by drawer.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    // The toolbar's menu button opens the menu; Appearance is on its
    // second page.
    await tester.tap(find.byIcon(KeyboardIcons.gridView));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text('Appearance'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppearancePanel), findsOneWidget);

    // Two themes per page: Windows Dark is on the last page.
    final row = find.byKey(const ValueKey('theme-option-Windows Dark'));
    var turns = 0;
    while (row.evaluate().isEmpty && turns < 5) {
      // A drag of most of a page width turns exactly one page; a fling
      // can ballistically skip one and never build its cards.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      turns++;
    }
    await tester.tap(row);
    await tester.pumpAndSettle();

    // The check only appears once the host applies the picked theme.
    expect(
      find.descendant(of: row, matching: find.byIcon(KeyboardIcons.done)),
      findsOneWidget,
    );
  });
}
