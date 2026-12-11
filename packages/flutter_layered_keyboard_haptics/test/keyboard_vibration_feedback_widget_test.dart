import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_haptics/flutter_layered_keyboard_haptics.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _channel = MethodChannel(
  'flutter_layered_keyboard_haptics',
);

void main() {
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  void useAndroid() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  Future<void> pumpKeyboard(
    WidgetTester tester,
    KeyboardFeedback feedback,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => MediaQuery(
          data: MediaQuery.of(context),
          child: Overlay.wrap(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 400,
                child: LayeredKeyboard(
                  controller: controller,
                  feedback: feedback,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tapping a key vibrates', (tester) async {
    useAndroid();
    await pumpKeyboard(
      tester,
      const KeyboardVibrationFeedback(mode: KeyboardVibrationMode.always),
    );

    await tester.tap(find.text('a').first);
    await tester.pump();

    expect(calls, hasLength(1));
    expect(calls.single.method, 'vibrate');
    final args = (calls.single.arguments as Map<dynamic, dynamic>)
        .cast<String, Object?>();
    expect(args['mode'], 'always');
    expect(args['effect'], 'key');
    expect(args['durationMs'], 20);
    // Reset here, not only in tearDown: on some Flutter versions the
    // invariant check runs before tearDown callbacks.
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('with the mode off, tapping a key stays quiet', (tester) async {
    useAndroid();
    await pumpKeyboard(
      tester,
      const KeyboardVibrationFeedback(mode: KeyboardVibrationMode.off),
    );

    await tester.tap(find.text('a').first);
    await tester.pump();

    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });
}
