import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_haptics/flutter_layered_keyboard_haptics.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _channel = MethodChannel(
  'flutter_layered_keyboard_haptics',
);

Map<String, Object?> _argsOf(MethodCall call) =>
    (call.arguments as Map<dynamic, dynamic>).cast<String, Object?>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  late Object? capabilitiesResult;
  // Never goes back, so one test's detent is never within the limit of
  // the next one's.
  var now = const Duration(days: 365);

  setUp(() {
    calls = [];
    capabilitiesResult = null;
    KeyboardVibrationFeedback.debugClock = () => now;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          if (call.method == 'getCapabilities') return capabilitiesResult;
          return null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    KeyboardVibrationFeedback.debugClock = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  KeyboardFeedbackEvent event(KeyboardFeedbackType type, {KeyBinding? key}) =>
      KeyboardFeedbackEvent(type, key: key);

  // What each event must send, as (effect, milliseconds); null is silence.
  final cases = <(String, KeyboardFeedbackEvent, (String, int)?)>[
    (
      'press',
      event(KeyboardFeedbackType.press, key: KeyBinding.character('a')),
      ('key', 20),
    ),
    (
      'modifier press',
      event(KeyboardFeedbackType.press, key: const KeyBinding.shift()),
      ('strong', 45),
    ),
    (
      'release',
      event(KeyboardFeedbackType.release, key: KeyBinding.character('a')),
      null,
    ),
    ('long press', event(KeyboardFeedbackType.longPress), ('strong', 45)),
    (
      'alternate hover',
      event(KeyboardFeedbackType.alternateHover),
      ('tick', 10),
    ),
    ('cursor move', event(KeyboardFeedbackType.cursorMove), ('tick', 10)),
    ('delete word', event(KeyboardFeedbackType.deleteWord), ('strong', 45)),
    (
      'repeat',
      event(KeyboardFeedbackType.repeat, key: KeyBinding.character('a')),
      ('key', 20),
    ),
    (
      'backspace repeat',
      event(KeyboardFeedbackType.repeat, key: const KeyBinding.backspace()),
      ('tick', 10),
    ),
    (
      'one-shot modifier press',
      event(
        KeyboardFeedbackType.press,
        key: const KeyBinding(
          action: KeyboardAction.oneShotModifier(ModifierType.ctrl),
        ),
      ),
      ('strong', 45),
    ),
    ('detent', event(KeyboardFeedbackType.detent), ('tick', 10)),
    ('gesture', event(KeyboardFeedbackType.gesture), ('strong', 45)),
    ('limit', event(KeyboardFeedbackType.limit), ('tick', 10)),
  ];

  group('every event in every mode', () {
    for (final mode in [
      KeyboardVibrationMode.followSystem,
      KeyboardVibrationMode.always,
    ]) {
      group('$mode', () {
        for (final (name, theEvent, expected) in cases) {
          test(name, () {
            // Each detent stands alone, past the limit of the last one.
            now += const Duration(minutes: 1);
            final feedback = KeyboardVibrationFeedback(mode: mode);
            feedback.perform(theEvent);
            if (expected == null) {
              expect(calls, isEmpty);
            } else {
              expect(calls, hasLength(1));
              expect(calls.single.method, 'vibrate');
              final args = _argsOf(calls.single);
              expect(args['mode'], mode.name);
              expect(args['effect'], expected.$1);
              expect(args['durationMs'], expected.$2);
              expect(args['amplitude'], isA<int>());
              expect(args['strength'], isA<double>());
            }
          });
        }
      });
    }

    test('off answers nothing', () {
      const feedback = KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.off,
      );
      for (final (_, theEvent, _) in cases) {
        now += const Duration(minutes: 1);
        feedback.perform(theEvent);
      }
      expect(calls, isEmpty);
    });
  });

  group('strength', () {
    int amplitudeFor(double strength, KeyboardFeedbackEvent theEvent) {
      calls.clear();
      now += const Duration(minutes: 1);
      KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
        strength: strength,
      ).perform(theEvent);
      return _argsOf(calls.single)['amplitude']! as int;
    }

    final press = event(
      KeyboardFeedbackType.press,
      key: KeyBinding.character('a'),
    );
    final detent = event(KeyboardFeedbackType.detent);

    test('scales the amplitude a pulse carries', () {
      expect(amplitudeFor(1, press), 255);
      expect(amplitudeFor(0.5, press), 128);
      expect(amplitudeFor(0.25, press), 64);
      // A tick is a fraction of a press at the same strength.
      expect(amplitudeFor(1, detent), 102);
      expect(amplitudeFor(0.5, detent), 51);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final mode in KeyboardVibrationMode.values) {
        test('zero is silent on $platform in $mode', () {
          debugDefaultTargetPlatformOverride = platform;
          now += const Duration(minutes: 1);
          KeyboardVibrationFeedback(mode: mode, strength: 0).perform(press);
          expect(calls, isEmpty);
        });
      }
    }

    test('a silent detent does not throttle the next audible detent', () {
      now += const Duration(minutes: 1);
      const KeyboardVibrationFeedback(strength: 0).perform(detent);
      const KeyboardVibrationFeedback(strength: 1).perform(detent);
      expect(calls, hasLength(1));
    });

    test('is asserted to 0 to 1', () {
      expect(
        () => KeyboardVibrationFeedback(strength: 1.5),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => KeyboardVibrationFeedback(strength: -0.5),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('the detent limit', () {
    test('answers at most one detent per 30 ms', () {
      const feedback = KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
      );
      final detent = event(KeyboardFeedbackType.detent);
      // Past any detent an earlier test answered.
      now += const Duration(minutes: 1);
      feedback.perform(detent);
      expect(calls, hasLength(1));

      now += const Duration(milliseconds: 10);
      feedback.perform(detent);
      expect(calls, hasLength(1));

      // A press in between is not a detent and still answers.
      feedback.perform(
        event(KeyboardFeedbackType.press, key: KeyBinding.character('a')),
      );
      expect(calls, hasLength(2));

      now += const Duration(milliseconds: 20);
      feedback.perform(detent);
      expect(calls, hasLength(3));
    });
  });

  group('platforms', () {
    test('iOS answers with the same call', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      const KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
        strength: 1,
      ).perform(
        event(KeyboardFeedbackType.press, key: KeyBinding.character('a')),
      );
      expect(calls, hasLength(1));
      final args = _argsOf(calls.single);
      expect(args['mode'], 'always');
      expect(args['effect'], 'key');
      expect(args['amplitude'], 255);
    });

    test('other platforms do nothing', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      const KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
      ).perform(
        event(KeyboardFeedbackType.press, key: KeyBinding.character('a')),
      );
      expect(calls, isEmpty);
    });

    test('a missing plugin never throws', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
      const feedback = KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
      );
      expect(
        () => feedback.perform(
          event(KeyboardFeedbackType.press, key: KeyBinding.character('a')),
        ),
        returnsNormally,
      );
      // Let the failed call land: it must stay swallowed.
      await Future<void>.delayed(Duration.zero);
      expect(
        await KeyboardVibrationCapabilities.load(),
        const KeyboardVibrationCapabilities(
          hasVibrator: false,
          hasAmplitudeControl: false,
        ),
      );
    });
  });

  group('capabilities', () {
    test('reads what the phone reports', () async {
      capabilitiesResult = <String, Object?>{
        'hasVibrator': true,
        'hasAmplitudeControl': false,
        'isTouchVibrationEnabled': true,
      };
      expect(
        await KeyboardVibrationCapabilities.load(),
        const KeyboardVibrationCapabilities(
          hasVibrator: true,
          hasAmplitudeControl: false,
          isTouchVibrationEnabled: true,
        ),
      );
    });

    test('a touch setting that is off, and one that is unknown', () async {
      capabilitiesResult = <String, Object?>{
        'hasVibrator': true,
        'hasAmplitudeControl': true,
        'isTouchVibrationEnabled': false,
      };
      expect(
        (await KeyboardVibrationCapabilities.load()).isTouchVibrationEnabled,
        isFalse,
      );

      capabilitiesResult = <String, Object?>{
        'hasVibrator': true,
        'hasAmplitudeControl': true,
        'isTouchVibrationEnabled': null,
      };
      expect(
        (await KeyboardVibrationCapabilities.load()).isTouchVibrationEnabled,
        isNull,
      );
    });

    test('an answer with nothing in it reports nothing', () async {
      capabilitiesResult = <String, Object?>{};
      expect(
        await KeyboardVibrationCapabilities.load(),
        const KeyboardVibrationCapabilities(
          hasVibrator: false,
          hasAmplitudeControl: false,
        ),
      );
    });
  });

  group('the feedback itself', () {
    test('equal settings are equal feedback', () {
      const first = KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
        strength: 0.7,
      );
      const second = KeyboardVibrationFeedback(
        mode: KeyboardVibrationMode.always,
        strength: 0.7,
      );
      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(
        first,
        isNot(
          const KeyboardVibrationFeedback(mode: KeyboardVibrationMode.always),
        ),
      );
      expect(first, isNot(const KeyboardVibrationFeedback(strength: 0.7)));
      expect(
        first.toString(),
        'KeyboardVibrationFeedback('
        'mode: KeyboardVibrationMode.always, strength: 0.7)',
      );
    });
  });
}
