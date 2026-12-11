import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/touchpad_example.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: TouchpadExample())),
  );
  await tester.pumpAndSettle();
}

String _layers(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('touchpad-layer'))).data!;

void main() {
  testWidgets('the touchpad page builds', (tester) async {
    await _pump(tester);
    expect(find.byType(LayeredKeyboard), findsOneWidget);
    expect(find.text('Touchpad'), findsOneWidget);
    expect(_layers(tester), 'base');
  });

  testWidgets('the middle button is a middle click', (tester) async {
    await _pump(tester);

    await tester.tap(find.bySemanticsLabel('Middle button'));
    await tester.pumpAndSettle();

    expect(find.text('mouse middle down'), findsOneWidget);
    expect(_layers(tester), 'base');
  });

  testWidgets('a double tap zooms in without dropping a pin', (tester) async {
    await _pump(tester);
    double zoom() => tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera
        .zoom;
    expect(zoom(), closeTo(13, 0.01));

    final pad = tester.getCenter(find.byKey(const ValueKey('region:pad')));
    for (var i = 0; i < 2; i++) {
      final gesture = await tester.startGesture(pad);
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 600));

    expect(zoom(), greaterThan(13.5));
    expect(find.textContaining('0 pins'), findsOneWidget);
  });

  testWidgets('a slow double tap zooms without leaving its pin', (
    tester,
  ) async {
    await _pump(tester);
    double zoom() => tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera
        .zoom;
    final pad = tester.getCenter(find.byKey(const ValueKey('region:pad')));

    // First tap: its click lands (after the tap delay) and drops a pin.
    var gesture = await tester.startGesture(pad);
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('1 pins'), findsOneWidget);

    // Second tap just past the click delay but inside the double-tap
    // window: zooms in and takes the first tap's pin back.
    gesture = await tester.startGesture(pad);
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));

    expect(zoom(), greaterThan(13.5));
    expect(find.textContaining('0 pins'), findsOneWidget);
  });

  testWidgets('a three-finger swipe changes the city', (tester) async {
    await _pump(tester);
    expect(find.textContaining('Kyoto'), findsOneWidget);

    final pad = tester.getCenter(find.byKey(const ValueKey('region:pad')));
    final fingers = [
      for (var i = 0; i < 3; i++)
        await tester.startGesture(pad + Offset(i * 40 - 40, 0)),
    ];
    for (var step = 0; step < 10; step++) {
      for (final finger in fingers) {
        await finger.moveBy(const Offset(8, 0));
      }
    }
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.pumpAndSettle(const Duration(milliseconds: 20));

    expect(find.textContaining('Lisbon'), findsOneWidget);
  });

  testWidgets('a pinch on the pad zooms the map', (tester) async {
    await _pump(tester);
    double zoom() => tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera
        .zoom;
    expect(zoom(), closeTo(13, 0.01));

    final pad = tester.getCenter(find.byKey(const ValueKey('region:pad')));
    final left = await tester.startGesture(pad - const Offset(30, 0));
    final right = await tester.startGesture(pad + const Offset(30, 0));
    for (var step = 0; step < 10; step++) {
      await left.moveBy(const Offset(-8, 0));
      await right.moveBy(const Offset(8, 0));
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(zoom(), greaterThan(13.5));
    expect(
      tester.widget<Text>(find.byKey(const Key('touchpad-gesture'))).data,
      startsWith('2 fingers pinch'),
    );
  });

  testWidgets('the gestures of another system can be picked', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('GNOME'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_layers(tester), 'base');
  });
}
