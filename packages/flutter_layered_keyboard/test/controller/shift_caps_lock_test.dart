import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/controller/layered_keyboard_controller.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/input/text_editing_controller_target.dart';
import 'package:flutter_layered_keyboard/src/keymaps/letter_keymap.dart';
import 'package:flutter_layered_keyboard/src/models/key_binding.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_action.dart';
import 'package:flutter_layered_keyboard/src/models/keymap.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_layer.dart';
import 'package:flutter_layered_keyboard/src/models/layered_keyboard_event.dart';

void main() {
  group('Shift long-press caps lock', () {
    late Keymap keymap;

    setUp(() {
      // ignore: prefer_const_constructors
      final layer = KeyboardLayer.rows('default', []);
      keymap = Keymap(
        name: 'test',
        layers: [layer],
        defaultLayerName: 'default',
      );
    });

    const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');

    /// Creates a controller with a short long-press timer for fast tests.
    /// [now] is advanced manually in step with [FakeAsync.elapse].
    LayeredKeyboardController createController(DateTime Function() clock) {
      return LayeredKeyboardController(
        keymap: keymap,
        shiftLongPressDuration: const Duration(milliseconds: 100),
        clock: clock,
      );
    }

    test('caps lock is activated after long-press timer fires', () {
      fakeAsync((async) {
        var now = DateTime(2026, 1, 1);
        final controller = createController(() => now);

        KeyboardRuntime.of(controller).pressBinding(shiftKey);
        now = now.add(const Duration(milliseconds: 150));
        async.elapse(const Duration(milliseconds: 150));

        expect(
          controller.isCapsLocked,
          isTrue,
          reason: 'Caps lock should be active after long-press timer fires',
        );

        KeyboardRuntime.of(controller).releaseBinding(shiftKey);

        expect(
          controller.isCapsLocked,
          isTrue,
          reason: 'Caps lock should remain active after keyUp',
        );

        // The release consumes the long-press flag. There is no release tap;
        // the next distinct tap follows the normal Caps Lock toggle path.
        KeyboardRuntime.of(controller).tapBinding(shiftKey);

        expect(
          controller.isCapsLocked,
          isFalse,
          reason: 'The tap after a long-press release toggles caps off',
        );
        controller.dispose();
      });
    });

    test(
      'long-press release preserves caps lock until the next distinct tap',
      () {
        fakeAsync((async) {
          var now = DateTime(2026, 1, 1);
          final controller = createController(() => now);

          void elapse(int ms) {
            now = now.add(Duration(milliseconds: ms));
            async.elapse(Duration(milliseconds: ms));
          }

          KeyboardRuntime.of(controller).pressBinding(shiftKey);
          elapse(150);

          expect(
            controller.isCapsLocked,
            isTrue,
            reason: 'Caps lock activated by long-press timer',
          );

          // The gesture handler emits only keyUp for a long-press release; that
          // release consumes _shiftLongPressFired so the next tap is a normal
          // Caps Lock toggle instead of a swallowed "release tap".
          KeyboardRuntime.of(controller).releaseBinding(shiftKey);

          expect(
            controller.isCapsLocked,
            isTrue,
            reason: 'Caps lock should stay on after long-press release',
          );
          expect(controller.isShifted, isFalse);

          // The full flow:
          // long-press -> release (stays on) -> type -> tap to disable.
          KeyboardRuntime.of(controller).pressBinding(shiftKey);
          elapse(150);
          expect(controller.isCapsLocked, isTrue);

          // Only call releaseKey, NOT tapKey (simulates the release portion)
          KeyboardRuntime.of(controller).releaseBinding(shiftKey);

          // At this point, caps lock should still be active
          expect(
            controller.isCapsLocked,
            isTrue,
            reason:
                'Caps lock should persist after releasing shift following a long-press',
          );

          // Now user types a character - caps lock should still be active
          const charKey = KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
          );
          KeyboardRuntime.of(controller).tapBinding(charKey);

          // This passes because tapKey doesn't clear caps lock for characters
          expect(
            controller.isCapsLocked,
            isTrue,
            reason: 'Caps lock should persist while typing',
          );

          // Now user taps shift to disable caps lock
          KeyboardRuntime.of(controller).tapBinding(shiftKey);
          expect(
            controller.isCapsLocked,
            isFalse,
            reason: 'Tapping shift should turn off caps lock',
          );
          controller.dispose();
        });
      },
    );

    test('long-press then keyUp leaves caps locked until the next tap', () {
      fakeAsync((async) {
        var now = DateTime(2026, 1, 1);
        final controller = createController(() => now);

        KeyboardRuntime.of(controller).pressBinding(shiftKey);
        now = now.add(const Duration(milliseconds: 150));
        async.elapse(const Duration(milliseconds: 150));
        expect(controller.isCapsLocked, isTrue);

        // The gesture handler sends keyUp when the long press ends.
        KeyboardRuntime.of(controller).releaseBinding(shiftKey);

        expect(controller.isCapsLocked, isTrue);
        expect(controller.isShifted, isFalse);

        // The next distinct tap toggles caps off.
        KeyboardRuntime.of(controller).tapBinding(shiftKey);
        expect(controller.isCapsLocked, isFalse);
        controller.dispose();
      });
    });
  });

  group('Shift casing', () {
    late TextEditingController text;
    late TextEditingControllerTarget target;
    late LayeredKeyboardController controller;

    setUp(() {
      text = TextEditingController();
      target = TextEditingControllerTarget(text);
    });

    tearDown(() {
      controller.dispose();
      target.dispose();
      text.dispose();
    });

    void pump(LetterKeymap letters) {
      controller = LayeredKeyboardController(keymap: letters.build());
      controller.attachTarget(target);
    }

    KeyBinding letterKey(String character) => controller.keymap
        .layer('default')!
        .bindings
        .values
        .firstWhere(
          (binding) =>
              binding.action is CharacterAction &&
              (binding.action as CharacterAction).character == character,
        );

    test('Shift keeps the casing of a key that types several letters', () {
      pump(
        const LetterKeymap(
          name: 'test',
          rows: [
            [LetterKey('.com')],
          ],
        ),
      );

      controller.setShift(true);
      KeyboardRuntime.of(controller).tapBinding(letterKey('.com'));

      expect(text.text, '.com');
    });

    test('an explicit shifted text is typed verbatim', () {
      pump(
        const LetterKeymap(
          name: 'test',
          rows: [
            [LetterKey('a', shifted: 'x')],
          ],
        ),
      );
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);

      controller.setShift(true);
      KeyboardRuntime.of(controller).tapBinding(letterKey('a'));

      expect(text.text, 'x');
      expect(events.single.character, 'x');
    });

    test('a letter without shifted text upper-cases by default', () {
      pump(
        const LetterKeymap(
          name: 'test',
          rows: [
            [LetterKey('a')],
          ],
        ),
      );

      controller.setShift(true);
      KeyboardRuntime.of(controller).tapBinding(letterKey('a'));

      expect(text.text, 'A');
    });

    test('default casing keeps a decomposed grapheme together', () {
      pump(
        const LetterKeymap(
          name: 'test',
          rows: [
            [LetterKey('e\u0301')],
          ],
        ),
      );

      controller.setShift(true);
      KeyboardRuntime.of(controller).tapBinding(letterKey('e\u0301'));

      expect(text.text, 'E\u0301');
    });
  });
}
