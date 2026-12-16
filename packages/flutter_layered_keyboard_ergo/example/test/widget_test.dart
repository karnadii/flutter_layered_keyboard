import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _wideView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1100, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the typed split resolves, mirrors and shows', (tester) async {
    _wideView(tester);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    // Three rows in two columns and a thumb, mirrored to the other half.
    expect(find.textContaining('14 points'), findsOneWidget);
    expect(find.text('Q'), findsWidgets);
    expect(find.byType(KeymapView), findsOneWidget);
    expect(find.textContaining('toYaml()'), findsOneWidget);
  });

  testWidgets('fits a 360 px phone in either brightness', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpWidget(const ExampleApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$brightness');
    }
  });
}
