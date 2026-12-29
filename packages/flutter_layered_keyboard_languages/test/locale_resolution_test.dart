import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

/// The locale a catalog tag names: a script subtag when the tag has one.
Locale localeOf(String tag) {
  final parts = tag.split('-');
  return parts.length > 1
      ? Locale.fromSubtags(languageCode: parts.first, scriptCode: parts[1])
      : Locale(parts.first);
}

void main() {
  final registry = KeyboardLanguages.registry;

  group('KeyboardLanguages.registry', () {
    test('keeps the catalog in picker order', () {
      expect(registry.languages, KeyboardLanguages.all);
      expect(registry.languages, isNot(same(KeyboardLanguages.all)));
      expect(
        [for (final language in registry.languages) language.id],
        [
          'en',
          'id',
          'ms',
          'fil',
          'es',
          'fr',
          'de',
          'pt',
          'it',
          'sw',
          'ha',
          'ar',
          'ko',
          'ru',
          'uk',
          'el',
          'he',
          'tr',
          'pl',
          'fa',
          'ur',
          'vi',
          'ja',
          'hi',
          'mr',
          'pa',
          'bn',
          'ta',
          'te',
          'th',
          'lo',
          'km',
          'my',
          'zh',
          'su-Sund',
          'jv-Java',
          'ban-Bali',
        ],
      );
    });

    test('matches each language from its locale', () {
      for (final language in KeyboardLanguages.all) {
        final tag = language.locales.isEmpty
            ? language.id
            : language.locales.first;
        expect(registry.match([localeOf(tag)]), same(language), reason: tag);
      }
    });

    test('matches regional, mixed-case and underscored tags', () {
      expect(registry.match(const [Locale('fr', 'CA')])?.id, 'fr');
      expect(registry.match(const [Locale('ES')])?.id, 'es');
      expect(registry.match(const [Locale('pt', 'BR')])?.id, 'pt');
    });

    test('matches legacy locale codes', () {
      expect(registry.match(const [Locale('in')])?.id, 'id');
      expect(registry.match(const [Locale('iw')])?.id, 'he');
    });

    test('matches Malay, Filipino (fil and tl) and Marathi', () {
      expect(registry.match(const [Locale('ms')])?.id, 'ms');
      expect(registry.match(const [Locale('fil')])?.id, 'fil');
      expect(registry.match(const [Locale('tl')])?.id, 'fil');
      expect(registry.match(const [Locale('mr')])?.id, 'mr');
    });

    test('matches Lao, Khmer and Burmese', () {
      expect(registry.match(const [Locale('lo')])?.id, 'lo');
      expect(registry.match(const [Locale('km')])?.id, 'km');
      expect(registry.match(const [Locale('my')])?.id, 'my');
    });

    test('matches Swahili, Hausa and Punjabi', () {
      expect(registry.match(const [Locale('sw')])?.id, 'sw');
      expect(registry.match(const [Locale('ha')])?.id, 'ha');
      expect(registry.match(const [Locale('pa')])?.id, 'pa');
    });

    test('matches Italian', () {
      expect(registry.match(const [Locale('it')])?.id, 'it');
    });

    test('matches Nusantara scripts by language and script', () {
      expect(
        registry.match(const [
          Locale.fromSubtags(languageCode: 'su', scriptCode: 'Sund'),
        ])?.id,
        'su-Sund',
      );
      expect(
        registry.match(const [
          Locale.fromSubtags(languageCode: 'jv', scriptCode: 'Java'),
        ])?.id,
        'jv-Java',
      );
      expect(
        registry.match(const [
          Locale.fromSubtags(languageCode: 'ban', scriptCode: 'Bali'),
        ])?.id,
        'ban-Bali',
      );
      // Their phones are in Latin letters unless they say otherwise.
      for (final code in ['su', 'jv', 'ban']) {
        expect(registry.match([Locale(code)]), isNull);
        expect(registry.match([Locale(code, 'ID')]), isNull);
      }
    });

    test('tries the preferred locales in order', () {
      expect(registry.match(const [Locale('xx'), Locale('ko')])?.id, 'ko');
      expect(registry.match(const [Locale('ko'), Locale('ar')])?.id, 'ko');
      expect(registry.match(const [Locale('ar'), Locale('ko')])?.id, 'ar');
    });

    test('resolves an unknown locale to US English', () {
      expect(registry.match(const [Locale('xx')]), isNull);
      final resolved = registry.resolve(const [Locale('xx')]);
      expect(resolved, same(KeyboardLanguage.usEnglish));
      expect(resolved.id, 'en');
    });

    test('byId finds a language and ignores a null id', () {
      expect(registry.byId('fr')?.nativeName, 'Français');
      expect(registry.byId('ar')?.direction, TextDirection.rtl);
      expect(registry.byId(null), isNull);
      expect(registry.byId('xx'), isNull);
    });

    test('each catalog entry is the registry entry', () {
      for (final language in KeyboardLanguages.all) {
        expect(registry.byId(language.id), same(language));
      }
    });
  });
}
