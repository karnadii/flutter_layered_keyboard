import 'package:flutter/widgets.dart';

import 'keyboard_theme.dart';

/// Built-in themes modelled on common mobile and desktop keyboards.
abstract final class KeyboardThemes {
  /// A light theme in the style of Gboard, with pill-shaped Enter and layer keys.
  ///
  /// The horizontal key spacing is Gboard's 1.1% of the keyboard width, so keys
  /// sit where its users expect them.
  static const KeyboardTheme gboardLight = KeyboardTheme(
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

  /// A dark theme in the style of Gboard, with pill-shaped Enter and layer keys.
  ///
  /// The horizontal key spacing is Gboard's 1.1% of the keyboard width, so keys
  /// sit where its users expect them.
  static const KeyboardTheme gboardDark = KeyboardTheme(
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
    keyPadding: EdgeInsets.all(2),
    keyHeight: 52.0,
    iconColor: Color(0xFF000000),
    actionIconColor: Color(0xFF000000),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xCCFFFFFF),
      textColor: Color(0xFF000000),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      highlightColor: Color(0xFFD1D3D9),
      backdropBlur: 16.0,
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
    keyPadding: EdgeInsets.all(2),
    keyHeight: 52.0,
    iconColor: Color(0xFFFFFFFF),
    actionIconColor: Color(0xFFFFFFFF),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xCC333333),
      textColor: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      highlightColor: Color(0xFF555555),
      backdropBlur: 16.0,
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
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFF000000),
    actionIconColor: Color(0xFF000000),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF000000),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFFF3F3F3),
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
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFFFFFFFF),
    actionIconColor: Color(0xFFFFFFFF),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xFF2B2B2B),
      textColor: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFF3B3B3B),
    ),
  );

  /// A light Material 3 theme.
  static const KeyboardTheme materialLight = KeyboardTheme(
    backgroundColor: Color(0xFFF3F4F9),
    keyColor: Color(0xFFFFFFFF),
    keyPressedColor: Color(0xFFE1E2EC),
    textColor: Color(0xFF1A1C1E),
    actionKeyColor: Color(0xFFE1E2EC),
    actionKeyPressedColor: Color(0xFFC7CADB),
    actionKeyActiveColor: Color(0xFFC5D2FF),
    actionKeyActiveTextColor: Color(0xFF1A237E),
    primaryKeyColor: Color(0xFF3F51B5),
    primaryKeyPressedColor: Color(0xFF303F9F),
    primaryKeyTextColor: Color(0xFFFFFFFF),
    keyBorderRadius: BorderRadius.all(Radius.circular(6)),
    primaryKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    layerKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    keySpacing: 4.4,
    horizontalKeySpacing: 4.4,
    verticalKeySpacing: 9.0,
    keyElevation: 0.0,
    keyShadowStyle: KeyShadowStyle.none,
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFF1A1C1E),
    actionIconColor: Color(0xFF1A1C1E),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xD9FFFFFF),
      textColor: Color(0xFF1A1C1E),
      highlightColor: Color(0xFF3F51B5),
      highlightTextColor: Color(0xFFFFFFFF),
      backdropBlur: 12.0,
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFFDDE1FF),
      border: BorderSide(color: Color(0xFF43474E), width: 2),
      scale: 1.05,
    ),
  );

  /// A dark Material 3 theme.
  static const KeyboardTheme materialDark = KeyboardTheme(
    backgroundColor: Color(0xFF1A1C1E),
    keyColor: Color(0xFF2F3033),
    keyPressedColor: Color(0xFF44474B),
    textColor: Color(0xFFE2E2E6),
    actionKeyColor: Color(0xFF44474B),
    actionKeyPressedColor: Color(0xFF5C6066),
    actionKeyActiveColor: Color(0xFF414A6B),
    actionKeyActiveTextColor: Color(0xFFDDE1FF),
    primaryKeyColor: Color(0xFFB4C5FF),
    primaryKeyPressedColor: Color(0xFF93AAFF),
    primaryKeyTextColor: Color(0xFF0A2463),
    keyBorderRadius: BorderRadius.all(Radius.circular(6)),
    primaryKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    layerKeyBorderRadius: BorderRadius.all(Radius.circular(24)),
    keySpacing: 4.4,
    horizontalKeySpacing: 4.4,
    verticalKeySpacing: 9.0,
    keyElevation: 0.0,
    keyShadowStyle: KeyShadowStyle.none,
    keyPadding: EdgeInsets.all(4),
    keyHeight: 52.0,
    iconColor: Color(0xFFE2E2E6),
    actionIconColor: Color(0xFFE2E2E6),
    popup: KeyboardPopupTheme(
      backgroundColor: Color(0xD92F3033),
      textColor: Color(0xFFE2E2E6),
      highlightColor: Color(0xFFB4C5FF),
      highlightTextColor: Color(0xFF0A2463),
      backdropBlur: 12.0,
    ),
    focus: KeyboardFocusTheme(
      keyColor: Color(0xFF44474B),
      border: BorderSide(color: Color(0xFFD1E4FF), width: 2),
      scale: 1.05,
    ),
  );

  /// The built-in theme that suits [platform] and [brightness].
  ///
  /// iOS and Windows get a theme like their own keyboards, and every other
  /// platform gets the Gboard one.
  static KeyboardTheme forPlatform(
    TargetPlatform platform,
    Brightness brightness,
  ) {
    final isDark = brightness == Brightness.dark;

    return switch (platform) {
      TargetPlatform.iOS => isDark ? iosDark : iosLight,
      TargetPlatform.windows => isDark ? windowsDark : windowsLight,
      _ => isDark ? gboardDark : gboardLight,
    };
  }
}
