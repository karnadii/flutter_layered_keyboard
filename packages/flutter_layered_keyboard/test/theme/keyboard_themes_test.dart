import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('KeyboardThemes.forPlatform', () {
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

    test('Android and other platforms resolve to Material themes', () {
      for (final platform in <TargetPlatform>[
        TargetPlatform.android,
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.fuchsia,
      ]) {
        expect(
          KeyboardThemes.forPlatform(platform, Brightness.dark),
          same(KeyboardThemes.materialDark),
        );
        expect(
          KeyboardThemes.forPlatform(platform, Brightness.light),
          same(KeyboardThemes.materialLight),
        );
      }
    });
  });

  group('Built-in action-key feedback colors', () {
    const themes = <String, KeyboardTheme>{
      'materialLight': KeyboardThemes.materialLight,
      'materialDark': KeyboardThemes.materialDark,
      'iosLight': KeyboardThemes.iosLight,
      'iosDark': KeyboardThemes.iosDark,
      'windowsLight': KeyboardThemes.windowsLight,
      'windowsDark': KeyboardThemes.windowsDark,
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
  group('iOS and Windows presets', () {
    const themes = <String, KeyboardTheme>{
      'iosLight': KeyboardThemes.iosLight,
      'iosDark': KeyboardThemes.iosDark,
      'windowsLight': KeyboardThemes.windowsLight,
      'windowsDark': KeyboardThemes.windowsDark,
    };

    for (final entry in themes.entries) {
      test('${entry.key} sets hover, focus and popup highlight text', () {
        final theme = entry.value;

        expect(theme.hoverColor, isNotNull, reason: '${entry.key} hover');
        expect(
          theme.hoverColor,
          isNot(theme.keyColor),
          reason: '${entry.key} hover differs from the resting key',
        );
        expect(theme.focus, isNotNull, reason: '${entry.key} focus');
        expect(theme.focus?.scale, 1.05);
        expect(theme.focus?.border?.width, 2);
        expect(
          theme.focus?.border?.color,
          theme.primaryKeyColor,
          reason: '${entry.key} focus border is the primary color',
        );
        expect(
          theme.popup?.highlightTextColor,
          isNotNull,
          reason: '${entry.key} popup highlight text',
        );
      });
    }

    test('windowsLight draws a faint border around its keys', () {
      expect(
        KeyboardThemes.windowsLight.keyBorder,
        const BorderSide(color: Color(0x1A000000), width: 1),
      );
    });
  });

  group('Material themes from colors and seeds', () {
    const colors = KeyboardMaterialColors(
      primary: Color(0xFF100000),
      onPrimary: Color(0xFF110000),
      secondaryContainer: Color(0xFF120000),
      onSecondaryContainer: Color(0xFF130000),
      onSurface: Color(0xFF140000),
      onSurfaceVariant: Color(0xFF150000),
      outline: Color(0xFF160000),
      surfaceContainerLowest: Color(0xFF170000),
      surfaceContainerLow: Color(0xFF180000),
      surfaceContainer: Color(0xFF190000),
      surfaceContainerHigh: Color(0xFF1A0000),
      surfaceContainerHighest: Color(0xFF1B0000),
    );

    test('light roles map onto the theme', () {
      final theme = KeyboardTheme.fromMaterialColors(
        colors,
        brightness: Brightness.light,
      );

      expect(theme.backgroundColor, colors.surfaceContainerLow);
      expect(theme.keyColor, colors.surfaceContainerLowest);
      expect(theme.keyPressedColor, colors.surfaceContainerLow);
      expect(theme.textColor, colors.onSurface);
      expect(theme.actionKeyColor, colors.surfaceContainerHigh);
      expect(theme.actionKeyPressedColor, colors.surfaceContainerHighest);
      expect(theme.actionKeyActiveColor, colors.secondaryContainer);
      expect(theme.actionKeyTextColor, colors.onSurfaceVariant);
      expect(theme.actionKeyActiveTextColor, colors.onSecondaryContainer);
      expect(theme.primaryKeyColor, colors.primary);
      expect(theme.primaryKeyTextColor, colors.onPrimary);
      expect(theme.iconColor, colors.onSurface);
      expect(theme.actionIconColor, colors.onSurfaceVariant);
      expect(theme.hoverColor, colors.surfaceContainer);
      expect(
        theme.effectivePopup.backgroundColor,
        colors.surfaceContainerLowest,
      );
      expect(theme.effectivePopup.highlightColor, colors.primary);
      expect(theme.focus?.border?.color, colors.outline);
      // The pressed primary has no role of its own: it is the primary
      // darkened a little.
      expect(
        theme.primaryKeyPressedColor!.computeLuminance(),
        lessThan(colors.primary.computeLuminance()),
      );
    });

    test('dark roles step the other way', () {
      final theme = KeyboardTheme.fromMaterialColors(
        colors,
        brightness: Brightness.dark,
      );

      expect(theme.backgroundColor, colors.surfaceContainerLowest);
      expect(theme.keyColor, colors.surfaceContainerLow);
      expect(theme.keyPressedColor, colors.surfaceContainer);
      expect(
        theme.effectivePopup.backgroundColor,
        colors.surfaceContainerHighest,
      );
    });

    test('derived themes keep the Material presets shape', () {
      for (final (preset, brightness) in <(KeyboardTheme, Brightness)>[
        (KeyboardThemes.materialLight, Brightness.light),
        (KeyboardThemes.materialDark, Brightness.dark),
      ]) {
        final theme = KeyboardTheme.fromMaterialColors(
          colors,
          brightness: brightness,
        );
        expect(theme.keyBorderRadius, preset.keyBorderRadius);
        expect(theme.primaryKeyBorderRadius, preset.primaryKeyBorderRadius);
        expect(theme.layerKeyBorderRadius, preset.layerKeyBorderRadius);
        expect(theme.keySpacing, preset.keySpacing);
        expect(theme.horizontalKeySpacing, preset.horizontalKeySpacing);
        expect(theme.verticalKeySpacing, preset.verticalKeySpacing);
        expect(theme.keyPadding, preset.keyPadding);
        expect(theme.keyHeight, preset.keyHeight);
        expect(theme.keyElevation, preset.keyElevation);
        expect(theme.keyShadowStyle, preset.keyShadowStyle);
        expect(KeyboardThemes.material(colors, brightness: brightness), theme);
      }
    });

    test('different seeds give different Material themes', () {
      final purple = KeyboardThemes.materialFromSeed(const Color(0xFF6750A4));
      final teal = KeyboardThemes.materialFromSeed(const Color(0xFF00695C));

      expect(purple.primaryKeyColor, isNot(teal.primaryKeyColor));
      expect(
        purple,
        KeyboardTheme.fromSeed(seedColor: const Color(0xFF6750A4)),
      );
      expect(
        purple.verticalKeySpacing,
        KeyboardThemes.materialLight.verticalKeySpacing,
      );
      expect(
        KeyboardThemes.materialFromSeed(
          const Color(0xFF6750A4),
          brightness: Brightness.dark,
        ).backgroundColor,
        isNot(purple.backgroundColor),
      );
    });
  });
}
