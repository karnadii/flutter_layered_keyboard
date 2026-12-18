import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the Vibration package switch routes typing through it', (
    tester,
  ) async {
    const channel = MethodChannel('flutter_layered_keyboard_haptics');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typing'));
    await tester.pumpAndSettle();

    // Core haptics by default: typing says nothing on this channel.
    // The empty field auto-capitalizes, so the key reads Q.
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'vibrate'), isEmpty);

    // Switching to the companion package routes the next key through it.
    await tester.ensureVisible(find.text('Vibration package'));
    await tester.tap(find.text('Vibration package'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Always'));
    await tester.tap(find.text('Always'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('w'));
    await tester.pumpAndSettle();

    final vibrate = calls.where((call) => call.method == 'vibrate').toList();
    expect(vibrate, isNotEmpty);
    final args = vibrate.last.arguments as Map<dynamic, dynamic>?;
    expect(args?['mode'], 'always');
    expect(args?['effect'], 'key');
  });
}
