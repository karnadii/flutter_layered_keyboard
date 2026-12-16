import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps a real editable field inside [LayeredKeyboardInput] and focuses it.
Future<void> pumpField(
  WidgetTester tester, {
  required KeyboardLanguage language,
  required TextInputType keyboardType,
}) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final controller = TextEditingController();
  final focusNode = FocusNode();
  addTearDown(controller.dispose);
  addTearDown(focusNode.dispose);

  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(800, 1200)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LayeredKeyboardInput(
          languages: KeyboardLanguages.registry,
          language: language,
          child: EditableText(
            controller: controller,
            focusNode: focusNode,
            style: const TextStyle(fontSize: 16),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF000000),
            keyboardType: keyboardType,
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byType(EditableText));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Korean web search shows the Korean letters', (tester) async {
    final korean = KeyboardLanguages.korean;
    await pumpField(
      tester,
      language: korean,
      keyboardType: TextInputType.webSearch,
    );

    final keyboard = tester.widget<LayeredKeyboard>(
      find.byType(LayeredKeyboard),
    );
    expect(keyboard.controller.keymap, korean.resolvedTextKeymap);
  });

  testWidgets('Korean URL fields keep the US URL layout', (tester) async {
    await pumpField(
      tester,
      language: KeyboardLanguages.korean,
      keyboardType: TextInputType.url,
    );

    final keyboard = tester.widget<LayeredKeyboard>(
      find.byType(LayeredKeyboard),
    );
    expect(keyboard.controller.keymap, UrlKeymap.standard);
  });
}
