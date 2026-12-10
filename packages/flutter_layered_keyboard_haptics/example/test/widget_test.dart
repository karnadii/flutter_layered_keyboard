import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard_haptics_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the modes, the strength and the capabilities', (
    tester,
  ) async {
    // The phone answers for its capabilities, as the plugin does.
    const channel = MethodChannel('flutter_layered_keyboard_haptics');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getCapabilities') {
            return <String, Object?>{
              'hasVibrator': true,
              'hasAmplitudeControl': true,
              'isTouchVibrationEnabled': null,
            };
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    expect(find.text('Follow system'), findsOneWidget);
    expect(find.text('Always'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);

    await tester.tap(find.text('Always'));
    await tester.pumpAndSettle();
    expect(find.text('Strength: 50%'), findsOneWidget);

    // The capabilities are below the fold of the list.
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Has vibrator:'), findsOneWidget);
    expect(find.textContaining('Touch vibration:'), findsOneWidget);
  });
}
