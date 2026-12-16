import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('KeyboardTheme effective* fallbacks', () {
    const bare = KeyboardTheme(
      board: KeyboardBoardTheme(backgroundColor: Color(0xFFF0F2F5)),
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

    test('bare theme resolves sensor colors from the keys', () {
      expect(bare.effectiveSensor.backgroundColor, bare.keyColor);
      expect(bare.effectiveSensor.pressedColor, bare.keyPressedColor);
      expect(bare.effectiveSensor.border, bare.keyBorder);
      expect(bare.effectiveSensor.borderRadius, bare.keyBorderRadius);
    });

    test('fully specified sub-themes win over core-field fallbacks', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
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
        focus: KeyboardFocusTheme(
          keyColor: Color(0xFF777777),
          highlightColor: Color(0xFF888888),
          scale: 1.2,
          textStyle: TextStyle(fontSize: 11),
        ),
        sensor: KeyboardSensorTheme(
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

      expect(theme.effectiveFocus.keyColor, const Color(0xFF777777));
      expect(theme.effectiveFocus.highlightColor, const Color(0xFF888888));
      expect(theme.effectiveFocus.scale, 1.2);
      expect(theme.effectiveFocus.textStyle, const TextStyle(fontSize: 11));
    });

    test('partially specified sub-themes fall back per-field', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        keyTextStyle: TextStyle(fontSize: 20),
        popup: KeyboardPopupTheme(backgroundColor: Color(0xFF111111)),
        focus: KeyboardFocusTheme(scale: 1.1),
      );

      expect(theme.effectivePopup.backgroundColor, const Color(0xFF111111));
      expect(theme.effectivePopup.textColor, theme.textColor);
      expect(theme.effectivePopup.highlightColor, theme.keyPressedColor);
      expect(theme.effectivePopup.backdropBlur, isNull);

      expect(
        theme.effectiveFocus.keyColor,
        theme.keyPressedColor.withValues(alpha: 0.7),
      );
      expect(theme.effectiveFocus.highlightColor, theme.keyPressedColor);
      expect(theme.effectiveFocus.scale, 1.1);
      expect(theme.effectiveFocus.textStyle, theme.keyTextStyle);
    });

    test('focus keyColor falls back to keyPressedColor at 0.7 alpha', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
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
        board: KeyboardBoardTheme(backgroundColor: Color(colors[0])),
        keyColor: Color(colors[1]),
        keyPressedColor: Color(colors[2]),
        textColor: Color(colors[3]),
      );

      expect(theme.effectivePopup, same(theme.effectivePopup));
      expect(theme.effectiveFocus, same(theme.effectiveFocus));
      expect(theme.effectiveSensor, same(theme.effectiveSensor));
      expect(theme.effectiveSuggestion, same(theme.effectiveSuggestion));
    });

    test('a transparent board reads as the keys it shows for marks', () {
      const light = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0x00000000)),
        keyColor: Color(0xFFFFFFFF),
        keyPressedColor: Color(0xFFDDDDDD),
        textColor: Color(0xFF111111),
      );
      // A clear board has luminance 0 but is not dark: the light keys are
      // what shows through it, so the mark takes the light palette.
      expect(
        light.effectiveMark.success.border!.color,
        const Color(0xFF1E8E3E),
      );

      const dark = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0x00000000)),
        keyColor: Color(0xFF202020),
        keyPressedColor: Color(0xFF303030),
        textColor: Color(0xFFEEEEEE),
      );
      expect(dark.effectiveMark.success.border!.color, const Color(0xFF81C784));
    });
  });

  group('KeyboardSuggestionTheme', () {
    const bare = KeyboardTheme(
      board: KeyboardBoardTheme(backgroundColor: Color(0xFFF0F2F5)),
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
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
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
        KeyboardTheme.materialLight,
        KeyboardTheme.materialDark,
        KeyboardTheme.iosLight,
        KeyboardTheme.iosDark,
        KeyboardTheme.windowsLight,
        KeyboardTheme.windowsDark,
      ]) {
        expect(theme.effectiveSuggestion.textColor, isNotNull);
        expect(theme.effectiveSuggestion.emphasisTextColor, isNotNull);
        expect(theme.effectiveSuggestion.emphasisBackgroundColor, isNull);
      }
    });
  });

  group('KeyboardSensorTheme', () {
    const base = KeyboardSensorTheme(
      backgroundColor: Color(0xFF101010),
      pressedColor: Color(0xFF202020),
      border: BorderSide(color: Color(0xFF303030)),
      borderRadius: BorderRadius.all(Radius.circular(6)),
    );

    test('the control colours take part in copyWith, equality and lerp', () {
      const other = KeyboardSensorTheme(
        accentColor: Color(0xFF100000),
        onAccentColor: Color(0xFF200000),
        controlColor: Color(0xFF300000),
        trackColor: Color(0xFF400000),
        markColor: Color(0xFF500000),
      );
      final copy = const KeyboardSensorTheme().copyWith(
        accentColor: other.accentColor,
        onAccentColor: other.onAccentColor,
        controlColor: other.controlColor,
        trackColor: other.trackColor,
        markColor: other.markColor,
      );
      expect(copy, other);
      expect(copy.hashCode, other.hashCode);
      expect(copy, isNot(const KeyboardSensorTheme()));
      final end = KeyboardSensorTheme.lerp(base, other, 1);
      expect(end.accentColor, other.accentColor);
      expect(end.markColor, other.markColor);
    });

    test('the resolved accent is the primary key colour', () {
      const theme = KeyboardTheme.materialLight;
      expect(theme.effectiveSensor.accentColor, theme.primaryKeyColor);
      expect(theme.effectiveSensor.onAccentColor, theme.primaryKeyTextColor);
    });

    test('a raised control stands out from the plate in a dark theme', () {
      final sensorTheme = KeyboardTheme.materialDark.effectiveSensor;
      expect(
        sensorTheme.controlColor!.computeLuminance(),
        greaterThan(sensorTheme.backgroundColor!.computeLuminance()),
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
        const KeyboardSensorTheme(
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
      const other = KeyboardSensorTheme(
        backgroundColor: Color(0xFF303030),
        pressedColor: Color(0xFF404040),
        border: BorderSide(color: Color(0xFF505050), width: 3),
        borderRadius: BorderRadius.all(Radius.circular(14)),
      );
      final half = KeyboardSensorTheme.lerp(base, other, 0.5);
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
      expect(KeyboardSensorTheme.lerp(base, other, 0), base);
      expect(KeyboardSensorTheme.lerp(base, other, 1), other);
    });
  });

  group('theme extensions', () {
    const bare = KeyboardTheme(
      board: KeyboardBoardTheme(backgroundColor: Color(0xFFF0F2F5)),
      keyColor: Color(0xFFE0E0E0),
      keyPressedColor: Color(0xFFC0C0C0),
      textColor: Color(0xFF000000),
    );

    test('extensions register by type and read back by type', () {
      const tokens = _TestTokens(color: Color(0xFF112233), gap: 4);
      final theme = bare.copyWith(extensions: {_TestTokens: tokens});
      expect(theme.extension<_TestTokens>(), tokens);
      expect(theme.extension<_MissingTokens>(), isNull);
      expect(bare.extension<_TestTokens>(), isNull);
      expect(
        theme
            .copyWith(keyColor: const Color(0xFF000000))
            .extension<_TestTokens>(),
        tokens,
      );
      expect(theme.copyWith(extensions: {}).extension<_TestTokens>(), isNull);
    });

    test('extensions take part in equality and hashing', () {
      const tokens = _TestTokens(color: Color(0xFF112233), gap: 4);
      final theme = bare.copyWith(extensions: {_TestTokens: tokens});
      final same = bare.copyWith(
        extensions: {
          _TestTokens: const _TestTokens(color: Color(0xFF112233), gap: 4),
        },
      );
      final other = bare.copyWith(
        extensions: {
          _TestTokens: const _TestTokens(color: Color(0xFF445566), gap: 4),
        },
      );
      expect(theme, same);
      expect(theme.hashCode, same.hashCode);
      expect(theme, isNot(other));
      expect(bare.copyWith().extensions, isEmpty);
    });

    test('lerp blends extensions by type and switches lone ones', () {
      const fromTokens = _TestTokens(color: Color(0xFF000000), gap: 0);
      const toTokens = _TestTokens(color: Color(0xFFFFFFFF), gap: 10);
      const lone = _MissingTokens(size: 3);
      final from = bare.copyWith(
        extensions: {_TestTokens: fromTokens, _MissingTokens: lone},
      );
      final to = bare.copyWith(extensions: {_TestTokens: toTokens});

      final start = KeyboardTheme.lerp(from, to, 0);
      expect(start.extension<_TestTokens>()!.color, fromTokens.color);
      expect(start.extension<_TestTokens>()!.gap, 0);
      expect(start.extension<_MissingTokens>(), lone);

      final middle = KeyboardTheme.lerp(from, to, 0.5);
      expect(
        middle.extension<_TestTokens>()!.color,
        Color.lerp(fromTokens.color, toTokens.color, 0.5),
      );
      expect(middle.extension<_TestTokens>()!.gap, 5);
      expect(middle.extension<_MissingTokens>(), isNull);

      final end = KeyboardTheme.lerp(from, to, 1);
      expect(end.extension<_TestTokens>(), toTokens);
      expect(end.extension<_MissingTokens>(), isNull);

      expect(KeyboardTheme.lerp(from, from, 0.5), from);
      expect(KeyboardTheme.lerp(null, null, 0.5), KeyboardTheme.materialLight);
      expect(KeyboardTheme.lerp(null, to, 0).extension<_TestTokens>(), isNull);
    });
  });

  group('effectivePopup and lerp regressions', () {
    test('effectivePopup preserves itemScale, minItemSize, padding, and '
        'screenMargin', () {
      final theme = KeyboardTheme.materialLight.copyWith(
        popup: const KeyboardPopupTheme(
          itemScale: 1.4,
          minItemSize: 48,
          padding: 14,
          screenMargin: 12,
        ),
      );
      final resolved = theme.effectivePopup;
      expect(resolved.itemScale, 1.4);
      expect(resolved.minItemSize, 48);
      expect(resolved.padding, 14);
      expect(resolved.screenMargin, 12);
    });

    test('null/null border lerps preserve null', () {
      expect(
        KeyStyle.lerp(
          const KeyStyle(),
          const KeyStyle(color: Color(0xFF111111)),
          0.5,
        ).border,
        isNull,
      );
      expect(
        KeyboardSensorTheme.lerp(
          const KeyboardSensorTheme(),
          const KeyboardSensorTheme(backgroundColor: Color(0xFF111111)),
          0.5,
        ).border,
        isNull,
      );
      expect(
        KeyGroupTheme.lerp(
          const KeyGroupTheme(),
          const KeyGroupTheme(plateColor: Color(0xFF111111)),
          0.5,
        ).plateBorder,
        isNull,
      );
    });

    test('KeyboardMarkTheme.lerp toward null lerps to empty styles', () {
      const a = KeyboardMarkTheme(
        selected: KeyStyle(color: Color(0xFF112233)),
        success: KeyStyle(color: Color(0xFF223344)),
        warning: KeyStyle(color: Color(0xFF334455)),
        muted: KeyStyle(color: Color(0xFF445566)),
      );
      final atEnd = KeyboardMarkTheme.lerp(a, null, 1.0)!;
      expect(atEnd.selected.color!.a, 0);
      expect(atEnd.success.color!.a, 0);
      expect(atEnd.warning.color!.a, 0);
      expect(atEnd.muted.color!.a, 0);
    });
  });
}

/// Tokens a host might register on a theme.
class _TestTokens extends KeyboardThemeExtension<_TestTokens> {
  const _TestTokens({required this.color, required this.gap});

  final Color color;
  final double gap;

  @override
  _TestTokens copyWith({Color? color, double? gap}) =>
      _TestTokens(color: color ?? this.color, gap: gap ?? this.gap);

  @override
  _TestTokens lerp(_TestTokens other, double t) => _TestTokens(
    color: Color.lerp(color, other.color, t)!,
    gap: gap + (other.gap - gap) * t,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _TestTokens && other.color == color && other.gap == gap;

  @override
  int get hashCode => Object.hash(color, gap);
}

/// A second kind of host tokens, for lone-extension lerps.
class _MissingTokens extends KeyboardThemeExtension<_MissingTokens> {
  const _MissingTokens({required this.size});

  final double size;

  @override
  _MissingTokens copyWith({double? size}) =>
      _MissingTokens(size: size ?? this.size);

  @override
  _MissingTokens lerp(_MissingTokens other, double t) =>
      _MissingTokens(size: size + (other.size - size) * t);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _MissingTokens && other.size == size;

  @override
  int get hashCode => size.hashCode;
}
