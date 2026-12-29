import 'package:flutter/foundation.dart';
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
          haptics.hapticFor(KeyboardFeedbackEvent(type, key: _a));

      expect(pulse(KeyboardFeedbackType.press), KeyboardHapticType.key);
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
      expect(pulse(KeyboardFeedbackType.repeat), KeyboardHapticType.key);
      expect(pulse(KeyboardFeedbackType.detent), KeyboardHapticType.selection);
      expect(pulse(KeyboardFeedbackType.gesture), KeyboardHapticType.medium);
      expect(pulse(KeyboardFeedbackType.limit), KeyboardHapticType.selection);
    });

    test('leaves out detents that follow too fast', () async {
      // The key pulse is the light one away from Android.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      var now = Duration.zero;
      KeyboardHapticFeedback.debugClock = () => now;
      addTearDown(() => KeyboardHapticFeedback.debugClock = null);
      void detentAt(int milliseconds) {
        now = Duration(hours: 1, milliseconds: milliseconds);
        haptics.perform(
          const KeyboardFeedbackEvent(KeyboardFeedbackType.detent),
        );
      }

      final calls = await recordHaptics(() {
        detentAt(0);
        detentAt(0);
        detentAt(16);
        detentAt(31);
        // Keys are never left out.
        haptics.perform(
          const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
        );
        haptics.perform(
          const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
        );
      });
      const vibrate = 'HapticFeedback.vibrate:HapticFeedbackType';
      expect(calls, [
        '$vibrate.selectionClick',
        '$vibrate.selectionClick',
        '$vibrate.lightImpact',
        '$vibrate.lightImpact',
      ]);
    });

    test('presses modifiers harder and softens a held backspace', () {
      expect(
        haptics.hapticFor(
          const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _shift),
        ),
        KeyboardHapticType.heavy,
      );
      expect(
        haptics.hapticFor(
          const KeyboardFeedbackEvent(
            KeyboardFeedbackType.repeat,
            key: _backspace,
          ),
        ),
        KeyboardHapticType.selection,
      );
    });

    test('a one-shot modifier is a modifier key', () {
      KeyboardFeedbackEvent press(KeyboardAction action) =>
          KeyboardFeedbackEvent(
            KeyboardFeedbackType.press,
            key: KeyBinding(action: action),
          );
      const haptics = KeyboardHapticFeedback();
      for (final action in const [
        KeyboardAction.shift(),
        KeyboardAction.capsLock(),
        KeyboardAction.modifier(ModifierType.ctrl),
        KeyboardAction.oneShotModifier(ModifierType.ctrl),
        KeyboardAction.layerTo('a'),
        KeyboardAction.layerSticky('a'),
      ]) {
        expect(press(action).isModifierKey, isTrue, reason: '$action');
        expect(haptics.hapticFor(press(action)), haptics.modifierPress);
      }
      expect(press(const KeyboardAction.character('a')).isModifierKey, isFalse);
      expect(
        const KeyboardFeedbackEvent(KeyboardFeedbackType.press).isModifierKey,
        isFalse,
      );
    });

    test('the key pulse is medium on Android and light on iOS', () async {
      Future<List<String>> keyCallsOn(TargetPlatform platform) {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        return recordHaptics(() {
          haptics.perform(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
          );
        });
      }

      expect(await keyCallsOn(TargetPlatform.android), [
        'HapticFeedback.vibrate:HapticFeedbackType.mediumImpact',
      ]);
      expect(await keyCallsOn(TargetPlatform.iOS), [
        'HapticFeedback.vibrate:HapticFeedbackType.lightImpact',
      ]);
    });

    test('performs one platform call, or none', () async {
      final calls = await recordHaptics(() {
        for (final pulse in KeyboardHapticType.values) {
          KeyboardHapticFeedback(press: pulse).perform(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
          );
        }
        KeyboardFeedback.none.perform(
          const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
        );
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
    // A key is not a sensor.
    expect(feedback.events.every((event) => event.sensorId == null), isTrue);
    expect(feedback.events.every((event) => event.sensor == null), isTrue);
    expect(feedback.events.every((event) => !event.isObscured), isTrue);
  });

  group('KeyboardFeedbackEvent', () {
    test('compares by value and copies with a field replaced', () {
      const event = KeyboardFeedbackEvent(
        KeyboardFeedbackType.detent,
        sensorId: 'encoder',
        count: 3,
      );
      expect(
        event,
        const KeyboardFeedbackEvent(
          KeyboardFeedbackType.detent,
          sensorId: 'encoder',
          count: 3,
        ),
      );
      expect(event.copyWith(count: 1).count, 1);
      expect(event.copyWith(count: 1).sensorId, 'encoder');
      expect(event.toString(), contains('detent'));
      expect(event.toString(), contains('encoder'));
    });
  });

  group('KeyboardFeedback.all', () {
    test('a part that throws does not stop the others', () {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);

      final before = RecordingFeedback();
      final after = RecordingFeedback();
      KeyboardFeedback.all([before, const _ThrowingFeedback(), after]).perform(
        const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
      );

      expect(before.events, hasLength(1));
      expect(after.events, hasLength(1));
      expect(errors, hasLength(1));
      expect(errors.single.exception, isA<StateError>());
    });

    test('equal lists give equal feedback', () {
      final first = RecordingFeedback();
      final second = RecordingFeedback();

      expect(
        KeyboardFeedback.all([first, second]),
        KeyboardFeedback.all([first, second]),
      );
      expect(
        KeyboardFeedback.all([first, second]).hashCode,
        KeyboardFeedback.all([first, second]).hashCode,
      );
      expect(
        KeyboardFeedback.all([first]),
        isNot(KeyboardFeedback.all([first, second])),
      );
    });
  });

  group('SystemSoundFeedback', () {
    Future<List<String>> recordSounds(void Function() run) async {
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

    test(
      'clicks on press and repeat, and ticks on detents when asked',
      () async {
        const click = SystemSoundFeedback();

        Future<List<String>> play(
          KeyboardFeedbackEvent event, [
          SystemSoundFeedback? feedback,
        ]) => recordSounds(() => (feedback ?? click).perform(event));

        expect(
          await play(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _a),
          ),
          ['SystemSound.play:SystemSoundType.click'],
        );
        expect(
          await play(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.repeat, key: _a),
          ),
          ['SystemSound.play:SystemSoundType.click'],
        );
        expect(
          await play(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.release, key: _a),
          ),
          isEmpty,
        );
        expect(
          await play(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.detent, count: 2),
          ),
          isEmpty,
        );
        expect(
          await play(
            const KeyboardFeedbackEvent(KeyboardFeedbackType.detent, count: 2),
            const SystemSoundFeedback(shouldPlayDetents: true),
          ),
          ['SystemSound.play:SystemSoundType.tick'],
        );
      },
    );

    testWidgets('a tapped key plays the click', (tester) async {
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
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          feedback: const SystemSoundFeedback(),
        ),
      );

      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();

      expect(calls.where((call) => call.startsWith('SystemSound.play')), [
        'SystemSound.play:SystemSoundType.click',
      ]);
    });
  });

  group('KeyboardFeedbackSettings', () {
    test('goes to JSON and back', () {
      const settings = KeyboardFeedbackSettings(
        enableHaptics: false,
        enableSounds: true,
        enableSensorFeedback: false,
      );

      expect(settings.toJson(), {
        'enableHaptics': false,
        'enableSounds': true,
        'enableSensorFeedback': false,
      });
      expect(KeyboardFeedbackSettings.fromJson(settings.toJson()), settings);
      expect(
        settings.copyWith(enableSounds: false),
        const KeyboardFeedbackSettings(
          enableHaptics: false,
          enableSensorFeedback: false,
        ),
      );
    });

    test('broken JSON falls back to the defaults and never throws', () {
      expect(
        KeyboardFeedbackSettings.fromJson(const {
          'enableHaptics': 'yes',
          'enableSounds': 1,
          'somethingElse': true,
        }),
        const KeyboardFeedbackSettings(),
      );
      expect(
        KeyboardFeedbackSettings.fromJson(const {'enableSounds': true}),
        const KeyboardFeedbackSettings(enableSounds: true),
      );
    });

    testWidgets('each switch chooses what answers a key press', (tester) async {
      Future<(RecordingFeedback, RecordingFeedback)> tapWith(
        KeyboardFeedbackSettings settings,
      ) async {
        final haptics = RecordingFeedback();
        final sounds = RecordingFeedback();
        final controller = LayeredKeyboardController(
          keymap: keymapOf(const [
            [_a],
          ]),
        );
        addTearDown(controller.dispose);
        await pumpHosted(
          tester,
          LayeredKeyboard(
            controller: controller,
            feedback: settings.toFeedback(haptics: haptics, sounds: sounds),
          ),
        );
        await tester.tap(find.text('a'));
        await tester.pumpAndSettle();
        return (haptics, sounds);
      }

      // Haptics on, sounds off: only haptics hear the press.
      var (haptics, sounds) = await tapWith(const KeyboardFeedbackSettings());
      expect(haptics.types, contains(KeyboardFeedbackType.press));
      expect(sounds.events, isEmpty);

      // Sounds on, haptics off: only sounds hear it.
      (haptics, sounds) = await tapWith(
        const KeyboardFeedbackSettings(
          enableHaptics: false,
          enableSounds: true,
        ),
      );
      expect(haptics.events, isEmpty);
      expect(sounds.types, contains(KeyboardFeedbackType.press));

      // Both off: nothing hears it.
      (haptics, sounds) = await tapWith(
        const KeyboardFeedbackSettings(enableHaptics: false),
      );
      expect(haptics.events, isEmpty);
      expect(sounds.events, isEmpty);
    });
  });
}

class _ThrowingFeedback implements KeyboardFeedback {
  const _ThrowingFeedback();

  @override
  void perform(KeyboardFeedbackEvent event) => throw StateError('boom');
}
