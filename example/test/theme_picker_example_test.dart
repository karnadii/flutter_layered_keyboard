import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the menu Theme item opens the picker and applies a theme', (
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
    await tester.tap(find.text('Typing'));
    await tester.pumpAndSettle();

    // The toolbar's menu button opens the menu; Theme is on its
    // second page.
    await tester.tap(find.byIcon(KeyboardIcons.gridView));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(PageView), matching: find.text('Theme')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ThemePanel), findsOneWidget);

    final row = find.byKey(const ValueKey('theme-option-Windows Dark'));
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.descendant(
        of: find.byType(ThemePanel),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    // The check only appears once the host applies the picked theme.
    expect(
      find.descendant(of: row, matching: find.byIcon(KeyboardIcons.done)),
      findsOneWidget,
    );
  });
}
