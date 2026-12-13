import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_layered_keyboard_example/ergo_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1100, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the Ergogen page shows the split demo board', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ErgoExample())),
    );
    await tester.pumpAndSettle();

    final points = ErgoConfig.parseYaml(ergoDemoSource).resolve().points;
    expect(find.textContaining('${points.length} points'), findsOneWidget);
    expect(find.text('H'), findsWidgets);
  });
}
