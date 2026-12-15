import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('KeyboardTheme.forPlatform', () {
    test('iOS resolves to iOS themes', () {
      expect(
        KeyboardTheme.forPlatform(TargetPlatform.iOS, Brightness.dark),
        same(KeyboardTheme.iosDark),
      );
      expect(
        KeyboardTheme.forPlatform(TargetPlatform.iOS, Brightness.light),
        same(KeyboardTheme.iosLight),
      );
    });

    test('windows resolves to windows themes', () {
      expect(
        KeyboardTheme.forPlatform(TargetPlatform.windows, Brightness.dark),
        same(KeyboardTheme.windowsDark),
      );
      expect(
        KeyboardTheme.forPlatform(TargetPlatform.windows, Brightness.light),
        same(KeyboardTheme.windowsLight),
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
          KeyboardTheme.forPlatform(platform, Brightness.dark),
          same(KeyboardTheme.materialDark),
        );
        expect(
          KeyboardTheme.forPlatform(platform, Brightness.light),
          same(KeyboardTheme.materialLight),
        );
      }
    });
  });

  test('no preset draws Enter or layer keys as pills', () {
    for (final theme in [
      KeyboardTheme.materialLight,
      KeyboardTheme.materialDark,
      KeyboardTheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
      KeyboardTheme.physical(),
    ]) {
      expect(theme.primaryKeyBorderRadius, isNull);
      expect(theme.layerKeyBorderRadius, isNull);
    }
  });

  group('KeyboardTheme.physical', () {
    test('is the Material preset with a physical look', () {
      final light = KeyboardTheme.physical();
      expect(light.legendLayout, const KeyLegendLayout.stacked());
      expect(light.keycap, const SculptedKeycap());
      expect(
        light.board.caseTheme,
        KeyboardCaseTheme.physical(fit: KeyboardCaseFit.keys),
      );
      expect(light.keyColor, KeyboardTheme.materialLight.keyColor);
      expect(
        light.board.backgroundColor,
        KeyboardTheme.materialLight.board.backgroundColor,
      );

      final dark = KeyboardTheme.physical(brightness: Brightness.dark);
      expect(dark.keyColor, KeyboardTheme.materialDark.keyColor);
      expect(
        dark.board.backgroundColor,
        KeyboardTheme.materialDark.board.backgroundColor,
      );
      expect(
        dark.board.caseTheme,
        KeyboardCaseTheme.physical(
          brightness: Brightness.dark,
          fit: KeyboardCaseFit.keys,
        ),
      );
    });

    test('compares by value', () {
      expect(KeyboardTheme.physical(), KeyboardTheme.physical());
      expect(
        KeyboardTheme.physical().hashCode,
        KeyboardTheme.physical().hashCode,
      );
      expect(
        KeyboardTheme.physical(),
        isNot(KeyboardTheme.physical(brightness: Brightness.dark)),
      );
    });

    test('each part can be overridden', () {
      final base = KeyboardTheme.materialLight.copyWith(
        keyColor: const Color(0xFF123456),
      );
      final theme = KeyboardTheme.physical(
        base: base,
        legendLayout: const KeyLegendLayout.topLeft(),
        keycap: const FlatKeycap(),
        caseTheme: const KeyboardCaseTheme(fit: KeyboardCaseFit.width),
      );
      expect(theme.keyColor, const Color(0xFF123456));
      expect(theme.legendLayout, const KeyLegendLayout.topLeft());
      expect(theme.keycap, const FlatKeycap());
      expect(
        theme.board.caseTheme,
        const KeyboardCaseTheme(fit: KeyboardCaseFit.width),
      );
    });

    test('leaves the Material presets unchanged', () {
      expect(
        KeyboardTheme.materialLight.legendLayout,
        const KeyLegendLayout.phone(),
      );
      expect(KeyboardTheme.materialLight.keycap, const FlatKeycap());
      expect(
        KeyboardTheme.materialLight.board.caseTheme,
        const KeyboardCaseTheme(),
      );
      expect(
        KeyboardTheme.materialDark.legendLayout,
        const KeyLegendLayout.phone(),
      );
    });
  });

  group('Built-in action-key feedback colors', () {
    const themes = <String, KeyboardTheme>{
      'materialLight': KeyboardTheme.materialLight,
      'materialDark': KeyboardTheme.materialDark,
      'iosLight': KeyboardTheme.iosLight,
      'iosDark': KeyboardTheme.iosDark,
      'windowsLight': KeyboardTheme.windowsLight,
      'windowsDark': KeyboardTheme.windowsDark,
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
        KeyboardTheme.materialLight,
        KeyboardTheme.materialDark,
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
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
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
      'iosLight': KeyboardTheme.iosLight,
      'iosDark': KeyboardTheme.iosDark,
      'windowsLight': KeyboardTheme.windowsLight,
      'windowsDark': KeyboardTheme.windowsDark,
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
        KeyboardTheme.windowsLight.keyBorder,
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

      expect(theme.board.backgroundColor, colors.surfaceContainerLow);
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

      expect(theme.board.backgroundColor, colors.surfaceContainerLowest);
      expect(theme.keyColor, colors.surfaceContainerLow);
      expect(theme.keyPressedColor, colors.surfaceContainer);
      expect(
        theme.effectivePopup.backgroundColor,
        colors.surfaceContainerHighest,
      );
    });

    test('derived themes keep the Material presets shape', () {
      for (final (preset, brightness) in <(KeyboardTheme, Brightness)>[
        (KeyboardTheme.materialLight, Brightness.light),
        (KeyboardTheme.materialDark, Brightness.dark),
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
        expect(theme.keycap, preset.keycap);
      }
    });

    test('different seeds give different Material themes', () {
      final purple = KeyboardTheme.fromSeed(seedColor: const Color(0xFF6750A4));
      final teal = KeyboardTheme.fromSeed(seedColor: const Color(0xFF00695C));

      expect(purple.primaryKeyColor, isNot(teal.primaryKeyColor));
      expect(
        purple,
        KeyboardTheme.fromSeed(seedColor: const Color(0xFF6750A4)),
      );
      expect(
        purple.verticalKeySpacing,
        KeyboardTheme.materialLight.verticalKeySpacing,
      );
      expect(
        KeyboardTheme.fromSeed(
          seedColor: const Color(0xFF6750A4),
          brightness: Brightness.dark,
        ).board.backgroundColor,
        isNot(purple.board.backgroundColor),
      );
    });
  });
}
