import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every character [keymap] can type on its default layer: the primary
/// action, the Shift action and every long-press alternate.
Set<String> typedCharacters(Keymap keymap) {
  final characters = <String>{};
  void add(KeyboardAction action) {
    if (action is CharacterAction) characters.add(action.character);
  }

  for (final binding
      in keymap.layer(keymap.defaultLayerName)!.bindings.values) {
    add(binding.action);
    final shifted = binding.shiftedAction;
    if (shifted != null) add(shifted);
    for (final alternate in binding.alternates) {
      add(alternate.action);
    }
  }
  return characters;
}

/// The keymaps of [language] a field can show.
Map<String, Keymap> fieldKeymaps(KeyboardLanguage language) => {
  'text': ?language.resolvedTextKeymap,
  'email': ?language.emailKeymap,
  'url': ?language.urlKeymap,
  'password': ?language.passwordKeymap,
  'digitPad': ?language.digitPadKeymap,
  'numeric': ?language.numericKeymap,
  'signed': ?language.signedKeymap,
  'phone': ?language.phoneKeymap,
  'dateTime': ?language.dateTimeKeymap,
};

void main() {
  group('the catalog', () {
    test('ids are unique', () {
      final ids = [for (final language in KeyboardLanguages.all) language.id];
      expect(ids.toSet(), hasLength(ids.length), reason: '$ids');
    });

    test('English is the core fallback', () {
      expect(KeyboardLanguages.english, same(KeyboardLanguage.usEnglish));
      expect(KeyboardLanguages.all.first, same(KeyboardLanguages.english));
      expect(
        KeyboardLanguages.registry.fallback,
        same(KeyboardLanguage.usEnglish),
      );
    });

    test('every language has a valid locale tag', () {
      final tag = RegExp(r'^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})*$');
      for (final language in KeyboardLanguages.all) {
        final tags = language.locales.isEmpty
            ? [language.id]
            : language.locales;
        expect(tags, isNotEmpty, reason: language.id);
        for (final value in tags) {
          expect(value, matches(tag), reason: '${language.id}: $value');
        }
      }
    });

    test('every language has a valid keymap for each field it serves', () {
      for (final language in KeyboardLanguages.all) {
        final keymaps = fieldKeymaps(language);
        expect(keymaps, contains('text'), reason: language.id);
        for (final entry in keymaps.entries) {
          expect(
            entry.value.validate,
            returnsNormally,
            reason: '${language.id} ${entry.key} keymap validates',
          );
        }
      }
    });

    test('every alphabet letter is reachable on the letters keymap', () {
      for (final language in KeyboardLanguages.all) {
        final typed = typedCharacters(language.resolvedTextKeymap!);
        for (final letter in language.alphabet.characters) {
          expect(
            typed,
            contains(letter),
            reason: '${language.id} cannot type $letter',
          );
        }
      }
    });

    test('Latin languages reach @ . / : on their email and URL keymaps', () {
      final latinIds = {
        'id',
        'ms',
        'fil',
        'es',
        'fr',
        'de',
        'pt',
        'it',
        'tr',
        'pl',
        'sw',
        'ha',
      };
      for (final language in KeyboardLanguages.all) {
        if (!latinIds.contains(language.id)) continue;
        final email = language.emailKeymap;
        final url = language.urlKeymap;
        expect(email, isNotNull, reason: '${language.id} email keymap');
        expect(url, isNotNull, reason: '${language.id} url keymap');
        expect(
          typedCharacters(email!),
          containsAll(['@', '.']),
          reason: '${language.id} email keymap',
        );
        expect(
          typedCharacters(url!),
          containsAll(['.', '/', ':']),
          reason: '${language.id} url keymap',
        );
      }
    });

    test('createInputStages returns fresh stages on every call', () {
      for (final language in KeyboardLanguages.all) {
        final first = language.createInputStages();
        final second = language.createInputStages();
        expect(first, hasLength(second.length), reason: language.id);
        for (var index = 0; index < first.length; index++) {
          expect(
            first[index],
            isNot(same(second[index])),
            reason: '${language.id} reuses a stage',
          );
        }
        for (final stage in [...first, ...second]) {
          stage.dispose();
        }
      }
      expect(KeyboardLanguages.korean.createInputStages(), [
        isA<HangulStage>(),
      ]);
      expect(KeyboardLanguages.vietnamese.createInputStages(), [
        isA<TelexStage>(),
      ]);
      expect(KeyboardLanguages.japanese.createInputStages(), [
        isA<RomajiStage>(),
      ]);
      expect(KeyboardLanguages.chinese.createInputStages(), [
        isA<PinyinStage>(),
      ]);
    });

    test('every language brings a complete string set', () {
      final fields = KeyboardStrings.english.toMap().keys;
      for (final language in KeyboardLanguages.all) {
        final strings = language.strings;
        expect(strings, isNotNull, reason: '${language.id} has no strings');
        final map = strings!.toMap();
        expect(map.keys, fields, reason: language.id);
        for (final entry in map.entries) {
          expect(
            entry.value.trim(),
            isNotEmpty,
            reason: '${language.id} ${entry.key} is empty',
          );
        }
      }
    });
  });
}
