import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

/// An editor of the host's own, with a history and a place for pictures, that
/// extends nothing of the package but [TextTarget].
final class _EditorTarget with TextTarget {
  final List<TextEditingValue> _past = [];
  final List<TextEditingValue> _future = [];
  final List<String> pictures = [];
  TextEditingValue _value = TextEditingValue.empty;

  @override
  bool get isDisposed => false;

  @override
  TextTargetHints get hints => const TextTargetHints();

  @override
  TextEditingValue readValue() => _value;

  @override
  void writeValue(TextEditingValue value) {
    _past.add(_value);
    _future.clear();
    _value = value;
  }

  @override
  bool undo() {
    if (_past.isNotEmpty) {
      _future.add(_value);
      _value = _past.removeLast();
    }
    return true;
  }

  @override
  bool redo() {
    if (_future.isNotEmpty) {
      _past.add(_value);
      _value = _future.removeLast();
    }
    return true;
  }

  @override
  bool insertContent(KeyboardInsertedContent content) {
    pictures.add(content.uri);
    return true;
  }
}

void main() {
  group('a target of the host', () {
    late LayeredKeyboardController controller;
    late _EditorTarget target;

    setUp(() {
      target = _EditorTarget();
      controller = LayeredKeyboardController(keymap: UsEnKeymap.standard)
        ..attachTarget(target);
      addTearDown(controller.dispose);
    });

    void tap(KeyboardAction action) =>
        KeyboardRuntime.of(controller).tapBinding(KeyBinding(action: action));

    test('gets cursor movement and select all without a type check', () {
      tap(const KeyboardAction.character('a'));
      tap(const KeyboardAction.character('a'));
      tap(const KeyboardAction.arrowLeft());
      expect(target.value.selection.baseOffset, 1);
      tap(const KeyboardAction.home());
      expect(target.value.selection.baseOffset, 0);
      tap(const KeyboardAction.end());
      expect(target.value.selection.baseOffset, 2);
      tap(const KeyboardAction.selectAll());
      expect(
        target.value.selection,
        const TextSelection(baseOffset: 0, extentOffset: 2),
      );
    });

    test('gets undo and redo', () {
      tap(const KeyboardAction.character('a'));
      tap(const KeyboardAction.character('a'));
      expect(target.value.text, 'aa');
      tap(const KeyboardAction.undo());
      expect(target.value.text, 'a');
      tap(const KeyboardAction.redo());
      expect(target.value.text, 'aa');
    });
  });

  group('the focused field', () {
    late TextEditingController text;

    TextTarget targetOf(WidgetTester tester) => LayeredKeyboardInput.of(
      tester.element(find.byType(TextField)),
    ).textTarget.value!;

    Future<void> pump(
      WidgetTester tester, {
      ContentInsertionConfiguration? pictures,
    }) async {
      text = TextEditingController();
      addTearDown(text.dispose);
      await tester.pumpWidget(
        inputApp(
          body: TextField(
            controller: text,
            contentInsertionConfiguration: pictures,
          ),
        ),
      );
      await focusField(tester);
    }

    testWidgets('undoes and redoes through its target', (tester) async {
      await pump(tester);
      final target = targetOf(tester)..commitText('hi');
      await tester.pump(const Duration(seconds: 1));

      expect(target.undo(), isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(text.text, isEmpty);
      expect(target.redo(), isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(text.text, 'hi');

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(target.undo(), isFalse);
      expect(target.redo(), isFalse);
    });

    testWidgets('takes a picture only when it says it does', (tester) async {
      const gif = KeyboardInsertedContent(
        mimeType: 'image/gif',
        uri: 'content://a',
      );
      await pump(tester);
      expect(targetOf(tester).insertContent(gif), isFalse);

      final taken = <KeyboardInsertedContent>[];
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        pictures: ContentInsertionConfiguration(
          allowedMimeTypes: const ['image/gif'],
          onContentInserted: taken.add,
        ),
      );
      expect(targetOf(tester).insertContent(gif), isTrue);
      expect(taken, [gif]);
      expect(
        targetOf(tester).insertContent(
          const KeyboardInsertedContent(
            mimeType: 'image/png',
            uri: 'content://b',
          ),
        ),
        isFalse,
      );
      expect(taken, hasLength(1));
    });
  });
}
