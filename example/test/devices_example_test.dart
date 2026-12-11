import 'package:flutter_layered_keyboard_example/devices_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _chip(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

void main() {
  testWidgets('the devices page shows what the devices hold', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DevicesExample())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Devices'), findsOneWidget);
    expect(_chip(tester, const Key('devices-keyboard')), 'nothing held');
    expect(_chip(tester, const Key('devices-gamepad')), contains('hat'));

    final gesture = await tester.startGesture(tester.getCenter(find.text('W')));
    await tester.pump();
    expect(_chip(tester, const Key('devices-keyboard')), 'W');
    expect(find.text('down W'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(_chip(tester, const Key('devices-keyboard')), 'nothing held');
    expect(find.text('up W'), findsOneWidget);
  });
}
