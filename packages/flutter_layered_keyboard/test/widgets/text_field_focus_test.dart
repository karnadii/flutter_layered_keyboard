import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('clicking a key keeps the text field focused', (tester) async {
    final text = TextEditingController();
    final focus = FocusNode();
    final keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    final target = TextEditingControllerTarget(text, focusNode: focus);
    addTearDown(target.dispose);
    keyboard.attachTarget(target);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    addTearDown(keyboard.dispose);

    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Column(
          children: [
            EditableText(
              controller: text,
              focusNode: focus,
              autofocus: true,
              keyboardType: TextInputType.none,
              style: const TextStyle(fontSize: 16),
              cursorColor: const Color(0xFF000000),
              backgroundCursorColor: const Color(0xFF000000),
            ),
            const Spacer(),
            LayeredKeyboard(
              controller: keyboard,
              theme: KeyboardThemes.materialLight,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);

    await tester.tap(find.text('q'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();

    expect(text.text, 'q');
    expect(focus.hasFocus, isTrue);
  });
}
