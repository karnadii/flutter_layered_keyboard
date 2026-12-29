// Fields for addresses and numbers keep the Latin letters that are typed, in a
// language that composes its script from them too.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

Future<String> typeInto(
  WidgetTester tester,
  KeyboardLanguage language,
  TextInputType type,
  String keys,
) async {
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
            keyboardType: type,
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byType(EditableText));
  await tester.pumpAndSettle();
  final keyboard = tester.widget<LayeredKeyboard>(find.byType(LayeredKeyboard));
  for (final key in keys.characters) {
    keyboard.controller.tapBinding(KeyBinding.character(key));
    await tester.pump();
  }
  return controller.text;
}

void main() {
  final cases = <(String, KeyboardLanguage, TextInputType, String)>[
    (
      'Vietnamese email',
      KeyboardLanguages.vietnamese,
      TextInputType.emailAddress,
      'aaron.lewis@gmail.com',
    ),
    (
      'Vietnamese URL',
      KeyboardLanguages.vietnamese,
      TextInputType.url,
      'google.com/news',
    ),
    (
      'Japanese email',
      KeyboardLanguages.japanese,
      TextInputType.emailAddress,
      'karnadi@gmail.com',
    ),
    (
      'Japanese phone',
      KeyboardLanguages.japanese,
      TextInputType.phone,
      '0812-3456',
    ),
    (
      'Japanese signed number',
      KeyboardLanguages.japanese,
      const TextInputType.numberWithOptions(signed: true),
      '-5',
    ),
    (
      'Chinese email',
      KeyboardLanguages.chinese,
      TextInputType.emailAddress,
      'li3@qq.com',
    ),
  ];
  for (final (name, language, type, keys) in cases) {
    testWidgets('$name field keeps what is typed', (tester) async {
      expect(await typeInto(tester, language, type, keys), keys);
    });
  }
}
