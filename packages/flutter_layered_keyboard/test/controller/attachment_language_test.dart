import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// A host stage that consumes nothing and records its lifecycle.
final class _TrackingStage extends InputStage {
  _TrackingStage({this.onDispose});

  final void Function(_TrackingStage stage)? onDispose;
  final List<TextTarget> finished = [];
  int disposed = 0;
  int handled = 0;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    handled++;
    return false;
  }

  @override
  void finish(TextTarget target) => finished.add(target);

  @override
  void reset() {}

  @override
  void dispose() {
    disposed++;
    onDispose?.call(this);
  }
}

/// A language stage that appends typed characters to the composing range,
/// standing in for a script composer.
final class _ComposingStage extends InputStage {
  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is! CharacterAction) return false;
    final character = event.character ?? action.character;
    final composing = target.value.composing;
    final current = composing.isValid && !composing.isCollapsed
        ? target.value.text.substring(composing.start, composing.end)
        : '';
    target.setComposing('$current$character');
    return true;
  }

  @override
  void finish(TextTarget target) => target.finishComposing();

  @override
  void reset() {}

  @override
  void dispose() {}
}

void main() {
  late LayeredKeyboardController keyboard;
  late TextEditingController controller;
  late TextEditingControllerTarget target;
  late InputComposer hostComposer;
  late _TrackingStage hostStage;

  setUp(() {
    keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    controller = TextEditingController();
    target = TextEditingControllerTarget(controller);
    hostStage = _TrackingStage();
    hostComposer = InputComposer(stages: [hostStage]);
  });

  tearDown(() {
    keyboard.dispose();
    target.dispose();
    hostComposer.dispose();
    controller.dispose();
  });

  final english = KeyboardLanguage.usEnglish;
  final korean = KeyboardLanguage(
    id: 'ko',
    name: 'Korean',
    createInputStages: () => [_ComposingStage()],
  );

  test('setLanguage finishes composition and swaps language stages', () {
    final attachment = keyboard.attachTarget(
      target,
      composer: hostComposer,
      language: korean,
    );
    for (final jamo in 'ㅎㅏ'.split('')) {
      keyboard.tapBinding(KeyBinding.character(jamo));
    }
    expect(controller.text, 'ㅎㅏ');
    expect(controller.value.composing, const TextRange(start: 0, end: 2));

    attachment.setLanguage(english);

    expect(controller.text, 'ㅎㅏ');
    expect(controller.value.composing.isValid, isFalse);
    expect(hostComposer.stages, [hostStage]);

    keyboard.tapBinding(KeyBinding.character('a'));

    expect(controller.text, 'ㅎㅏa');
    expect(controller.value.composing.isValid, isFalse);
  });

  test('setLanguage with the same language is a no-op', () {
    var created = 0;
    final disposed = <_TrackingStage>[];
    final language = KeyboardLanguage(
      id: 'test',
      name: 'Test',
      createInputStages: () {
        created++;
        return [_TrackingStage(onDispose: disposed.add)];
      },
    );

    final attachment = keyboard.attachTarget(
      target,
      composer: hostComposer,
      language: language,
    );
    expect(created, 1);

    attachment.setLanguage(language);

    expect(created, 1);
    expect(disposed, isEmpty);
    expect(hostComposer.stages, hasLength(2));
    expect(hostComposer.stages.first, same(hostStage));

    attachment.setLanguage(english);

    expect(disposed, hasLength(1));
    expect(hostComposer.stages, [hostStage]);
  });

  test('setLanguage after detach does nothing', () {
    var created = 0;
    final language = KeyboardLanguage(
      id: 'test',
      name: 'Test',
      createInputStages: () {
        created++;
        return [_TrackingStage()];
      },
    );
    final attachment = keyboard.attachTarget(
      target,
      composer: hostComposer,
      language: language,
    );
    attachment.detach();

    attachment.setLanguage(language);

    expect(created, 1);
  });
}
