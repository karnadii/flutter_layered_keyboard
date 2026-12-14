import 'package:flutter/painting.dart' show Color;

import 'kle_format_exception.dart';

/// Parses a KLE color string: `#rgb`, `#rrggbb` or `#rrggbbaa`.
///
/// Returns null instead of throwing for anything that is not one of those,
/// which is how legend text colors that are CSS names are left out of an
/// import.
Color? tryParseKleColor(String source) {
  final text = source.trim();
  if (!text.startsWith('#')) return null;
  final hex = text.substring(1);
  bool isHex(String part) =>
      part.isNotEmpty &&
      part.codeUnits.every(
        (unit) =>
            (unit >= 0x30 && unit <= 0x39) ||
            (unit >= 0x41 && unit <= 0x46) ||
            (unit >= 0x61 && unit <= 0x66),
      );
  if (!isHex(hex)) return null;
  int channel(String part) => int.parse(part, radix: 16);
  return switch (hex.length) {
    3 => Color(
      0xFF000000 |
          (channel(hex[0]) * 0x11 << 16) |
          (channel(hex[1]) * 0x11 << 8) |
          channel(hex[2]) * 0x11,
    ),
    6 => Color(0xFF000000 | channel(hex)),
    8 => Color(
      (channel(hex.substring(6)) << 24) | channel(hex.substring(0, 6)),
    ),
    _ => null,
  };
}

/// Parses [source] as a KLE color, or throws a [KleFormatException] at
/// [row] and [key].
Color parseKleColor(String source, {required int row, int? key}) {
  final color = tryParseKleColor(source);
  if (color == null) {
    throw KleFormatException(
      row: row,
      key: key,
      reason: 'invalid color "$source": expected #rgb or #rrggbb',
    );
  }
  return color;
}

/// [color] as KLE writes it: `#rrggbb`, or `#rrggbbaa` when it has alpha.
String formatKleColor(Color color) {
  String hex(int value) => value.toRadixString(16).padLeft(2, '0');
  final rgb =
      '${hex((color.r * 255).round())}'
      '${hex((color.g * 255).round())}'
      '${hex((color.b * 255).round())}';
  if (color.a >= 1) return '#$rgb';
  return '#$rgb${hex((color.a * 255).round())}';
}
