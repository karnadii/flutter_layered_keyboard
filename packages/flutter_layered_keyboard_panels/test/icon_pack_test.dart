import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

/// A glyph from a pack that is not Material Symbols at all.
const customBackspace = IconData(0xe001, fontFamily: 'CustomPack');

void main() {
  group('KeyboardIconPack', () {
    test('a built-in pack draws the keyboard glyphs in its style', () {
      final outlined = KeyboardIconPack.builtIns.firstWhere(
        (pack) => pack.name == 'Outlined',
      );
      final sharp = KeyboardIconPack.builtIns.firstWhere(
        (pack) => pack.name == 'Sharp',
      );
      final rounded = KeyboardIconPack.builtIns.first;

      expect(outlined.resolveIcon(KeyboardIcons.backspace), Symbols.backspace);
      expect(
        sharp.resolveIcon(KeyboardIcons.backspace),
        Symbols.backspace_sharp,
      );
      expect(
        rounded.resolveIcon(KeyboardIcons.backspace),
        KeyboardIcons.backspace,
      );
    });

    test('a pack resolver wins over the style', () {
      final pack = KeyboardIconPack(
        'Custom',
        const [],
        resolver: (icon) => customBackspace,
      );

      expect(pack.resolveIcon(KeyboardIcons.backspace), customBackspace);
    });
  });
}
