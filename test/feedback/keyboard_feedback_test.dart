import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _shift = KeyBinding.shift();
const _backspace = KeyBinding.backspace();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The platform haptic calls made by [run].
  Future<List<String>> recordHaptics(void Function() run) async {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add('${call.method}:${call.arguments}');
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    run();
    await Future<void>.delayed(Duration.zero);
    return calls;
  }

  group('KeyboardHapticFeedback', () {
    const haptics = KeyboardHapticFeedback();

    test('chooses a pulse for each interaction', () {
      KeyboardHapticType pulse(KeyboardFeedbackType type) =>
          haptics.hapticFor(type, key: _a);

      expect(pulse(KeyboardFeedbackType.press), KeyboardHapticType.light);
      expect(pulse(KeyboardFeedbackType.release), KeyboardHapticType.none);
      expect(pulse(KeyboardFeedbackType.longPress), KeyboardHapticType.medium);
      expect(
        pulse(KeyboardFeedbackType.alternateHover),
        KeyboardHapticType.selection,
      );
      expect(
        pulse(KeyboardFeedbackType.cursorMove),
        KeyboardHapticType.selection,
      );
      expect(pulse(KeyboardFeedbackType.deleteWord), KeyboardHapticType.medium);
      expect(pulse(KeyboardFeedbackType.repeat), KeyboardHapticType.light);
      expect(
        pulse(KeyboardFeedbackType.wheelDetent),
        KeyboardHapticType.selection,
      );
    });

    test('presses modifiers harder and softens a held backspace', () {
      expect(
        haptics.hapticFor(KeyboardFeedbackType.press, key: _shift),
        KeyboardHapticType.heavy,
      );
      expect(
        haptics.hapticFor(KeyboardFeedbackType.repeat, key: _backspace),
        KeyboardHapticType.selection,
      );
    });

    test('performs one platform call, or none', () async {
      final calls = await recordHaptics(() {
        for (final pulse in KeyboardHapticType.values) {
          KeyboardHapticFeedback(press: pulse)
              .perform(KeyboardFeedbackType.press, key: _a);
        }
        KeyboardFeedback.none.perform(KeyboardFeedbackType.press, key: _a);
      });

      expect(calls, hasLength(KeyboardHapticType.values.length - 1));
    });

    test('compares by value', () {
      const quiet = KeyboardHapticFeedback(press: KeyboardHapticType.none);

      expect(haptics, const KeyboardHapticFeedback());
      expect(haptics.hashCode, const KeyboardHapticFeedback().hashCode);
      expect(haptics, isNot(quiet));
    });
  });

  testWidgets('a keyboard reports each interaction to its feedback', (
    tester,
  ) async {
    final feedback = RecordingFeedback();
    final controller = LayeredKeyboardController(
      keymap: keymapOf(const [
        [_a],
      ]),
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      LayeredKeyboard(controller: controller, feedback: feedback),
    );

    await tester.tap(find.text('a'));
    await tester.pumpAndSettle();

    expect(feedback.types, [
      KeyboardFeedbackType.press,
      KeyboardFeedbackType.release,
    ]);
    expect(feedback.keys, everyElement(_a));
  });
}
