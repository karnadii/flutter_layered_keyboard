// A paste lands after the word that a language stage is composing, and keeps it.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the typed word in the composing range, exactly as TelexStage,
/// PinyinStage, RomajiStage and HangulStage do.
final class _WordStage extends InputStage {
  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is! CharacterAction) {
      target.finishComposing();
      return false;
    }
    final value = target.value;
    final composing = value.composing;
    final word = composing.isValid
        ? value.text.substring(composing.start, composing.end)
        : '';
    target.setComposing('$word${event.character ?? action.character}');
    return true;
  }

  @override
  void finish(TextTarget target) => target.finishComposing();

  @override
  void reset() {}

  @override
  void dispose() {}
}

Keymap _keymap() => Keymap(
  name: 'repro',
  layers: [
    KeyboardLayer.rows('letters', const [
      [
        KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        KeyBinding(action: KeyboardAction.character('b'), label: 'b'),
        KeyBinding(action: KeyboardAction.paste(), label: 'Paste'),
      ],
    ]),
  ],
);

final KeyboardLanguage _language = KeyboardLanguage(
  id: 'xx',
  name: 'Composing language',
  textKeymap: _keymap(),
  createInputStages: () => [_WordStage()],
);

void _mockClipboard(WidgetTester tester, String text) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') {
      return <String, Object?>{'text': text};
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(
    find.byWidgetPredicate(
      (w) => w is LayeredKeyboardKey && w.binding.label == label,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('LayeredKeyboardInput: paste keeps the word being composed', (
    tester,
  ) async {
    _mockClipboard(tester, 'X');
    final field = TextEditingController();
    addTearDown(field.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            LayeredKeyboardInput(language: _language, child: child!),
        home: Scaffold(body: TextField(controller: field)),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    await _tap(tester, 'a');
    await _tap(tester, 'b');
    expect(field.text, 'ab');
    expect(field.value.composing, const TextRange(start: 0, end: 2));

    await _tap(tester, 'Paste');
    expect(field.text, 'abX');
  });

  testWidgets('attachTarget: paste keeps the word being composed', (
    tester,
  ) async {
    _mockClipboard(tester, 'X');
    final field = TextEditingController();
    final target = TextEditingControllerTarget(field);
    final keyboard = LayeredKeyboardController(keymap: _keymap());
    addTearDown(field.dispose);
    addTearDown(target.dispose);
    addTearDown(keyboard.dispose);
    keyboard.attachTarget(target, language: _language);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: LayeredKeyboard(controller: keyboard),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'a');
    await _tap(tester, 'b');
    await _tap(tester, 'Paste');
    expect(field.text, 'abX');
  });

  testWidgets('a word begun while the clipboard is read stays too', (
    tester,
  ) async {
    final read = Completer<Map<String, Object?>>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? await read.future : null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final field = TextEditingController();
    final target = TextEditingControllerTarget(field);
    final keyboard = LayeredKeyboardController(keymap: _keymap());
    addTearDown(field.dispose);
    addTearDown(target.dispose);
    addTearDown(keyboard.dispose);
    keyboard
      ..attachTarget(target, language: _language)
      ..tapBinding(KeyBinding.character('a'))
      ..tapAction(const KeyboardAction.paste())
      ..tapBinding(KeyBinding.character('b'));
    read.complete({'text': 'X'});
    await tester.pumpAndSettle();
    expect(field.text, 'abX');
  });

  test('a cursor movement and finish end the word, undo leaves the field', () {
    final field = TextEditingController();
    final target = TextEditingControllerTarget(field);
    final composer = InputComposer(stages: [_WordStage()]);
    addTearDown(field.dispose);
    addTearDown(target.dispose);
    addTearDown(composer.dispose);
    void press(KeyBinding key) => composer.applyEventToTarget(
      target,
      LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        binding: key,
        layerName: 'letters',
      ),
    );

    press(KeyBinding.character('a'));
    expect(field.value.composing, const TextRange(start: 0, end: 1));
    press(const KeyBinding(action: KeyboardAction.arrowLeft()));
    expect(field.value.composing, TextRange.empty);
    press(KeyBinding.character('b'));
    expect(field.text, 'ba');

    composer.finish(target);
    expect(field.value.composing, TextRange.empty);
    target.commitText('!');
    expect(field.text, 'b!a');

    press(KeyBinding.character('c'));
    final before = field.value;
    press(const KeyBinding(action: KeyboardAction.undo()));
    expect(field.value, before);
  });
}
