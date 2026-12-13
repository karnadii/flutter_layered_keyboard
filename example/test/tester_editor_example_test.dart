import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard_example/editor/keymap_editor_page.dart';
import 'package:flutter_layered_keyboard_example/tester/keyboard_tester_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the tester marks physical keys that went down', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KeyboardTesterPage())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tested 0 keys'), findsOneWidget);
    expect(find.text('Esc'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(find.text('Tested 1 keys'), findsOneWidget);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    await tester.pump();

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('Tested 0 keys'), findsOneWidget);
  });

  testWidgets('the editor assigns a binding and exports it', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KeymapEditorPage())),
    );
    await tester.pumpAndSettle();

    // Both layers of the keymap are shown at once.
    expect(find.text('base'), findsOneWidget);
    expect(find.text('lower'), findsOneWidget);
    expect(find.textContaining('keymap editor'), findsOneWidget);
    expect(find.textContaining('shift z x c v b n m'), findsOneWidget);

    await tester.tap(find.text('b'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selected s25'), findsOneWidget);
    expect(find.text('Assign s25 on the base layer'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Z'));
    await tester.pumpAndSettle();

    // The dialog closed, the key was edited, and the export shows it.
    expect(find.text('Assign s25 on the base layer'), findsNothing);
    expect(find.textContaining('shift z x c v z n m'), findsOneWidget);
  });
}
