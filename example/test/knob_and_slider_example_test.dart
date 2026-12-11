import 'package:flutter_layered_keyboard_example/knobs_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _glowValue(WidgetTester tester) =>
    tester.getSemantics(find.bySemanticsLabel('Glow size')).value;

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// A tall enough view for the scene, chips and log to be onstage.
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the knob and slider page builds', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KnobAndSliderExample())),
    );
    await _pump(tester);

    expect(find.text('Knob and slider'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('knob-swarm'))).data, '36');
  });

  testWidgets('the glow slider drives the glow', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KnobAndSliderExample())),
    );
    await _pump(tester);
    expect(_glowValue(tester), '45%');

    await tester.drag(
      find.byKey(const ValueKey('region:glow')),
      const Offset(600, 0),
    );
    await _pump(tester);
    expect(_glowValue(tester), '100%');
  });

  testWidgets('one detent of the encoder releases one firefly', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KnobAndSliderExample())),
    );
    await _pump(tester);
    expect(find.bySemanticsLabel('36 fireflies'), findsOneWidget);

    final encoder = tester.getRect(find.byKey(const ValueKey('region:swarm')));
    // Start on the encoder face (the slot's gap around it takes no
    // gesture), a little above its center.
    final radius = encoder.height * 0.3;
    final gesture = await tester.startGesture(
      encoder.center + Offset(0, -radius),
    );
    await tester.pump(const Duration(milliseconds: 500));
    // One detent is 15 degrees on a 24-detent encoder; turn just past it.
    await gesture.moveTo(
      encoder.center + Offset(radius * 0.342, -radius * 0.940),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.bySemanticsLabel('37 fireflies'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('knob-swarm'))).data, '37');
    expect(find.text('swarm +1 → 37'), findsOneWidget);

    await gesture.up();
    await _pump(tester);
  });
}
