import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';
import 'package:flutter_layered_keyboard/src/widgets/keycap_shadows.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardMotionTheme', () {
    test('a theme without motion resolves to all-null timings', () {
      final motion = KeyboardThemes.materialLight.effectiveMotion;
      expect(motion.keyPressDuration, isNull);
      expect(motion.panelOpenDuration, isNull);
      expect(motion.keyPressDepth, isNull);
    });

    test('copyWith replaces only the given timings', () {
      const base = KeyboardMotionTheme(
        keyPressDuration: Duration(milliseconds: 10),
      );
      final copy = base.copyWith(
        panelCloseDuration: const Duration(milliseconds: 30),
      );
      expect(copy.keyPressDuration, const Duration(milliseconds: 10));
      expect(copy.panelCloseDuration, const Duration(milliseconds: 30));
      expect(copy, isNot(base));
    });

    test('lerp interpolates durations from the built-in defaults', () {
      final lerped = KeyboardMotionTheme.lerp(
        null,
        const KeyboardMotionTheme(
          keyPressDuration: Duration(milliseconds: 150),
        ),
        0.5,
      );
      // Between the built-in 50ms and the target 150ms.
      expect(lerped!.keyPressDuration, const Duration(milliseconds: 100));
      expect(lerped.panelOpenDuration, isNull);
    });

    test('the theme carries motion through copyWith and equality', () {
      const motion = KeyboardMotionTheme(
        panelOpenDuration: Duration(milliseconds: 400),
      );
      final themed = KeyboardThemes.materialLight.copyWith(motion: motion);
      expect(
        themed.effectiveMotion.panelOpenDuration,
        motion.panelOpenDuration,
      );
      expect(themed, isNot(KeyboardThemes.materialLight));
      expect(KeyboardThemes.materialLight.copyWith(motion: motion), themed);
    });
  });

  group('key shadow color', () {
    test('the theme shadow color tints every style at its own opacity', () {
      const tint = Color(0xFF112233);
      final theme = KeyboardThemes.materialLight.copyWith(
        keyShadowColor: tint,
        keyElevation: 2,
        keyShadowStyle: KeyShadowStyle.soft,
      );

      final resting = keycapShadows(theme, isPressed: false, scaleFactor: 1);
      expect(resting.single.color, tint.withValues(alpha: 0.12));

      final pressed = keycapShadows(theme, isPressed: true, scaleFactor: 1);
      expect(pressed.single.color, tint.withValues(alpha: 0.06));
    });

    test('without a shadow color the shadows stay black', () {
      final theme = KeyboardThemes.materialLight.copyWith(keyElevation: 2);
      final resting = keycapShadows(theme, isPressed: false, scaleFactor: 1);
      expect(
        resting.single.color,
        const Color(0xFF000000).withValues(alpha: 0.22),
      );
    });
  });

  group('popup geometry from the popup theme', () {
    PopupGeometry geometry(KeyboardPopupTheme popup) => PopupGeometry(
      keySize: const Size(40, 52),
      keyGlobalOffset: const Offset(100, 400),
      screenWidth: 400,
      screenHeight: 800,
      itemCount: 1,
      itemScale: popup.itemScale ?? PopupGeometry.defaultItemScale,
      minItemSize: popup.minItemSize ?? PopupGeometry.defaultMinItemSize,
      padding: popup.padding ?? PopupGeometry.defaultPadding,
      screenMargin: popup.screenMargin ?? PopupGeometry.defaultScreenMargin,
    );

    test('defaults keep the built-in sizes', () {
      final plain = geometry(const KeyboardPopupTheme());
      expect(plain.popupPadding, 10.0);
      expect(plain.itemSize, closeTo(52 * 1.1, 0.01));
    });

    test('theme values size the popup items', () {
      final custom = geometry(
        const KeyboardPopupTheme(
          itemScale: 2,
          minItemSize: 60,
          padding: 20,
          screenMargin: 4,
        ),
      );
      expect(custom.popupPadding, 20.0);
      expect(custom.itemSize, 104.0);
      expect(custom.screenMargin, 4.0);
    });
  });
}
