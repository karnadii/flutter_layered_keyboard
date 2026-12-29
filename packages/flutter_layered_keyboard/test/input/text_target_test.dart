import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/input/text_input_client_target.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_text_target.dart';

/// Messages sent on the text input channel by a test.
List<String> platformCalls = [];

/// Attaches [client] as the current text input connection, so writes take the
/// same path as in an app.
TextInputConnection attachClient(
  FakeTextInputClient client,
  TextInputConfiguration configuration,
) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.textInput, (call) async {
    platformCalls.add(call.method);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.textInput, null),
  );
  final connection = TextInput.attach(client, configuration);
  addTearDown(connection.close);
  return connection;
}

/// A control that does nothing, so the platform control is not excluded.
class _DummyControl with TextInputControl {}

/// A field that keeps a value and records what the target sends it.
class FakeTextInputClient with TextInputClient, DeltaTextInputClient {
  FakeTextInputClient(this._value);

  TextEditingValue? _value;
  final List<TextEditingValue> updates = [];
  final List<List<TextEditingDelta>> deltaUpdates = [];
  TextInputAction? performedAction;

  @override
  TextEditingValue? get currentTextEditingValue => _value;

  @override
  AutofillScope? get currentAutofillScope => null;

  @override
  void updateEditingValue(TextEditingValue value) {
    updates.add(value);
    _value = value;
  }

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> deltas) {
    deltaUpdates.add(deltas);
    var value = _value ?? TextEditingValue.empty;
    for (final delta in deltas) {
      value = delta.apply(value);
    }
    _value = value;
  }

  @override
  void performAction(TextInputAction action) => performedAction = action;

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  @override
  void connectionClosed() {}

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}
}

TextEditingValue editing(
  String text, {
  int? start,
  int? end,
  TextRange composing = TextRange.empty,
}) => TextEditingValue(
  text: text,
  selection: start == null
      ? TextSelection.collapsed(offset: text.length)
      : TextSelection(baseOffset: start, extentOffset: end ?? start),
  composing: composing,
);

/// Runs the editing contract that both adapters share.
void targetContractTests({
  required TextTarget Function(TextEditingValue initial) create,
  required void Function(TextTarget target) dispose,
}) {
  group('shared contract', () {
    late TextTarget target;

    void start(TextEditingValue value) {
      target = create(value);
      addTearDown(() => dispose(target));
    }

    test('commit inserts at the cursor', () {
      start(editing('ac', start: 1));
      target.commitText('b');
      expect(target.value, editing('abc', start: 2));
    });

    test('commit replaces the selection', () {
      start(editing('hello', start: 1, end: 4));
      target.commitText('i');
      expect(target.value, editing('hio', start: 2));
    });

    test('commit replaces the composing range', () {
      start(editing('helo', composing: const TextRange(start: 1, end: 3)));
      target.commitText('ell');
      expect(target.value, editing('hello', start: 4));
      expect(target.value.composing, TextRange.empty);
    });

    test('setComposing marks the inserted text', () {
      start(editing('ac', start: 1));
      target.setComposing('b');
      expect(target.value.text, 'abc');
      expect(target.value.composing, const TextRange(start: 1, end: 2));
      expect(target.value.selection, const TextSelection.collapsed(offset: 2));
    });

    test('setComposing replaces the previous composing text', () {
      start(editing('a', start: 1));
      target.setComposing('b');
      target.setComposing('cd');
      expect(target.value.text, 'acd');
      expect(target.value.composing, const TextRange(start: 1, end: 3));
    });

    test('setComposing with empty text removes the composing text', () {
      start(
        editing('abc', start: 2, composing: const TextRange(start: 1, end: 2)),
      );
      target.setComposing('');
      expect(target.value.text, 'ac');
      expect(target.value.composing, TextRange.empty);
      expect(target.value.selection, const TextSelection.collapsed(offset: 1));
    });

    test('setComposing with empty text leaves text without composing', () {
      start(editing('abc', start: 1));
      target.setComposing('');
      expect(target.value, editing('abc', start: 1));
    });

    test('finishComposing keeps the text and selection', () {
      start(
        editing('ab', start: 2, composing: const TextRange(start: 1, end: 2)),
      );
      target.finishComposing();
      expect(target.value, editing('ab', start: 2));
    });

    test('deleteSurrounding counts grapheme clusters', () {
      // 'a', the emoji, 'e' with a combining accent, 'b'.
      start(editing('a\u{1F600}e\u0301b', start: 3));
      target.deleteSurrounding(1, 1);
      expect(target.value.text, 'ab');
      expect(target.value.selection, const TextSelection.collapsed(offset: 1));
    });

    test('deleteSurrounding deletes the selection too', () {
      start(editing('abcdef', start: 2, end: 4));
      target.deleteSurrounding(1, 1);
      expect(target.value.text, 'af');
      expect(target.value.selection, const TextSelection.collapsed(offset: 1));
    });

    test('deleteSurrounding clamps counts to the text', () {
      start(editing('ab', start: 1));
      target.deleteSurrounding(10, 10);
      expect(target.value.text, '');
      expect(target.value.selection, const TextSelection.collapsed(offset: 0));
    });

    test('deleteSurrounding clears composing it overlaps', () {
      start(
        editing(
          'abcde',
          start: 2,
          composing: const TextRange(start: 0, end: 2),
        ),
      );
      target.deleteSurrounding(1, 0);
      expect(target.value.text, 'acde');
      expect(target.value.composing, TextRange.empty);
    });

    test('replaceRange puts the cursor after the inserted text', () {
      start(editing('abcd', start: 4));
      target.replaceRange(const TextRange(start: 1, end: 3), 'XY');
      expect(target.value.text, 'aXYd');
      expect(target.value.selection, const TextSelection.collapsed(offset: 3));
    });

    test('replaceRange shifts composing after the edit', () {
      start(
        editing('abcd', start: 0, composing: const TextRange(start: 2, end: 4)),
      );
      target.replaceRange(const TextRange(start: 0, end: 1), 'XYZ');
      expect(target.value.text, 'XYZbcd');
      expect(target.value.composing, const TextRange(start: 4, end: 6));
    });

    test('replaceRange clears composing it overlaps', () {
      start(
        editing(
          'abcde',
          start: 0,
          composing: const TextRange(start: 2, end: 4),
        ),
      );
      target.replaceRange(const TextRange(start: 3, end: 5), 'X');
      expect(target.value.composing, TextRange.empty);
    });

    test('an invalid range collapses at its clamped start', () {
      start(editing('abcd', start: 0));
      target.replaceRange(const TextRange(start: 2, end: 1), 'X');
      expect(target.value.text, 'abXcd');
      expect(target.value.selection, const TextSelection.collapsed(offset: 3));
    });

    test('an invalid selection edits at the end', () {
      start(
        const TextEditingValue(
          text: 'abc',
          selection: TextSelection.collapsed(offset: -1),
        ),
      );
      target.commitText('d');
      expect(target.value.text, 'abcd');
      expect(target.value.selection, const TextSelection.collapsed(offset: 4));
    });

    test('an out of range selection is clamped', () {
      start(editing('abc', start: 10, end: 20));
      target.commitText('d');
      expect(target.value.text, 'abcd');
    });

    test('nested batches end with all edits applied', () {
      start(editing('', start: 0));
      target.batch(() {
        target.commitText('a');
        target.batch(() {
          target.commitText('b');
        });
        target.commitText('c');
      });
      expect(target.value.text, 'abc');
    });

    test('a throwing batch keeps the edits before the throw', () {
      start(editing('', start: 0));
      expect(
        () => target.batch(() {
          target.commitText('a');
          throw StateError('stop');
        }),
        throwsStateError,
      );
      expect(target.value.text, 'a');
    });
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TextEditingControllerTarget', () {
    targetContractTests(
      create: (initial) {
        final controller = TextEditingController.fromValue(initial);
        addTearDown(controller.dispose);
        return TextEditingControllerTarget(controller);
      },
      dispose: (target) => (target as TextEditingControllerTarget).dispose(),
    );

    late TextEditingController controller;

    TextEditingControllerTarget start({TextEditingValue? value}) {
      controller = TextEditingController.fromValue(
        value ?? TextEditingValue.empty,
      );
      addTearDown(controller.dispose);
      final target = TextEditingControllerTarget(controller);
      addTearDown(target.dispose);
      return target;
    }

    test('writes reach the controller', () {
      final target = start();
      target.commitText('hi');
      expect(controller.text, 'hi');
    });

    test('hints default to a plain text field', () {
      expect(start().hints, const TextTargetHints());
    });

    test('performAction reaches the callback', () {
      final actions = <TextInputAction>[];
      final target = TextEditingControllerTarget(
        TextEditingController(),
        onAction: actions.add,
      );
      addTearDown(target.dispose);
      target.performAction(TextInputAction.search);
      expect(actions, [TextInputAction.search]);
    });

    test('externalChanges reports outside edits only', () async {
      final target = start();
      final seen = <TextEditingValue>[];
      final done = Completer<void>();
      target.externalChanges.listen(seen.add, onDone: done.complete);

      target.commitText('mine');
      controller.text = 'theirs';
      await pumpEventQueue();

      expect(seen.map((value) => value.text), ['theirs']);

      target.dispose();
      await pumpEventQueue();
      expect(done.isCompleted, isTrue);
    });

    test('a batch notifies listeners once', () {
      final target = start();
      var notifications = 0;
      controller.addListener(() => notifications++);

      target.batch(() {
        target.commitText('a');
        target.commitText('b');
      });

      expect(notifications, 1);
      expect(controller.text, 'ab');
    });

    test('a disposed target is a no-op', () {
      final controller = TextEditingController(text: 'ab');
      addTearDown(controller.dispose);
      final actions = <TextInputAction>[];
      final target = TextEditingControllerTarget(
        controller,
        onAction: actions.add,
      );
      target.dispose();

      target.commitText('X');
      target.setComposing('Y');
      target.finishComposing();
      target.deleteSurrounding(1, 0);
      target.replaceRange(const TextRange(start: 0, end: 1), 'Z');
      target.performAction(TextInputAction.done);
      target.batch(() => target.commitText('q'));

      expect(controller.text, 'ab');
      expect(actions, isEmpty);
    });
  });

  group('TextInputClientTarget', () {
    targetContractTests(
      create: (initial) {
        final client = FakeTextInputClient(initial);
        attachClient(client, const TextInputConfiguration());
        return TextInputClientTarget.internal(
          client: client,
          configuration: const TextInputConfiguration(),
        );
      },
      dispose: (target) => (target as TextInputClientTarget).dispose(),
    );

    late FakeTextInputClient client;

    TextInputClientTarget start({
      TextEditingValue? value,
      TextInputConfiguration configuration = const TextInputConfiguration(),
    }) {
      client = FakeTextInputClient(value ?? TextEditingValue.empty);
      attachClient(client, configuration);
      final target = TextInputClientTarget.internal(
        client: client,
        configuration: configuration,
      );
      addTearDown(target.dispose);
      return target;
    }

    test('edits go to the client', () {
      final target = start();
      target.commitText('hi');
      expect(client.currentTextEditingValue?.text, 'hi');
      expect(client.updates, hasLength(1));
    });

    test('learning follows obscurity and the IME setting', () {
      expect(start().hints.isLearningAllowed, isTrue);
      expect(
        start(
          configuration: const TextInputConfiguration(
            enableIMEPersonalizedLearning: false,
          ),
        ).hints.isLearningAllowed,
        isFalse,
      );
      expect(
        start(
          configuration: const TextInputConfiguration(obscureText: true),
        ).hints.isLearningAllowed,
        isFalse,
      );
    });

    test('a write also updates the platform control', () async {
      final target = start();
      TextInput.setInputControl(_DummyControl());
      addTearDown(TextInput.restorePlatformInputControl);
      target.commitText('a');
      await pumpEventQueue();
      expect(platformCalls, contains('TextInput.setEditingState'));
    });

    test('value follows the client when it changes outside', () {
      final target = start(value: editing('ab', start: 2));
      client.updateEditingValue(editing('abc', start: 1));
      expect(target.value.text, 'abc');
      expect(target.value.selection, const TextSelection.collapsed(offset: 1));
    });

    test('a batch starts from the client value', () {
      final target = start(value: editing('ab', start: 2));
      client.updateEditingValue(editing('abc', start: 3));
      target.batch(() {
        target.commitText('X');
      });
      expect(client.currentTextEditingValue?.text, 'abcX');
    });

    test('a disposed target is a no-op', () {
      final target = start();
      target.dispose();

      target.commitText('X');
      target.setComposing('Y');
      target.finishComposing();
      target.deleteSurrounding(1, 0);
      target.replaceRange(const TextRange(start: 0, end: 1), 'Z');
      target.performAction(TextInputAction.done);
      target.batch(() => target.commitText('q'));

      expect(client.currentTextEditingValue?.text, isEmpty);
      expect(client.updates, isEmpty);
      expect(client.performedAction, isNull);
    });

    test('hints come from the configuration', () {
      final target = start(
        configuration: const TextInputConfiguration(
          inputType: TextInputType.number,
          obscureText: true,
        ),
      );
      expect(target.hints.inputType, TextInputType.number);
      expect(target.hints.isObscured, isTrue);
      expect(target.hints.isLearningAllowed, isFalse);
    });

    test('performAction goes to the client', () {
      final target = start();
      target.performAction(TextInputAction.done);
      expect(client.performedAction, TextInputAction.done);
    });

    test('a delta model client gets deltas', () {
      final target = start(
        value: editing('ab', start: 1),
        configuration: const TextInputConfiguration(enableDeltaModel: true),
      );
      target.commitText('X');
      expect(client.updates, isEmpty);
      expect(client.deltaUpdates, hasLength(1));
      expect(client.currentTextEditingValue?.text, 'aXb');
    });

    test('a batch updates the client once', () {
      final target = start();
      target.batch(() {
        target.commitText('a');
        target.commitText('b');
      });
      expect(client.updates, hasLength(1));
      expect(client.currentTextEditingValue?.text, 'ab');
    });

    test('externalChanges reports outside edits only', () async {
      final target = start();
      final seen = <TextEditingValue>[];
      final done = Completer<void>();
      target.externalChanges.listen(seen.add, onDone: done.complete);

      target.commitText('mine');
      target.updateExternalValue(target.value);
      target.updateExternalValue(editing('theirs'));
      await pumpEventQueue();

      expect(seen.map((value) => value.text), ['theirs']);

      target.dispose();
      await pumpEventQueue();
      expect(done.isCompleted, isTrue);
    });

    test('updateConfiguration changes the hints', () {
      final target = start();
      target.updateConfiguration(
        const TextInputConfiguration(obscureText: true),
      );
      expect(target.hints.isObscured, isTrue);
    });
  });

  group('FakeTextTarget', () {
    test('records calls and closes external changes', () async {
      final target = FakeTextTarget(value: editing('ab', start: 1));
      final seen = <String>[];
      final done = Completer<void>();
      target.externalChanges.listen(
        (value) => seen.add(value.text),
        onDone: done.complete,
      );

      target.batch(() {
        target.commitText('x');
        target.setComposing('y');
      });
      target.emitExternal(editing('z'));
      await pumpEventQueue();

      expect(target.calls, [
        'batch.start',
        'commitText(x)',
        'setComposing(y)',
        'batch.end',
      ]);
      expect(seen, ['z']);

      target.dispose();
      await pumpEventQueue();
      expect(done.isCompleted, isTrue);
    });
  });

  group('TextEditingControllerTarget focus', () {
    Future<void> pumpField(
      WidgetTester tester,
      TextEditingController controller,
      FocusNode focus,
    ) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => EditableText(
          controller: controller,
          focusNode: focus,
          keyboardType: TextInputType.none,
          style: const TextStyle(fontSize: 16),
          cursorColor: const Color(0xFF000000),
          backgroundCursorColor: const Color(0xFF000000),
        ),
      ),
    );

    testWidgets('an edit requests the focus node it was given', (tester) async {
      final controller = TextEditingController(text: 'ab')
        ..selection = const TextSelection.collapsed(offset: 1);
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await pumpField(tester, controller, focus);
      expect(focus.hasFocus, isFalse);

      final target = TextEditingControllerTarget(controller, focusNode: focus);
      addTearDown(target.dispose);
      target.commitText('x');
      await tester.pump();

      expect(focus.hasFocus, isTrue);
      expect(controller.value, editing('axb', start: 2));
    });

    testWidgets('an action requests the focus node it was given', (
      tester,
    ) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await pumpField(tester, controller, focus);

      TextInputAction? acted;
      final target = TextEditingControllerTarget(
        controller,
        focusNode: focus,
        onAction: (action) => acted = action,
      );
      addTearDown(target.dispose);
      target.performAction(TextInputAction.done);
      await tester.pump();

      expect(focus.hasFocus, isTrue);
      expect(acted, TextInputAction.done);
    });

    testWidgets('without a focus node an edit leaves focus alone', (
      tester,
    ) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await pumpField(tester, controller, focus);

      final target = TextEditingControllerTarget(controller);
      addTearDown(target.dispose);
      target.commitText('x');
      await tester.pump();

      expect(focus.hasFocus, isFalse);
      expect(controller.text, 'x');
    });

    test('batch does not write on exit when disposed mid-batch', () {
      final target = _DisposableBatchTarget();
      target.batch(() {
        target.commitText('a');
        target.dispose();
      });
      expect(target.writeCount, 0);
    });
  });
}

final class _DisposableBatchTarget with TextTarget {
  TextEditingValue _value = TextEditingValue.empty;
  bool _disposed = false;
  int writeCount = 0;

  @override
  bool get isDisposed => _disposed;

  @override
  TextTargetHints get hints => const TextTargetHints();

  @override
  Stream<TextEditingValue> get externalChanges => const Stream.empty();

  @override
  TextEditingValue readValue() => _value;

  @override
  void writeValue(TextEditingValue value) {
    writeCount++;
    _value = value;
  }

  @override
  void performAction(TextInputAction action) {}

  void dispose() => _disposed = true;
}
