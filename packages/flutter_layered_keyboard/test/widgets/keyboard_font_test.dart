import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// A theme whose key labels are lettered in a picked font, the way a
/// host merges a font option into the theme.
final pickedFontTheme = KeyboardTheme.materialLight.copyWith(
  keyTextStyle: const TextStyle(fontFamily: 'CustomFont'),
  hintTextStyle: const TextStyle(fontFamily: 'CustomFont'),
);

void main() {
  group('the key font reaches key-adjacent text', () {
    testWidgets('the press popup previews in the key font', (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Stack(
              children: [
                KeyPopup(
                  label: 'A',
                  theme: pickedFontTheme,
                  keyGlobalOffset: const Offset(200, 500),
                  keySize: const Size(36, 52),
                ),
              ],
            ),
          ),
        ),
      );

      // The label carries no style of its own; it is lettered by
      // the popup shell's ambient style.
      final ambient = tester.widgetList<DefaultTextStyle>(
        find.ancestor(
          of: find.text('A'),
          matching: find.byType(DefaultTextStyle),
        ),
      );
      expect(ambient, isNotEmpty);
      for (final style in ambient) {
        expect(style.style.fontFamily, 'CustomFont');
      }
    });

    testWidgets('suggestions and bar labels inherit the key font', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        LayeredKeyboardOverlay(
          controller: controller,
          theme: pickedFontTheme,
          feedback: KeyboardFeedback.none,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuggestionStrip(
                suggestions: const [Suggestion('hello')],
                onSelected: (_) {},
              ),
              KeyboardBarButton(
                semanticLabel: 'Menu',
                label: 'Menu',
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      final suggestion = tester.widget<Text>(find.text('hello'));
      expect(suggestion.style?.fontFamily, 'CustomFont');
      final barLabel = tester.widget<Text>(find.text('Menu'));
      expect(barLabel.style?.fontFamily, 'CustomFont');
    });

    testWidgets('keyTextStyle without fontSize still scales key labels', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        SizedBox(
          width: 400,
          child: LayeredKeyboard(
            controller: controller,
            theme: pickedFontTheme,
            feedback: KeyboardFeedback.none,
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('a'));
      expect(text.style?.fontFamily, 'CustomFont');
      expect(text.style?.fontSize, isNotNull);
      expect(text.style!.fontSize!, greaterThan(14));
    });
  });
}
