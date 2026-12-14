import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('a layout written in Dart shows and exports', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('in Dart'), findsOneWidget);
    expect(find.text('Tab'), findsOneWidget);
    expect(find.text('Backspace'), findsOneWidget);
    expect(find.byType(KeymapView), findsOneWidget);
    // The exported source is shown under the board.
    expect(find.textContaining('toSource()'), findsOneWidget);
  });
}
