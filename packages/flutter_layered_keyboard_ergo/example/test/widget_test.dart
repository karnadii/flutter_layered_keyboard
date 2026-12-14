import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _wideView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1100, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the YAML split resolves, mirrors and shows', (tester) async {
    _wideView(tester);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    // Two columns of three rows, mirrored to the other half.
    expect(find.textContaining('12 points'), findsOneWidget);
    expect(find.text('H'), findsWidgets);
    expect(find.byType(KeymapView), findsOneWidget);
  });
}
