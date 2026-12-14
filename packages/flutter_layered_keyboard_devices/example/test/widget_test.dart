import 'package:flutter_layered_keyboard_devices_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('keys hold device keys and buttons, shown as text', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    expect(find.text('Keyboard held: nothing'), findsOneWidget);
    expect(find.textContaining('No events yet'), findsOneWidget);

    final keyGesture = await tester.startGesture(
      tester.getCenter(find.text('W')),
    );
    await tester.pump();
    expect(find.text('Keyboard held: W'), findsOneWidget);
    expect(find.textContaining('down W'), findsOneWidget);

    await keyGesture.up();
    await tester.pump();
    expect(find.text('Keyboard held: nothing'), findsOneWidget);
    expect(find.textContaining('up W'), findsOneWidget);

    final mouseGesture = await tester.startGesture(
      tester.getCenter(find.text('Left')),
    );
    await tester.pump();
    expect(find.text('Mouse held: left'), findsOneWidget);
    expect(find.textContaining('mouse left down'), findsOneWidget);

    await mouseGesture.up();
    await tester.pump();
    expect(find.text('Mouse held: nothing'), findsOneWidget);
  });
}
