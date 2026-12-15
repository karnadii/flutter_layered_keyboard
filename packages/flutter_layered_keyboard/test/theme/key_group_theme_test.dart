import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyGroupTheme', () {
    test('a theme without one resolves its plate from its key colours', () {
      final light = KeyboardTheme.materialLight.effectiveKeyGroup;
      expect(light.plateColor, isNot(KeyboardTheme.materialLight.keyColor));
      expect(
        light.plateColor,
        isNot(KeyboardTheme.materialLight.board.backgroundColor),
      );
      expect(light.plateShadows, isEmpty);
      expect(light.defaultPadding, 0.1);
      expect(light.sectorDividerColor, isNotNull);

      final dark = KeyboardTheme.materialDark.effectiveKeyGroup;
      expect(dark.plateColor, isNot(KeyboardTheme.materialDark.keyColor));
      expect(
        dark.plateColor,
        isNot(KeyboardTheme.materialDark.board.backgroundColor),
      );
    });

    test('set fields win over the resolved defaults', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFEEEEEE)),
        keyColor: Color(0xFFFFFFFF),
        keyPressedColor: Color(0xFFDDDDDD),
        textColor: Color(0xFF111111),
        keyGroup: KeyGroupTheme(
          plateColor: Color(0xFFAABBCC),
          plateBorder: BorderSide(color: Color(0xFF000000), width: 2),
          plateShadows: [BoxShadow(color: Color(0xFF000000), blurRadius: 4)],
          sectorDividerColor: Color(0xFF445566),
          defaultPadding: 0.25,
        ),
      );
      final effective = theme.effectiveKeyGroup;
      expect(effective.plateColor, const Color(0xFFAABBCC));
      expect(effective.plateBorder?.width, 2);
      expect(effective.plateShadows, hasLength(1));
      expect(effective.sectorDividerColor, const Color(0xFF445566));
      expect(effective.defaultPadding, 0.25);
    });

    test('copyWith, lerp and equality follow the other sub-themes', () {
      const group = KeyGroupTheme(plateColor: Color(0xFF000000));
      final copy = group.copyWith(defaultPadding: 0.3);
      expect(copy.plateColor, group.plateColor);
      expect(copy.defaultPadding, 0.3);
      expect(copy, isNot(group));

      final halfway = KeyGroupTheme.lerp(
        group,
        const KeyGroupTheme(plateColor: Color(0xFFFFFFFF), defaultPadding: 0.3),
        0.5,
      );
      expect(
        halfway.plateColor,
        Color.lerp(const Color(0xFF000000), const Color(0xFFFFFFFF), 0.5),
      );
      expect(halfway.defaultPadding, closeTo(0.2, 1e-9));

      final theme = KeyboardTheme.materialLight.copyWith(keyGroup: group);
      expect(theme.keyGroup, group);
      expect(
        KeyboardTheme.lerp(
          theme,
          KeyboardTheme.materialLight,
          0,
        ).keyGroup?.plateColor,
        group.plateColor,
      );
      expect(KeyboardTheme.lerp(null, null, 0.5).keyGroup, isNull);
      expect(
        KeyboardTheme.materialLight.copyWith(keyGroup: group),
        isNot(KeyboardTheme.materialLight),
      );
    });

    test('a transparent board reads as the keys it shows', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0x00000000)),
        keyColor: Color(0xFFFFFFFF),
        keyPressedColor: Color(0xFFDDDDDD),
        textColor: Color(0xFF111111),
      );
      // A clear board has luminance 0 but is not dark: the light keys are
      // what shows through it, so the plate takes the light shading.
      expect(
        theme.effectiveKeyGroup.plateColor,
        Color.alphaBlend(
          const Color(0xFF000000).withValues(alpha: 0.09),
          const Color(0xFFFFFFFF),
        ),
      );
    });

    test('every preset resolves a plate colour', () {
      for (final theme in [
        KeyboardTheme.materialLight,
        KeyboardTheme.materialDark,
        KeyboardTheme.iosLight,
        KeyboardTheme.iosDark,
        KeyboardTheme.windowsLight,
        KeyboardTheme.windowsDark,
      ]) {
        expect(theme.effectiveKeyGroup.plateColor, isNotNull);
        expect(theme.effectiveKeyGroup.sectorDividerColor, isNotNull);
      }
      expect(
        KeyboardTheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
        ).effectiveKeyGroup.plateColor,
        isNotNull,
      );
    });
  });
}
