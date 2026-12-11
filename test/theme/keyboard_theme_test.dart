import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('KeyboardTheme effective* fallbacks', () {
    const bare = KeyboardTheme(
      backgroundColor: Color(0xFFF0F2F5),
      keyColor: Color(0xFFE0E0E0),
      keyPressedColor: Color(0xFFC0C0C0),
      textColor: Color(0xFF000000),
    );

    test('bare theme resolves all popup colors to non-null defaults', () {
      expect(bare.effectivePopup.backgroundColor, bare.keyColor);
      expect(bare.effectivePopup.textColor, bare.textColor);
      expect(bare.effectivePopup.highlightColor, bare.keyPressedColor);
      expect(bare.effectivePopup.backdropBlur, isNull);
      expect(bare.effectivePopup.borderRadius, isNotNull);
    });

    test('bare theme resolves modifier bar colors to non-null defaults', () {
      expect(bare.effectiveModifierBar.backgroundColor, bare.backgroundColor);
      expect(bare.effectiveModifierBar.chipColor, bare.keyPressedColor);
      expect(bare.effectiveModifierBar.textColor, bare.textColor);
      expect(bare.effectiveModifierBar.textStyle, isNull);
    });

    test('bare theme resolves focus colors to non-null defaults', () {
      expect(
        bare.effectiveFocus.keyColor,
        bare.keyPressedColor.withValues(alpha: 0.7),
      );
      expect(bare.effectiveFocus.highlightColor, bare.keyPressedColor);
      expect(bare.effectiveFocus.scale, 1.0);
      expect(bare.effectiveFocus.textStyle, bare.keyTextStyle);
      expect(bare.effectiveFocus.border, isNull);
    });

    test('bare theme resolves region colors from the keys', () {
      expect(bare.effectiveRegion.backgroundColor, bare.keyColor);
      expect(bare.effectiveRegion.pressedColor, bare.keyPressedColor);
      expect(bare.effectiveRegion.border, bare.keyBorder);
      expect(bare.effectiveRegion.borderRadius, bare.keyBorderRadius);
    });

    test('fully specified sub-themes win over core-field fallbacks', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        keyTextStyle: TextStyle(fontSize: 20),
        popup: KeyboardPopupTheme(
          backgroundColor: Color(0xFF111111),
          textColor: Color(0xFF222222),
          highlightColor: Color(0xFF333333),

          backdropBlur: 24.0,
        ),
        modifierBar: KeyboardModifierBarTheme(
          backgroundColor: Color(0xFF444444),
          chipColor: Color(0xFF555555),
          textColor: Color(0xFF666666),
          textStyle: TextStyle(fontSize: 14),
        ),
        focus: KeyboardFocusTheme(
          keyColor: Color(0xFF777777),
          highlightColor: Color(0xFF888888),
          scale: 1.2,
          textStyle: TextStyle(fontSize: 11),
        ),
        region: KeyboardRegionTheme(
          backgroundColor: Color(0xFF999999),
          pressedColor: Color(0xFFAAAAAA),
          border: BorderSide(color: Color(0xFFBBBBBB), width: 3),
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      );

      expect(theme.effectivePopup.backgroundColor, const Color(0xFF111111));
      expect(theme.effectivePopup.textColor, const Color(0xFF222222));
      expect(theme.effectivePopup.highlightColor, const Color(0xFF333333));
      expect(theme.effectivePopup.backdropBlur, 24.0);

      expect(
        theme.effectiveModifierBar.backgroundColor,
        const Color(0xFF444444),
      );
      expect(theme.effectiveModifierBar.chipColor, const Color(0xFF555555));
      expect(theme.effectiveModifierBar.textColor, const Color(0xFF666666));
      expect(
        theme.effectiveModifierBar.textStyle,
        const TextStyle(fontSize: 14),
      );

      expect(theme.effectiveFocus.keyColor, const Color(0xFF777777));
      expect(theme.effectiveFocus.highlightColor, const Color(0xFF888888));
      expect(theme.effectiveFocus.scale, 1.2);
      expect(theme.effectiveFocus.textStyle, const TextStyle(fontSize: 11));
    });

    test('partially specified sub-themes fall back per-field', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        keyTextStyle: TextStyle(fontSize: 20),
        popup: KeyboardPopupTheme(backgroundColor: Color(0xFF111111)),
        modifierBar: KeyboardModifierBarTheme(chipColor: Color(0xFF555555)),
        focus: KeyboardFocusTheme(scale: 1.1),
      );

      expect(theme.effectivePopup.backgroundColor, const Color(0xFF111111));
      expect(theme.effectivePopup.textColor, theme.textColor);
      expect(theme.effectivePopup.highlightColor, theme.keyPressedColor);
      expect(theme.effectivePopup.backdropBlur, isNull);

      expect(theme.effectiveModifierBar.backgroundColor, theme.backgroundColor);
      expect(theme.effectiveModifierBar.chipColor, const Color(0xFF555555));
      expect(theme.effectiveModifierBar.textColor, theme.textColor);
      expect(theme.effectiveModifierBar.textStyle, isNull);

      expect(
        theme.effectiveFocus.keyColor,
        theme.keyPressedColor.withValues(alpha: 0.7),
      );
      expect(theme.effectiveFocus.highlightColor, theme.keyPressedColor);
      expect(theme.effectiveFocus.scale, 1.1);
      expect(theme.effectiveFocus.textStyle, theme.keyTextStyle);
    });

    test('a large custom keyTextStyle is not used for modifier bar chips', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        keyTextStyle: TextStyle(fontSize: 48),
      );

      expect(theme.keyTextStyle, const TextStyle(fontSize: 48));
      expect(theme.effectiveModifierBar.textStyle, isNull);
    });

    test('focus keyColor falls back to keyPressedColor at 0.7 alpha', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        focus: KeyboardFocusTheme(scale: 1.1),
      );

      expect(theme.focus?.keyColor, isNull);
      expect(
        theme.effectiveFocus.keyColor,
        theme.keyPressedColor.withValues(alpha: 0.7),
      );
    });

    test('Expando caching returns identical instance on repeated access', () {
      // Non-const on purpose: a canonicalized const instance would make the
      // `same` checks pass via canonicalization rather than the Expando cache.
      // Values come from a runtime list so `prefer_const_constructors` does not
      // apply — no analyzer suppression is needed.
      final colors = [0xFFFFFFFF, 0xFFE0E0E0, 0xFFC0C0C0, 0xFF000000];
      final theme = KeyboardTheme(
        backgroundColor: Color(colors[0]),
        keyColor: Color(colors[1]),
        keyPressedColor: Color(colors[2]),
        textColor: Color(colors[3]),
      );

      expect(theme.effectivePopup, same(theme.effectivePopup));
      expect(theme.effectiveModifierBar, same(theme.effectiveModifierBar));
      expect(theme.effectiveFocus, same(theme.effectiveFocus));
      expect(theme.effectiveRegion, same(theme.effectiveRegion));
      expect(theme.effectiveSuggestion, same(theme.effectiveSuggestion));
    });
  });

  group('KeyboardSuggestionTheme', () {
    const bare = KeyboardTheme(
      backgroundColor: Color(0xFFF0F2F5),
      keyColor: Color(0xFFE0E0E0),
      keyPressedColor: Color(0xFFC0C0C0),
      textColor: Color(0xFF000000),
    );

    test('a bare theme resolves suggestion colors from the keyboard', () {
      final suggestion = bare.effectiveSuggestion;
      expect(suggestion.textColor, bare.textColor.withValues(alpha: 0.72));
      expect(suggestion.emphasisTextColor, bare.textColor);
      // No pill around the middle word unless a theme asks for one.
      expect(suggestion.emphasisBackgroundColor, isNull);
      expect(suggestion.backgroundColor, isNull);
    });

    test('a set sub-theme wins over the fallbacks', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        suggestion: KeyboardSuggestionTheme(
          backgroundColor: Color(0xFF111111),
          textColor: Color(0xFF222222),
          emphasisTextColor: Color(0xFF333333),
          emphasisBackgroundColor: Color(0xFF444444),
          textStyle: TextStyle(fontSize: 13),
          emphasisTextStyle: TextStyle(fontSize: 15),
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      );

      final suggestion = theme.effectiveSuggestion;
      expect(suggestion.backgroundColor, const Color(0xFF111111));
      expect(suggestion.textColor, const Color(0xFF222222));
      expect(suggestion.emphasisTextColor, const Color(0xFF333333));
      expect(suggestion.emphasisBackgroundColor, const Color(0xFF444444));
      expect(suggestion.textStyle, const TextStyle(fontSize: 13));
      expect(suggestion.emphasisTextStyle, const TextStyle(fontSize: 15));
      expect(
        suggestion.borderRadius,
        const BorderRadius.all(Radius.circular(4)),
      );
    });

    test('copyWith replaces fields and equality covers them', () {
      const theme = KeyboardSuggestionTheme(
        textColor: Color(0xFF000000),
        emphasisTextStyle: TextStyle(fontSize: 12),
      );
      expect(theme.copyWith(), theme);
      expect(theme.copyWith(textColor: const Color(0xFFFFFFFF)), isNot(theme));
      expect(
        theme.copyWith(emphasisTextStyle: const TextStyle(fontSize: 14)),
        isNot(theme),
      );
      expect(
        theme.copyWith(textColor: const Color(0xFFFFFFFF)).hashCode,
        isNot(theme.hashCode),
      );
    });

    test('lerp blends colors and text styles', () {
      const a = KeyboardSuggestionTheme(
        textColor: Color(0xFF000000),
        emphasisTextStyle: TextStyle(fontSize: 10),
      );
      const b = KeyboardSuggestionTheme(
        textColor: Color(0xFFFFFFFF),
        emphasisTextStyle: TextStyle(fontSize: 20),
      );

      final middle = KeyboardSuggestionTheme.lerp(a, b, 0.5)!;

      expect(
        middle.textColor,
        Color.lerp(const Color(0xFF000000), const Color(0xFFFFFFFF), 0.5),
      );
      expect(middle.emphasisTextStyle!.fontSize, 15);
      expect(KeyboardSuggestionTheme.lerp(null, null, 0.5), isNull);
    });

    test('every preset resolves a usable suggestion theme', () {
      for (final theme in <KeyboardTheme>[
        KeyboardThemes.gboardLight,
        KeyboardThemes.gboardDark,
        KeyboardThemes.iosLight,
        KeyboardThemes.iosDark,
        KeyboardThemes.windowsLight,
        KeyboardThemes.windowsDark,
        KeyboardThemes.materialLight,
        KeyboardThemes.materialDark,
      ]) {
        expect(theme.effectiveSuggestion.textColor, isNotNull);
        expect(theme.effectiveSuggestion.emphasisTextColor, isNotNull);
        expect(theme.effectiveSuggestion.emphasisBackgroundColor, isNull);
      }
    });
  });

  group('KeyboardRegionTheme', () {
    const base = KeyboardRegionTheme(
      backgroundColor: Color(0xFF101010),
      pressedColor: Color(0xFF202020),
      border: BorderSide(color: Color(0xFF303030)),
      borderRadius: BorderRadius.all(Radius.circular(6)),
    );

    test('the control colours take part in copyWith, equality and lerp', () {
      const other = KeyboardRegionTheme(
        accentColor: Color(0xFF100000),
        onAccentColor: Color(0xFF200000),
        controlColor: Color(0xFF300000),
        trackColor: Color(0xFF400000),
        markColor: Color(0xFF500000),
      );
      final copy = const KeyboardRegionTheme().copyWith(
        accentColor: other.accentColor,
        onAccentColor: other.onAccentColor,
        controlColor: other.controlColor,
        trackColor: other.trackColor,
        markColor: other.markColor,
      );
      expect(copy, other);
      expect(copy.hashCode, other.hashCode);
      expect(copy, isNot(const KeyboardRegionTheme()));
      final end = KeyboardRegionTheme.lerp(base, other, 1);
      expect(end.accentColor, other.accentColor);
      expect(end.markColor, other.markColor);
    });

    test('the resolved accent is the primary key colour', () {
      const theme = KeyboardThemes.gboardLight;
      expect(theme.effectiveRegion.accentColor, theme.primaryKeyColor);
      expect(theme.effectiveRegion.onAccentColor, theme.primaryKeyTextColor);
    });

    test('a raised control stands out from the plate in a dark theme', () {
      final region = KeyboardThemes.gboardDark.effectiveRegion;
      expect(
        region.controlColor!.computeLuminance(),
        greaterThan(region.backgroundColor!.computeLuminance()),
      );
    });

    test('copyWith replaces only the given fields', () {
      final copy = base.copyWith(pressedColor: const Color(0xFF404040));
      expect(copy.backgroundColor, base.backgroundColor);
      expect(copy.pressedColor, const Color(0xFF404040));
      expect(copy.border, base.border);
      expect(copy.borderRadius, base.borderRadius);
    });

    test('compares by value', () {
      expect(
        base,
        const KeyboardRegionTheme(
          backgroundColor: Color(0xFF101010),
          pressedColor: Color(0xFF202020),
          border: BorderSide(color: Color(0xFF303030)),
          borderRadius: BorderRadius.all(Radius.circular(6)),
        ),
      );
      expect(
        base,
        isNot(base.copyWith(backgroundColor: const Color(0xFF111111))),
      );
    });

    test('lerp moves between the values', () {
      const other = KeyboardRegionTheme(
        backgroundColor: Color(0xFF303030),
        pressedColor: Color(0xFF404040),
        border: BorderSide(color: Color(0xFF505050), width: 3),
        borderRadius: BorderRadius.all(Radius.circular(14)),
      );
      final half = KeyboardRegionTheme.lerp(base, other, 0.5);
      expect(
        half.backgroundColor,
        Color.lerp(base.backgroundColor, other.backgroundColor, 0.5),
      );
      expect(
        half.pressedColor,
        Color.lerp(base.pressedColor, other.pressedColor, 0.5),
      );
      expect(half.border!.width, closeTo(2, 1e-9));
      expect(
        half.borderRadius,
        BorderRadiusGeometry.lerp(base.borderRadius, other.borderRadius, 0.5),
      );
      expect(KeyboardRegionTheme.lerp(base, other, 0), base);
      expect(KeyboardRegionTheme.lerp(base, other, 1), other);
    });
  });
}
