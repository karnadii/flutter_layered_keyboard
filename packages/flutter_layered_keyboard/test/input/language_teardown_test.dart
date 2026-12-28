import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

/// A language stage that writes on [finish], as a committing composition does,
/// and records its lifecycle.
final class _WritingStage extends InputStage {
  _WritingStage(this.id, this.log, {this.text = '!'});

  final String id;
  final List<String> log;
  final String text;
  final List<TextTarget> finishedTargets = [];
  bool disposed = false;
  int handled = 0;

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    handled++;
    return false;
  }

  @override
  void finish(TextTarget target) {
    finishedTargets.add(target);
    log.add('finish:$id');
    target.commitText(text);
  }

  @override
  void reset() => log.add('reset:$id');

  @override
  void dispose() {
    disposed = true;
    log.add('dispose:$id');
  }
}

/// A language stage that composes typed letters into one composing range.
final class _ComposingStage extends InputStage {
  final List<LayeredKeyboardEvent> handled = [];
  bool disposed = false;

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is! CharacterAction) return false;
    handled.add(event);
    final value = target.value;
    final composing = value.composing;
    final current = composing.isValid && !composing.isCollapsed
        ? value.text.substring(composing.start, composing.end)
        : '';
    target.setComposing('$current${action.character}');
    return true;
  }

  @override
  void finish(TextTarget target) {
    if (target.value.composing.isValid) target.finishComposing();
  }

  @override
  void reset() {}

  @override
  void dispose() => disposed = true;
}

KeyboardLanguage _writingLanguage(
  String id,
  List<_WritingStage> stages,
  List<String> log, {
  String text = '!',
}) => KeyboardLanguage(
  id: id,
  name: id,
  locales: [id],
  textKeymap: UsEnKeymap.standard,
  createInputStages: () {
    final stage = _WritingStage(id, log, text: text);
    stages.add(stage);
    return [stage];
  },
);

KeyboardLanguage _composingLanguage(List<_ComposingStage> stages) =>
    KeyboardLanguage(
      id: 'ko',
      name: 'Korean',
      locales: ['ko'],
      textKeymap: UsEnKeymap.standard,
      createInputStages: () {
        final stage = _ComposingStage();
        stages.add(stage);
        return [stage];
      },
    );

/// A text field of its own, not built on [EditableText], that talks to the
/// text input from its state as third-party editors do.
class _OwnEditor extends StatefulWidget {
  const _OwnEditor({required this.editsAfterUnmount});

  /// Receives the value of every edit that arrives once unmounting began.
  final List<String> editsAfterUnmount;

  @override
  State<_OwnEditor> createState() => _OwnEditorState();
}

class _OwnEditorState extends State<_OwnEditor> with TextInputClient {
  TextInputConnection? _connection;

  @override
  TextEditingValue currentTextEditingValue = TextEditingValue.empty;

  void open() {
    _connection = TextInput.attach(this, const TextInputConfiguration())
      ..show()
      ..setEditingState(currentTextEditingValue);
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    if (!context.mounted) widget.editsAfterUnmount.add(value.text);
    currentTextEditingValue = value;
  }

  @override
  void dispose() {
    _connection?.close();
    super.dispose();
  }

  @override
  AutofillScope? get currentAutofillScope => null;
  @override
  void performAction(TextInputAction action) {}
  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}
  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}
  @override
  void showAutocorrectionPromptRect(int start, int end) {}
  @override
  void connectionClosed() {}

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 10);
}

void main() {
  group('language stage teardown', () {
    testWidgets('a focused field removed from the tree is not edited', (
      tester,
    ) async {
      final field = TextEditingController();
      addTearDown(field.dispose);
      final log = <String>[];
      final stages = <_WritingStage>[];

      await tester.pumpWidget(
        inputApp(
          language: _writingLanguage('ko', stages, log),
          body: TextField(controller: field),
        ),
      );
      await focusField(tester);
      expect(stages, hasLength(1));

      await tester.pumpWidget(const SizedBox());

      expect(tester.takeException(), isNull);
      expect(field.text, isEmpty, reason: 'a disposing field takes no edits');
      expect(stages.single.disposed, isTrue);
      expect(stages.single.finishedTargets, isEmpty);
    });

    testWidgets('a removed field that is not an EditableText is not edited', (
      tester,
    ) async {
      final edits = <String>[];
      final log = <String>[];
      final stages = <_WritingStage>[];

      await tester.pumpWidget(
        inputApp(
          language: _writingLanguage('ko', stages, log),
          body: _OwnEditor(editsAfterUnmount: edits),
        ),
      );
      tester.state<_OwnEditorState>(find.byType(_OwnEditor)).open();
      await tester.pumpAndSettle();
      expect(stages, hasLength(1));

      await tester.pumpWidget(const SizedBox());

      expect(tester.takeException(), isNull);
      expect(edits, isEmpty);
      expect(stages.single.disposed, isTrue);
    });

    testWidgets('an ordinary unfocus finishes on the field', (tester) async {
      final field = TextEditingController();
      addTearDown(field.dispose);
      final log = <String>[];
      final stages = <_WritingStage>[];

      await tester.pumpWidget(
        inputApp(
          language: _writingLanguage('ko', stages, log),
          body: TextField(controller: field),
        ),
      );
      await focusField(tester);
      final target = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).textTarget.value;
      expect(target, isNotNull);

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(field.text, '!');
      expect(stages.single.finishedTargets, [same(target)]);
      expect(stages.single.disposed, isTrue);
    });

    testWidgets('switching fields finishes on the outgoing field only', (
      tester,
    ) async {
      final first = TextEditingController();
      final second = TextEditingController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final firstLog = <String>[];
      final secondLog = <String>[];
      final firstStages = <_WritingStage>[];
      final secondStages = <_WritingStage>[];

      await tester.pumpWidget(
        inputApp(
          body: Column(
            children: [
              LayeredKeyboardInputOptions(
                language: _writingLanguage(
                  'fr',
                  firstStages,
                  firstLog,
                  text: 'F',
                ),
                child: TextField(key: const Key('a'), controller: first),
              ),
              LayeredKeyboardInputOptions(
                language: _writingLanguage(
                  'es',
                  secondStages,
                  secondLog,
                  text: 'S',
                ),
                child: TextField(key: const Key('b'), controller: second),
              ),
            ],
          ),
        ),
      );
      await focusField(tester, find.byKey(const Key('a')));
      expect(firstStages, hasLength(1));

      await focusField(tester, find.byKey(const Key('b')));

      expect(tester.takeException(), isNull);
      expect(first.text, 'F', reason: 'the outgoing field keeps the finish');
      expect(
        second.text,
        isEmpty,
        reason: 'the incoming field is never edited',
      );
      expect(firstStages.single.disposed, isTrue);
      expect(secondStages, hasLength(1));
    });

    testWidgets('a same-language refocus composes with fresh stages', (
      tester,
    ) async {
      final field = TextEditingController();
      addTearDown(field.dispose);
      final stages = <_ComposingStage>[];

      await tester.pumpWidget(
        inputApp(
          language: _composingLanguage(stages),
          body: TextField(controller: field),
        ),
      );
      await focusField(tester);
      await press(tester, charKey('a'));
      expect(field.text, 'a');
      expect(field.value.composing.isValid, isTrue);
      expect(stages, hasLength(1));

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      await focusField(tester);

      expect(
        stages,
        hasLength(2),
        reason: 'a new stage for the new connection',
      );
      expect(identical(stages.first, stages.last), isFalse);
      await press(tester, charKey('b'));
      expect(field.text, 'ab');
      expect(
        field.value.composing,
        const TextRange(start: 1, end: 2),
        reason: 'the fresh stage composes only the new letter',
      );
      expect(stages.first.handled, hasLength(1));
      expect(stages.last.handled, hasLength(1));
    });

    testWidgets('detach and attach within one frame keeps the field', (
      tester,
    ) async {
      final field = TextEditingController();
      addTearDown(field.dispose);
      final log = <String>[];
      final stages = <_WritingStage>[];
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        inputApp(
          language: _writingLanguage('ko', stages, log),
          body: TextField(
            controller: field,
            focusNode: focusNode,
            onSubmitted: (_) => focusNode.requestFocus(),
          ),
        ),
      );
      await focusField(tester);
      expect(stages, hasLength(1));

      // A submit restarts the connection: Flutter closes it and opens a new
      // one in the same frame.
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .performAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(field.text, '!', reason: 'the field was alive when it finished');
      expect(stages.first.disposed, isTrue);
      expect(stages, hasLength(2), reason: 'the new connection gets stages');
    });

    testWidgets('disposing the input while a field is focused', (tester) async {
      final field = TextEditingController();
      addTearDown(field.dispose);
      final log = <String>[];
      final stages = <_WritingStage>[];
      final fieldKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => LayeredKeyboardInput(
            language: _writingLanguage('ko', stages, log),
            child: child!,
          ),
          home: Scaffold(
            body: TextField(key: fieldKey, controller: field),
          ),
        ),
      );
      await focusField(tester);
      expect(stages, hasLength(1));

      // Keep the field alive under a GlobalKey while the input goes away.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(key: fieldKey, controller: field),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        field.text,
        isEmpty,
        reason: 'the input takes no edits as it goes',
      );
      expect(stages.single.disposed, isTrue);
      expect(stages.single.finishedTargets, isEmpty);
    });
  });
}
