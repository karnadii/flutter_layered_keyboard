import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The dark ThinkPad board the device pages share: near-black matte
/// keycaps, square corners, and the ThinkPad red as the region accent.
/// Pages using it show [UsEnKeymap.withoutEmojiKey] (or a keymap built
/// on it), so the board is the same everywhere it appears.
KeyboardTheme thinkpadTheme(Color seedColor) =>
    KeyboardTheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.dark,
    ).copyWith(
      backgroundColor: const Color(0xFF101216),
      keyColor: const Color(0xFF1B1E24),
      keyPressedColor: const Color(0xFF2A2E36),
      textColor: const Color(0xFFC9CDD4),
      actionKeyColor: const Color(0xFF1F2229),
      actionKeyPressedColor: const Color(0xFF2B2F38),
      actionKeyTextColor: const Color(0xFFC9CDD4),
      primaryKeyColor: const Color(0xFFC1272D),
      primaryKeyTextColor: Colors.white,
      horizontalKeySpacing: 2,
      keyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      actionKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      // The seed theme rounds its primary and layer keys into discs;
      // a ThinkPad's caps are square.
      primaryKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      layerKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      keyBorder: const BorderSide(color: Color(0xFF060708)),
      keyboardPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      region: const KeyboardRegionTheme(
        backgroundColor: Color(0xFF1A1D23),
        pressedColor: Color(0xFF22252C),
        border: BorderSide(color: Color(0xFF060708)),
        borderRadius: BorderRadius.all(Radius.circular(6)),
        accentColor: Color(0xFFC1272D),
        onAccentColor: Colors.white,
        controlColor: Color(0xFF2A2E36),
        markColor: Color(0xFFC9CDD4),
      ),
    );
