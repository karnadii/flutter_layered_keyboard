import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard_example/editor_example.dart';
import 'package:flutter_layered_keyboard_example/tester_example.dart';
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
      const MaterialApp(home: Scaffold(body: TesterExample())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tested 0 keys'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(find.text('Tested 1 keys'), findsOneWidget);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    await tester.pump();

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('Tested 0 keys'), findsOneWidget);
  });

  testWidgets('the editor selects keys without typing', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EditorExample())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('b'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Selected auto:0:1'), findsOneWidget);

    await tester.tap(find.text('Mark selected as changed'));
    await tester.pump();
    expect(find.textContaining('Selected auto:0:1'), findsOneWidget);
  });
}
