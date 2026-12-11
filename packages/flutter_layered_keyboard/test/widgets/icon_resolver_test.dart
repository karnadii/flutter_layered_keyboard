import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// A glyph from a pack that is not Material Symbols at all.
const customBackspace = IconData(0xe001, fontFamily: 'CustomPack');

/// The custom glyph for the search action.
const customSearch = IconData(0xe002, fontFamily: 'CustomPack');

/// The custom glyph for the undo action.
const customUndo = IconData(0xe003, fontFamily: 'CustomPack');

Future<void> pumpKeyboard(
  WidgetTester tester, {
  required KeyboardKeymap keymap,
  KeyboardIconResolver? iconResolver,
  TextInputAction? textInputAction,
  Widget? toolbar,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await pumpHosted(
    tester,
    Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardThemes.materialLight,
          feedback: KeyboardFeedback.none,
          iconResolver: iconResolver,
          textInputAction: textInputAction,
          toolbar: toolbar,
        ),
      ],
    ),
  );
}

void main() {
  group('icon resolution', () {
    testWidgets('a key draws its own icon without a resolver', (tester) async {
      await pumpKeyboard(
        tester,
        keymap: keymapOf(const [
          [KeyBinding.backspace()],
        ]),
      );

      expect(find.byIcon(KeyboardIcons.backspace), findsOneWidget);
    });

    testWidgets('the resolver maps a key icon to the pack glyph', (
      tester,
    ) async {
      await pumpKeyboard(
        tester,
        keymap: keymapOf(const [
          [KeyBinding.backspace()],
        ]),
        iconResolver: (icon) =>
            icon.codePoint == KeyboardIcons.backspace.codePoint
            ? customBackspace
            : icon,
      );

      expect(find.byIcon(customBackspace), findsOneWidget);
      expect(find.byIcon(KeyboardIcons.backspace), findsNothing);
    });

    testWidgets('the Enter key action icon resolves too', (tester) async {
      await pumpKeyboard(
        tester,
        keymap: keymapOf([
          [const KeyBinding.enter()],
        ]),
        textInputAction: TextInputAction.search,
        iconResolver: (icon) => icon.codePoint == KeyboardIcons.search.codePoint
            ? customSearch
            : icon,
      );

      expect(find.byIcon(customSearch), findsOneWidget);
      expect(find.byIcon(KeyboardIcons.search), findsNothing);
    });

    testWidgets('toolbar chrome icons resolve through the same pack', (
      tester,
    ) async {
      await pumpKeyboard(
        tester,
        keymap: keymapOf(const [
          [KeyBinding.backspace()],
        ]),
        toolbar: const KeyboardToolbar(
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Undo',
              icon: KeyboardIcons.undo,
              action: KeyboardAction.undo(),
            ),
          ],
        ),
        iconResolver: (icon) =>
            icon.codePoint == KeyboardIcons.undo.codePoint ? customUndo : icon,
      );

      expect(find.byIcon(customUndo), findsOneWidget);
      expect(find.byIcon(KeyboardIcons.undo), findsNothing);
    });

    test('a built-in pack resolves to its font family twins', () {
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

    test('a pack resolver wins over the family twins', () {
      final pack = KeyboardIconPack(
        'Custom',
        'MaterialSymbolsOutlined',
        const [],
        resolver: (icon) => customBackspace,
      );

      expect(pack.resolveIcon(KeyboardIcons.backspace), customBackspace);
    });
  });
}
