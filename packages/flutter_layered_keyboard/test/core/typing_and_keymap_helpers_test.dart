import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

void main() {
  group('Auto-capitalization & auto-return to default layer', () {
    test(
      'sentences mode capitalizes start, newline, and punctuation+space',
      () {
        final tc = TextEditingController();
        addTearDown(tc.dispose);
        final kc = LayeredKeyboardController(keymap: UsEnKeymap.standard);
        final target = TextEditingControllerTarget(tc);
        addTearDown(target.dispose);
        kc.attachTarget(
          target,
          composer: InputComposer(enableDoubleSpacePeriod: true),
          capitalization: TextCapitalization.sentences,
        );
        addTearDown(kc.dispose);

        expect(kc.isShifted, isTrue);

        KeyboardRuntime.of(kc).tapBinding(KeyBinding.character('h'));
        expect(tc.text, 'H');
        expect(kc.isShifted, isFalse);

        KeyboardRuntime.of(kc).tapBinding(KeyBinding.character('i'));
        KeyboardRuntime.of(kc).tapBinding(KeyBinding.character('.'));
        // Period without trailing space does NOT capitalize (domains/emails).
        expect(tc.text, 'Hi.');
        expect(kc.isShifted, isFalse);

        KeyboardRuntime.of(kc).tapBinding(const KeyBinding.space());
        // Period followed by space re-arms Shift for the next sentence.
        expect(tc.text, 'Hi. ');
        expect(kc.isShifted, isTrue);

        // Manual Shift override is respected and not cleared by sync.
        KeyboardRuntime.of(kc).tapBinding(const KeyBinding.shift());
        expect(kc.isShifted, isFalse);
        KeyboardRuntime.of(kc).tapBinding(KeyBinding.character('a'));
        KeyboardRuntime.of(kc).tapBinding(const KeyBinding.enter());
        expect(tc.text, 'Hi. a\n');
        expect(kc.isShifted, isTrue);
      },
    );

    test('words and characters modes evaluate cursor boundaries', () {
      const valueAfterSpace = TextEditingValue(
        text: 'hello ',
        selection: TextSelection.collapsed(offset: 6),
      );
      const valueMidWord = TextEditingValue(
        text: 'hello',
        selection: TextSelection.collapsed(offset: 5),
      );

      expect(
        InputComposer.shouldCapitalize(
          valueAfterSpace,
          textCapitalization: TextCapitalization.words,
        ),
        isTrue,
      );
      expect(
        InputComposer.shouldCapitalize(
          valueMidWord,
          textCapitalization: TextCapitalization.words,
        ),
        isFalse,
      );
      expect(
        InputComposer.shouldCapitalize(
          valueMidWord,
          textCapitalization: TextCapitalization.characters,
        ),
        isTrue,
      );
    });

    test(
      'shouldReturnToDefaultLayerOnSpace returns from symbols layer on Space',
      () {
        final kc = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
          shouldReturnToDefaultLayerOnSpace: true,
        );
        addTearDown(kc.dispose);

        KeyboardRuntime.of(kc).tapBinding(KeyBinding.layerTo('symbols'));
        expect(kc.currentLayerName, 'symbols');

        KeyboardRuntime.of(kc).tapBinding(const KeyBinding.space());
        expect(kc.currentLayerName, 'default');
      },
    );
  });

  group('DSL helpers, Keymap builders, and dynamic themes', () {
    test('KeyBinding convenience constructors set roles and defaults', () {
      expect(KeyBinding.character('a').effectiveRole, KeyRole.character);
      expect(const KeyBinding.space().effectiveRole, KeyRole.space);
      expect(const KeyBinding.shift().effectiveRole, KeyRole.modifier);
      expect(KeyBinding.layerSticky('sym').effectiveRole, KeyRole.layer);
      expect(const KeyBinding.enter().effectiveRole, KeyRole.primary);
      expect(const KeyBinding.backspace().effectiveRole, KeyRole.action);
      expect(const KeyBinding.transparent().action, isA<TransparentAction>());
    });

    test(
      'KeyboardLayer & Keymap immutable transforms preserve other entries',
      () {
        final updated = UsEnKeymap.standard
            .withLayer(
              KeyboardLayer.rows('custom', [
                [KeyBinding.character('z')],
              ]),
            )
            .mapBindings((layerName, id, key) {
              if (layerName == 'custom' && id == 'auto:0:0') {
                return key.copyWith(label: 'ZED');
              }
              return key;
            });

        expect(updated.layer('custom') != null, isTrue);
        expect(updated.layer('custom')!.bindings['auto:0:0']!.label, 'ZED');
        expect(updated.withoutLayer('custom').layer('custom') != null, isFalse);
      },
    );

    test('KeyboardTheme.fromSeed generates distinct light and dark themes', () {
      final light = KeyboardTheme.fromSeed(
        seedColor: const Color(0xFF00695C),
        brightness: Brightness.light,
      );
      final dark = KeyboardTheme.fromSeed(
        seedColor: const Color(0xFF00695C),
        brightness: Brightness.dark,
      );

      expect(light.primaryKeyColor, isNotNull);
      expect(light.primaryKeyTextColor, const Color(0xFFFFFFFF));
      expect(light.board.backgroundColor, isNot(dark.board.backgroundColor));
      expect((dark.keycap as FlatKeycap).shadow, KeyShadowStyle.none);
      expect((light.keycap as FlatKeycap).shadow, KeyShadowStyle.keycapLip);
    });
  });
}
