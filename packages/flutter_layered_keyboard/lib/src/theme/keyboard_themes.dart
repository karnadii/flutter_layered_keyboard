import 'package:flutter/widgets.dart';

import 'keyboard_theme.dart';

/// Built-in themes modelled on common mobile and desktop keyboards.
abstract final class KeyboardThemes {
  /// The light Material theme: Gboard's colors and spacing, with
  /// pill-shaped Enter and layer keys.
  ///
  /// The horizontal key spacing is Gboard's 1.1% of the keyboard width, so keys
  /// sit where its users expect them.
  static const KeyboardTheme materialLight = KeyboardTheme(
    backgroundColor: Color(0xFFECEEF4),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFDFE3EB),
    textColor: Color(0xFF202124),
    actionKeyColor: Color(0xFFD5DAE4),
    actionKeyPressedColor: Color(0xFFC0C7D4),
    actionKeyActiveColor: Color(0xFFBED3FA),
    actionKeyActiveTextColor: Color(0xFF174EA6),
    primaryKeyColor: Color(0xFF1A73E8),
    primaryKeyPressedColor: Color(0xFF1557B0),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(6)),
    primaryKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    layerKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    keySpacing: 4.4,
    horizontalKeySpacing: 4.4,
    verticalKeySpacing: 10.0,
    keyElevation: 1.0,
    keyShadowStyle: KeyShadowStyle.keycapLip,
    hoverColor: Color(0xFFEEF0F3),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFF202124),
    actionIconColor: Color(0xFF3C4043),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF202124),
      highlightColor: Color(0xFF1A73E8),
      highlightTextColor: Color(0xFFFFFFFF),
    ),
  );

  /// The dark Material theme: Gboard's colors and spacing, with
  /// pill-shaped Enter and layer keys.
  ///
  /// The horizontal key spacing is Gboard's 1.1% of the keyboard width, so keys
  /// sit where its users expect them.
  static const KeyboardTheme materialDark = KeyboardTheme(
    backgroundColor: Color(0xFF17191C),
    keyColor: Color(0xFF2D3136),
    keyPressedColor: Color(0xFF42474E),
    textColor: Color(0xFFECEFF1),
    actionKeyColor: Color(0xFF3B4047),
    actionKeyPressedColor: Color(0xFF50565F),
    actionKeyActiveColor: Color(0xFF3D5578),
    actionKeyActiveTextColor: Color(0xFFD2E3FC),
    primaryKeyColor: Color(0xFF8AB4F8),
    primaryKeyPressedColor: Color(0xFF669DF6),
    primaryKeyTextColor: Color(0xFF17263C),
    keyBorderRadius: BorderRadius.all(Radius.circular(6)),
    primaryKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    layerKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    keySpacing: 4.4,
    horizontalKeySpacing: 4.4,
    verticalKeySpacing: 10.0,
    keyElevation: 0.0,
    keyShadowStyle: KeyShadowStyle.none,
    hoverColor: Color(0xFF3A3F46),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFFECEFF1),
    actionIconColor: Color(0xFFE0E3E7),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFF3F444A),
      textColor: Color(0xFFECEFF1),
      highlightColor: Color(0xFF8AB4F8),
      highlightTextColor: Color(0xFF17263C),
    ),
  );

  /// A light theme in the style of the iOS keyboard.
  static const KeyboardTheme iosLight = KeyboardTheme(
    backgroundColor: Color(0xFFD1D3D9),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFACB0B8),
    textColor: Color(0xFF000000),
    actionKeyColor: Color(0xFFACB0B8),
    actionKeyPressedColor: Color(0xFF8E939B),
    actionKeyActiveColor: Color(0xFFFFFFFF),
    actionKeyActiveTextColor: Color(0xFF000000),
    primaryKeyColor: Color(0xFF007AFF),
    primaryKeyPressedColor: Color(0xFF005EC4),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(5)),
    keySpacing: 6.0,
    horizontalKeySpacing: 6.0,
    verticalKeySpacing: 10.0,
    keyElevation: 1.0,
    keyShadowStyle: KeyShadowStyle.keycapLip,
    hoverColor: Color(0xFFD6D8DC),
    keyPadding: EdgeInsets.all(2),
    keyHeight: 52.0,
    iconColor: Color(0xFF000000),
    actionIconColor: Color(0xFF000000),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xCCFFFFFF),
      textColor: Color(0xFF000000),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      highlightColor: Color(0xFFD1D3D9),
      highlightTextColor: Color(0xFF000000),
      backdropBlur: 16.0,
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFFBEC2C8),
      border: BorderSide(color: Color(0xFF007AFF), width: 2),
      scale: 1.05,
    ),
  );

  /// A dark theme in the style of the iOS keyboard.
  static const KeyboardTheme iosDark = KeyboardTheme(
    backgroundColor: Color(0xFF161618),
    keyColor: Color(0xFF3B3B3D),
    keyPressedColor: Color(0xFF5A5A5E),
    textColor: Color(0xFFFFFFFF),
    actionKeyColor: Color(0xFF262628),
    actionKeyPressedColor: Color(0xFF3E3E42),
    actionKeyActiveColor: Color(0xFFFFFFFF),
    actionKeyActiveTextColor: Color(0xFF000000),
    primaryKeyColor: Color(0xFF0A84FF),
    primaryKeyPressedColor: Color(0xFF006AE0),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(5)),
    keySpacing: 6.0,
    horizontalKeySpacing: 6.0,
    verticalKeySpacing: 10.0,
    keyElevation: 0.0,
    keyShadowStyle: KeyShadowStyle.none,
    hoverColor: Color(0xFF4A4A4E),
    keyPadding: EdgeInsets.all(2),
    keyHeight: 52.0,
    iconColor: Color(0xFFFFFFFF),
    actionIconColor: Color(0xFFFFFFFF),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xCC333333),
      textColor: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      highlightColor: Color(0xFF555555),
      highlightTextColor: Color(0xFFFFFFFF),
      backdropBlur: 16.0,
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFF5A5A5E),
      border: BorderSide(color: Color(0xFF0A84FF), width: 2),
      scale: 1.05,
    ),
  );

  /// A light theme in the style of the Windows 11 touch keyboard.
  static const KeyboardTheme windowsLight = KeyboardTheme(
    backgroundColor: Color(0xFFF3F3F3),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFE5E5E5),
    textColor: Color(0xFF000000),
    actionKeyColor: Color(0xFFF9F9F9),
    actionKeyPressedColor: Color(0xFFE0E0E0),
    actionKeyActiveColor: Color(0xFFD1E4FF),
    actionKeyActiveTextColor: Color(0xFF004578),
    primaryKeyColor: Color(0xFF0067C0),
    primaryKeyPressedColor: Color(0xFF00539C),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(4)),
    keySpacing: 4.0,
    horizontalKeySpacing: 4.0,
    verticalKeySpacing: 5.0,
    keyElevation: 0.5,
    keyShadowStyle: KeyShadowStyle.keycapLip,
    hoverColor: Color(0xFFEDEDED),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFF000000),
    actionIconColor: Color(0xFF000000),
    keyBorder: BorderSide(color: Color(0x1A000000), width: 1),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF000000),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFFF3F3F3),
      highlightTextColor: Color(0xFF000000),
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFFD1E4FF),
      border: BorderSide(color: Color(0xFF0067C0), width: 2),
      scale: 1.05,
    ),
  );

  /// A dark theme in the style of the Windows 11 touch keyboard.
  static const KeyboardTheme windowsDark = KeyboardTheme(
    backgroundColor: Color(0xFF1C1C1C),
    keyColor: Color(0xFF2B2B2B),
    keyPressedColor: Color(0xFF3B3B3B),
    textColor: Color(0xFFFFFFFF),
    actionKeyColor: Color(0xFF323232),
    actionKeyPressedColor: Color(0xFF4B4B4B),
    actionKeyActiveColor: Color(0xFF2F4B70),
    actionKeyActiveTextColor: Color(0xFFE3F2FD),
    primaryKeyColor: Color(0xFF4CC2FF),
    primaryKeyPressedColor: Color(0xFF38AEE8),
    primaryKeyTextColor: Color(0xFF001F33),
    keyBorderRadius: BorderRadius.all(Radius.circular(4)),
    keySpacing: 4.0,
    horizontalKeySpacing: 4.0,
    verticalKeySpacing: 5.0,
    keyElevation: 0.0,
    keyShadowStyle: KeyShadowStyle.none,
    hoverColor: Color(0xFF333334),
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFFFFFFFF),
    actionIconColor: Color(0xFFFFFFFF),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFF2B2B2B),
      textColor: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFF3B3B3B),
      highlightTextColor: Color(0xFFFFFFFF),
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFF2F4B70),
      border: BorderSide(color: Color(0xFF4CC2FF), width: 2),
      scale: 1.05,
    ),
  );

  /// A Material theme in your app's colors.
  ///
  /// [colors] carries the Material 3 roles of the host app's color scheme,
  /// so the keyboard matches the app around it. The shape, spacing and
  /// elevation are [materialLight]'s or [materialDark]'s, by [brightness];
  /// only the colors come from [colors]. See `KeyboardMaterialColors` for
  /// the roles and `KeyboardTheme.fromMaterialColors`.
  static KeyboardTheme material(
    KeyboardMaterialColors colors, {
    required Brightness brightness,
  }) => KeyboardTheme.fromMaterialColors(colors, brightness: brightness);

  /// A Material theme generated from one [seed] color.
  ///
  /// Different seeds give different themes, through
  /// `KeyboardTheme.fromSeed`. The shape and spacing are the Material
  /// presets'; only the colors come from [seed].
  static KeyboardTheme materialFromSeed(
    Color seed, {
    Brightness brightness = Brightness.light,
  }) => KeyboardTheme.fromSeed(seedColor: seed, brightness: brightness);

  /// The built-in theme that suits [platform] and [brightness].
  ///
  /// iOS and Windows get a theme like their own keyboards, and every other
  /// platform gets the Material one.
  static KeyboardTheme forPlatform(
    TargetPlatform platform,
    Brightness brightness,
  ) {
    final isDark = brightness == Brightness.dark;

    return switch (platform) {
      TargetPlatform.iOS => isDark ? iosDark : iosLight,
      TargetPlatform.windows => isDark ? windowsDark : windowsLight,
      _ => isDark ? materialDark : materialLight,
    };
  }
}
