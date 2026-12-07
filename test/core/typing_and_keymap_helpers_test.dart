import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('Auto-capitalization & auto-return to default layer', () {
    test(
      'sentences mode capitalizes start, newline, and punctuation+space',
      () {
        final tc = TextEditingController();
        addTearDown(tc.dispose);
        final handler = TextInputHandler(enableDoubleSpacePeriod: true);
        late final LayeredKeyboardController kc;
        kc = LayeredKeyboardController(
          keymap: UsEnKeymap.defaultKeymap,
          onKeyEvent: (e) => handler.applyAndCapitalize(
            tc,
            kc,
            e,
            textCapitalization: TextCapitalization.sentences,
          ),
        );
        addTearDown(kc.dispose);

        handler.syncAutoCapitalization(
          kc,
          tc.value,
          textCapitalization: TextCapitalization.sentences,
        );
        expect(kc.isShifted, isTrue);

        kc.tapKey(KeyDefinition.char('h'));
        expect(tc.text, 'H');
        expect(kc.isShifted, isFalse);

        kc.tapKey(KeyDefinition.char('i'));
        kc.tapKey(KeyDefinition.char('.'));
        // Period without trailing space does NOT capitalize (domains/emails).
        expect(tc.text, 'Hi.');
        expect(kc.isShifted, isFalse);

        kc.tapKey(const KeyDefinition.space());
        // Period followed by space re-arms Shift for the next sentence.
        expect(tc.text, 'Hi. ');
        expect(kc.isShifted, isTrue);

        // Manual Shift override is respected and not cleared by sync.
        kc.tapKey(const KeyDefinition.shift());
        expect(kc.isShifted, isFalse);
        kc.tapKey(KeyDefinition.char('a'));
        kc.tapKey(const KeyDefinition.enter());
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
        TextInputHandler.shouldCapitalize(
          valueAfterSpace,
          textCapitalization: TextCapitalization.words,
        ),
        isTrue,
      );
      expect(
        TextInputHandler.shouldCapitalize(
          valueMidWord,
          textCapitalization: TextCapitalization.words,
        ),
        isFalse,
      );
      expect(
        TextInputHandler.shouldCapitalize(
          valueMidWord,
          textCapitalization: TextCapitalization.characters,
        ),
        isTrue,
      );
    });

    test('returnToDefaultLayerOnSpace returns from symbols layer on Space', () {
      final kc = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        returnToDefaultLayerOnSpace: true,
      );
      addTearDown(kc.dispose);

      kc.tapKey(KeyDefinition.layerTo('symbols'));
      expect(kc.currentLayerName, 'symbols');

      kc.tapKey(const KeyDefinition.space());
      expect(kc.currentLayerName, 'default');
    });
  });

  group('DSL helpers, Keymap builders, and dynamic themes', () {
    test('KeyDefinition convenience constructors set roles and defaults', () {
      expect(KeyDefinition.char('a').effectiveRole, KeyRole.character);
      expect(const KeyDefinition.space().effectiveRole, KeyRole.space);
      expect(const KeyDefinition.shift().effectiveRole, KeyRole.modifier);
      expect(KeyDefinition.layerSticky('sym').effectiveRole, KeyRole.layer);
      expect(const KeyDefinition.enter().effectiveRole, KeyRole.primary);
      expect(const KeyDefinition.backspace().effectiveRole, KeyRole.action);
      expect(const KeyDefinition.spacer().effectiveRole, KeyRole.spacer);
      expect(
        const KeyDefinition.transparent().action,
        isA<TransparentAction>(),
      );
    });

    test('KeyboardLayer & KeyboardKeymap immutable transforms preserve other entries', () {
      final updated = UsEnKeymap.defaultKeymap
          .withLayer(
            KeyboardLayer(
              name: 'custom',
              rows: [
                [KeyDefinition.char('z')],
              ],
            ),
          )
          .mapKeys((layerName, r, c, key) {
            if (layerName == 'custom' && r == 0 && c == 0) {
              return key.copyWith(label: 'ZED');
            }
            return key;
          });

      expect(updated.layers.containsKey('custom'), isTrue);
      expect(updated.layers['custom']!.rows[0][0].label, 'ZED');
      expect(
        updated.withoutLayer('custom').layers.containsKey('custom'),
        isFalse,
      );
    });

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
      expect(light.backgroundColor, isNot(dark.backgroundColor));
      expect(dark.keyShadowStyle, KeyShadowStyle.none);
      expect(light.keyShadowStyle, KeyShadowStyle.keycapLip);
    });

    test('ProgrammerKeymap rows balance flex across every layer', () {
      final c = LayeredKeyboardController(
        keymap: ProgrammerKeymap.defaultKeymap,
      );
      addTearDown(c.dispose);

      for (final layerEntry in ProgrammerKeymap.defaultKeymap.layers.entries) {
        c.switchLayer(layerEntry.key);
        final resolved = c.currentLayer;
        for (var i = 0; i < resolved.rows.length; i++) {
          final sum = resolved.rows[i].fold<double>(
            0.0,
            (total, k) => total + k.flex,
          );
          expect(
            sum,
            closeTo(10.0, 0.01),
            reason: '${layerEntry.key} row $i flex must sum to 10.0',
          );
        }
      }
    });
  });
}
