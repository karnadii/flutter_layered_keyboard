import 'dart:io';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/extensions/telex_stage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

LayeredKeyboardEvent charEvent(String value) => LayeredKeyboardEvent(
  type: LayeredKeyboardEventType.keyTap,
  binding: KeyBinding(action: KeyboardAction.character(value)),
  layerName: 'default',
  character: value,
);

void main() {
  test('the Telex file imports only the public libraries', () {
    final source = File('lib/extensions/telex_stage.dart').readAsStringSync();
    final layeredImports = RegExp(
      r"import\s+'package:flutter_layered_keyboard/([^']+)'",
    ).allMatches(source).map((match) => match.group(1)).toSet();
    expect(layeredImports, {'flutter_layered_keyboard.dart'});
    expect(source, isNot(contains('/src/')));
  });

  group('TelexStage', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;

    setUp(() {
      controller = TextEditingController();
      composer = InputComposer(stages: telexLanguage.createInputStages());
      target = TextEditingControllerTarget(controller);
    });

    tearDown(() {
      target.dispose();
      composer.dispose();
      controller.dispose();
    });

    void type(String text) {
      for (final value in text.split('')) {
        composer.applyEventToTarget(target, charEvent(value));
      }
    }

    test('aa becomes â', () {
      type('aa');
      expect(controller.text, 'â');
    });

    test('dd becomes đ', () {
      type('dd');
      expect(controller.text, 'đ');
    });

    test('s after a vowel puts an acute on it', () {
      type('as');
      expect(controller.text, 'á');
    });

    test('s accents the last vowel of the word', () {
      type('toans');
      expect(controller.text, 'toán');
    });

    test('plain letters type as themselves', () {
      type('hello');
      expect(controller.text, 'hello');
    });
  });

  test('the language carries the stage through attachTarget', () {
    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      controller.dispose();
    });

    keyboard.attachTarget(target, language: telexLanguage);
    keyboard.tapBinding(KeyBinding.character('a'));
    keyboard.tapBinding(KeyBinding.character('a'));
    expect(controller.text, 'â');
  });

  testWidgets('LayeredKeyboardInput types Telex with the language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboardInput(
          language: telexLanguage,
          child: Scaffold(
            body: TextField(controller: controller, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final aKey = find.descendant(
      of: find.byType(LayeredKeyboard),
      matching: find.text('a'),
    );
    expect(aKey, findsOneWidget);
    await tester.tap(aKey);
    await tester.pump();
    await tester.tap(aKey);
    await tester.pump();
    expect(controller.text, 'â');
    await tester.pump(const Duration(seconds: 1));
  });
}
