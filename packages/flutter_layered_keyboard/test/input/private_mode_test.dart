import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

void main() {
  group('the switch', () {
    test('isPrivate is the user switch or the field wish', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.isPrivate, isFalse);
      expect(controller.isPrivateModeOn, isFalse);
      expect(controller.isFieldPrivate, isFalse);

      controller.isPrivateModeOn = true;
      expect(controller.isPrivate, isTrue);
      expect(controller.isPrivateModeOn, isTrue);
      expect(notifications, 1);

      // The same value again is no change, and hears nothing.
      controller.isPrivateModeOn = true;
      KeyboardRuntime.of(controller).isFieldPrivate = false;
      expect(notifications, 1);

      // The field's part changes too, even while the switch keeps
      // isPrivate true, so listeners that show it hear it.
      KeyboardRuntime.of(controller).isFieldPrivate = true;
      expect(controller.isPrivate, isTrue);
      expect(notifications, 2);

      controller.isPrivateModeOn = false;
      expect(controller.isPrivate, isTrue);
      expect(notifications, 3);

      KeyboardRuntime.of(controller).isFieldPrivate = false;
      expect(controller.isPrivate, isFalse);
      expect(notifications, 4);
    });
  });

  group('a field', () {
    LayeredKeyboardController keyboardControllerOf(WidgetTester tester) =>
        LayeredKeyboardInput.of(
          tester.element(find.byType(TextField).first),
        ).controller;

    testWidgets('with private options is private, and clears on unfocus', (
      tester,
    ) async {
      await tester.pumpWidget(
        inputApp(
          body: const LayeredKeyboardInputOptions(
            isPrivate: true,
            child: TextField(),
          ),
        ),
      );
      final controller = keyboardControllerOf(tester);
      expect(controller.isPrivate, isFalse);

      await focusField(tester);
      expect(controller.isPrivateModeOn, isFalse);
      expect(controller.isFieldPrivate, isTrue);
      expect(controller.isPrivate, isTrue);

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(controller.isFieldPrivate, isFalse);
      expect(controller.isPrivate, isFalse);
    });

    testWidgets('an obscured field is private', (tester) async {
      await tester.pumpWidget(
        inputApp(body: const TextField(obscureText: true)),
      );
      await focusField(tester);

      final controller = keyboardControllerOf(tester);
      expect(controller.isPrivateModeOn, isFalse);
      expect(controller.isPrivate, isTrue);
    });

    testWidgets('a field that forbids learning is private', (tester) async {
      await tester.pumpWidget(
        inputApp(body: const TextField(enableIMEPersonalizedLearning: false)),
      );
      await focusField(tester);

      expect(keyboardControllerOf(tester).isPrivate, isTrue);
    });

    testWidgets('a shown password stays private', (tester) async {
      var obscure = true;
      late StateSetter update;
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
      final controller = keyboardControllerOf(tester);
      expect(controller.isPrivate, isTrue);

      update(() => obscure = false);
      await tester.pumpAndSettle();

      expect(controller.isPrivate, isTrue);
    });

    testWidgets('moving between fields follows the focused field', (
      tester,
    ) async {
      await tester.pumpWidget(
        inputApp(
          body: const Column(
            children: [
              LayeredKeyboardInputOptions(
                isPrivate: true,
                child: TextField(key: Key('private')),
              ),
              TextField(key: Key('plain')),
            ],
          ),
        ),
      );
      final controller = keyboardControllerOf(tester);

      await focusField(tester, find.byKey(const Key('private')));
      expect(controller.isPrivate, isTrue);

      await focusField(tester, find.byKey(const Key('plain')));
      expect(controller.isPrivate, isFalse);

      await focusField(tester, find.byKey(const Key('private')));
      expect(controller.isPrivate, isTrue);
    });

    testWidgets('options that change follow the field', (tester) async {
      var isPrivate = false;
      late StateSetter update;
      await tester.pumpWidget(
        inputApp(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return LayeredKeyboardInputOptions(
                isPrivate: isPrivate,
                child: const TextField(),
              );
            },
          ),
        ),
      );
      await focusField(tester);
      final controller = keyboardControllerOf(tester);
      expect(controller.isPrivate, isFalse);

      update(() => isPrivate = true);
      await tester.pumpAndSettle();
      expect(controller.isPrivate, isTrue);

      update(() => isPrivate = false);
      await tester.pumpAndSettle();
      expect(controller.isPrivate, isFalse);
    });
  });

  testWidgets('removing the keyboard clears the wish of its field', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);

    // The listener stays when the keyboard goes, as a settings page could.
    Widget app({required bool hasKeyboard}) => MaterialApp(
      home: Column(
        children: [
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Text('private: ${controller.isPrivate}'),
          ),
          if (hasKeyboard)
            Expanded(
              child: LayeredKeyboardInput(
                controller: controller,
                child: const Scaffold(
                  body: TextField(autofocus: true, obscureText: true),
                ),
              ),
            ),
        ],
      ),
    );

    await tester.pumpWidget(app(hasKeyboard: true));
    await tester.pumpAndSettle();
    expect(find.text('private: true'), findsOneWidget);

    await tester.pumpWidget(app(hasKeyboard: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('private: false'), findsOneWidget);
  });
}
