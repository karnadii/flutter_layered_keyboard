import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('KeyboardThemes.forPlatform', () {
    test('android resolves to material themes', () {
      expect(
        KeyboardThemes.forPlatform(TargetPlatform.android, Brightness.dark),
        same(KeyboardThemes.materialDark),
      );
      expect(
        KeyboardThemes.forPlatform(TargetPlatform.android, Brightness.light),
        same(KeyboardThemes.materialLight),
      );
    });

    test('iOS resolves to iOS themes', () {
      expect(
        KeyboardThemes.forPlatform(TargetPlatform.iOS, Brightness.dark),
        same(KeyboardThemes.iosDark),
      );
      expect(
        KeyboardThemes.forPlatform(TargetPlatform.iOS, Brightness.light),
        same(KeyboardThemes.iosLight),
      );
    });

    test('windows resolves to windows themes', () {
      expect(
        KeyboardThemes.forPlatform(TargetPlatform.windows, Brightness.dark),
        same(KeyboardThemes.windowsDark),
      );
      expect(
        KeyboardThemes.forPlatform(TargetPlatform.windows, Brightness.light),
        same(KeyboardThemes.windowsLight),
      );
    });

    test('other platforms fall back to gboard themes', () {
      for (final platform in <TargetPlatform>[
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.fuchsia,
      ]) {
        expect(
          KeyboardThemes.forPlatform(platform, Brightness.dark),
          same(KeyboardThemes.gboardDark),
        );
        expect(
          KeyboardThemes.forPlatform(platform, Brightness.light),
          same(KeyboardThemes.gboardLight),
        );
      }
    });
  });

  group('Built-in action-key feedback colors', () {
    const themes = <String, KeyboardTheme>{
      'gboardLight': KeyboardThemes.gboardLight,
      'gboardDark': KeyboardThemes.gboardDark,
      'iosLight': KeyboardThemes.iosLight,
      'iosDark': KeyboardThemes.iosDark,
      'windowsLight': KeyboardThemes.windowsLight,
      'windowsDark': KeyboardThemes.windowsDark,
      'materialLight': KeyboardThemes.materialLight,
      'materialDark': KeyboardThemes.materialDark,
    };

    for (final entry in themes.entries) {
      test('${entry.key} has distinct pressed and active action colors', () {
        final theme = entry.value;
        final resting = theme.actionKeyColor;
        final pressed = theme.actionKeyPressedColor;
        final active = theme.actionKeyActiveColor;

        expect(resting, isNotNull, reason: '${entry.key} resting color');
        expect(pressed, isNotNull, reason: '${entry.key} pressed color');
        expect(active, isNotNull, reason: '${entry.key} active color');
        expect(
          pressed,
          isNot(resting),
          reason: '${entry.key} pressed must differ from resting',
        );
        expect(
          active,
          isNot(resting),
          reason: '${entry.key} active must differ from resting',
        );
        expect(
          active,
          isNot(pressed),
          reason: '${entry.key} active must differ from pressed',
        );
        expect(
          theme.effectiveActionKeyActiveColor,
          active,
          reason: '${entry.key} resolved active color',
        );
      });
    }

    test('Material colors differ from the keyPressed/highlight fallbacks', () {
      for (final theme in <KeyboardTheme>[
        KeyboardThemes.materialLight,
        KeyboardThemes.materialDark,
      ]) {
        expect(theme.actionKeyPressedColor, isNot(theme.keyPressedColor));
        expect(theme.actionKeyActiveColor, isNot(theme.keyPressedColor));
        expect(
          theme.actionKeyPressedColor,
          isNot(theme.effectivePopup.highlightColor),
        );
        expect(
          theme.actionKeyActiveColor,
          isNot(theme.effectivePopup.highlightColor),
        );
      }
    });

    test('a theme without active color keeps the popup-highlight fallback', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFEEEEEE),
        keyPressedColor: Color(0xFFCCCCCC),
        textColor: Color(0xFF000000),
        popup: KeyboardPopupTheme(highlightColor: Color(0xFFBBBBBB)),
      );
      expect(theme.actionKeyActiveColor, isNull);
      expect(theme.effectiveActionKeyActiveColor, const Color(0xFFBBBBBB));
    });
  });
}
