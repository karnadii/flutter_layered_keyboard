import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

void main() {
  group('TextInputType.none', () {
    testWidgets('shows no keyboard and show() does nothing', (tester) async {
      await tester.pumpWidget(
        inputApp(body: const TextField(keyboardType: TextInputType.none)),
      );
      await focusField(tester);
      expect(keyboard, findsNothing);

      final handle = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      );
      handle.show();
      await tester.pumpAndSettle();
      expect(keyboard, findsNothing);
    });

    testWidgets('leaves a shared controller keymap alone', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              LayeredKeyboardInput(controller: controller, child: child!),
          home: const Scaffold(
            body: TextField(keyboardType: TextInputType.none),
          ),
        ),
      );
      await focusField(tester);
      expect(controller.keymap, UsEnKeymap.defaultKeymap);
    });

    testWidgets('moving from a text field hides the keyboard', (tester) async {
      await tester.pumpWidget(
        inputApp(
          body: const Column(
            children: [
              TextField(key: Key('a')),
              TextField(key: Key('b'), keyboardType: TextInputType.none),
            ],
          ),
        ),
      );
      await focusField(tester, find.byKey(const Key('a')));
      expect(keyboard, findsOneWidget);
      await focusField(tester, find.byKey(const Key('b')));
      expect(keyboard, findsNothing);
    });
  });

  testWidgets('showing a password keeps the keymap, layer and height', (
    tester,
  ) async {
    var obscure = true;
    late void Function(void Function()) update;
    await tester.pumpWidget(
      inputApp(
        body: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return TextField(obscureText: obscure);
          },
        ),
      ),
    );
    await focusField(tester);
    final controller = tester.widget<LayeredKeyboard>(keyboard).controller;
    final height = tester.getSize(keyboard).height;

    await press(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is LayeredKeyboardKey && widget.definition.label == '?123',
      ),
    );
    expect(controller.baseLayerName, 'symbols');

    update(() => obscure = false);
    await tester.pumpAndSettle();

    expect(controller.keymap, PasswordKeymap.defaultKeymap);
    expect(controller.baseLayerName, 'symbols');
    expect(tester.getSize(keyboard).height, closeTo(height, 1));
  });

  group('one-time codes', () {
    testWidgets('a numeric code in an autofill group gets the digit pad', (
      tester,
    ) async {
      await tester.pumpWidget(
        inputApp(
          body: const AutofillGroup(
            child: TextField(
              keyboardType: TextInputType.number,
              autofillHints: [AutofillHints.oneTimeCode],
            ),
          ),
        ),
      );
      await focusField(tester);
      expect(shownKeymap(tester), DigitPadKeymap.defaultKeymap);
    });

    testWidgets('a text code keeps the letters keymap', (tester) async {
      await tester.pumpWidget(
        inputApp(
          body: const TextField(autofillHints: [AutofillHints.oneTimeCode]),
        ),
      );
      await focusField(tester);
      expect(shownKeymap(tester), UsEnKeymap.defaultKeymap);
    });
  });

  testWidgets('email fields do not turn two spaces into a period', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'hi');
    await tester.pumpWidget(
      inputApp(
        textInputHandler: TextInputHandler(enableDoubleSpacePeriod: true),
        body: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
        ),
      ),
    );
    await focusField(tester);
    await press(tester, actionKey<SpaceAction>());
    await press(tester, actionKey<SpaceAction>());
    expect(controller.text, 'hi  ');
  });

  group('the Enter key', () {
    for (final action in [
      TextInputAction.search,
      TextInputAction.send,
      TextInputAction.done,
      TextInputAction.go,
      TextInputAction.next,
      TextInputAction.previous,
      TextInputAction.newline,
    ]) {
      testWidgets('${action.name} has a semantic label', (tester) async {
        await tester.pumpWidget(
          inputApp(body: TextField(textInputAction: action)),
        );
        await focusField(tester);
        final semantics = tester
            .widget<LayeredKeyboardKey>(actionKey<EnterAction>())
            .definition;
        expect(
          semantics.resolveSemanticLabel(isShifted: false, isCapsLocked: false),
          isNotEmpty,
        );
      });
    }

    testWidgets('a supplied action label wins over the icon', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              textInputAction: TextInputAction.search,
              textInputActionLabel: 'Go now',
            ),
          ),
        ),
      );
      expect(find.text('Go now'), findsOneWidget);
      expect(find.byIcon(KeyboardIcons.search), findsNothing);
    });
  });
}
