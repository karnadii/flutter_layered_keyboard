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
  testWidgets('the bracketless raw layout imports and shows', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('Imported 21 keys'), findsOneWidget);
    expect(find.text('Caps Lock'), findsOneWidget);
    expect(find.text('Tab'), findsOneWidget);
    expect(find.byType(KeymapView), findsOneWidget);
  });
}
