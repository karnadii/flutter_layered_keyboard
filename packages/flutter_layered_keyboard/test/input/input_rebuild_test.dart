import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../language/test_languages.dart';
import 'input_harness.dart';

/// A language stage that records its lifecycle.
final class _LifecycleStage extends InputStage {
  _LifecycleStage(this.id, this.log);

  final String id;
  final List<String> log;
  final List<TextTarget> finishedTargets = [];
  bool disposed = false;

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) => false;

  @override
  void finish(TextTarget target) {
    finishedTargets.add(target);
    log.add('finish:$id');
  }

  @override
  void reset() {}

  @override
  void dispose() {
    disposed = true;
    log.add('dispose:$id');
  }
}

/// A language that logs the stages it creates.
KeyboardLanguage _language(
  String id,
  List<String> log,
  List<_LifecycleStage> stages,
) => KeyboardLanguage(
  id: id,
  name: id,
  locales: [id],
  textKeymap: UsEnKeymap.standard,
  createInputStages: () {
    final stage = _LifecycleStage(id, log);
    stages.add(stage);
    return [stage];
  },
);

void main() {
  group('keymap changes', () {
    testWidgets('a resolver change rebuilds the keymap', (tester) async {
      final first = UsEnKeymap.standard;
      final second = UsEnKeymap.build(hasEmojiKey: true);

      await tester.pumpWidget(
        inputApp(
          language: frenchTestLanguage,
          resolveKeymap: (configuration, language) => first,
          body: const TextField(),
        ),
      );
      await focusField(tester);
      expect(shownKeymap(tester), first);

      await tester.pumpWidget(
        inputApp(
          language: frenchTestLanguage,
          resolveKeymap: (configuration, language) => second,
          body: const TextField(),
        ),
      );
      await tester.pumpAndSettle();

      expect(shownKeymap(tester), second);
    });

    testWidgets('a controller replacement gets the active keymap', (
      tester,
    ) async {
      final first = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      final second = LayeredKeyboardController(keymap: DigitPadKeymap.standard);
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      await tester.pumpWidget(
        inputApp(
          controller: first,
          language: frenchTestLanguage,
          body: const TextField(),
        ),
      );
      await focusField(tester);
      final expected = frenchTestLanguage.resolvedTextKeymap!;
      expect(first.keymap, expected);

      await tester.pumpWidget(
        inputApp(
          controller: second,
          language: frenchTestLanguage,
          body: const TextField(),
        ),
      );
      await tester.pumpAndSettle();

      expect(second.keymap, expected);
    });
  });

  group('composer changes', () {
    testWidgets('a widget-owned composer is finished, disposed and replaced', (
      tester,
    ) async {
      final log = <String>[];
      final stages = <_LifecycleStage>[];
      final language = _language('ko', log, stages);
      final hostComposer = InputComposer();
      addTearDown(hostComposer.dispose);

      await tester.pumpWidget(
        inputApp(language: language, body: const TextField()),
      );
      await focusField(tester);
      final target = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).textTarget.value;
      expect(target, isNotNull);
      expect(stages.map((stage) => stage.id), ['ko']);

      await tester.pumpWidget(
        inputApp(
          language: language,
          composer: hostComposer,
          body: const TextField(),
        ),
      );
      await tester.pumpAndSettle();

      final outgoing = stages.first;
      expect(outgoing.finishedTargets, isNotEmpty);
      expect(
        outgoing.finishedTargets.every((t) => identical(t, target)),
        isTrue,
      );
      expect(outgoing.disposed, isTrue);
      expect(log.indexOf('finish:ko'), lessThan(log.indexOf('dispose:ko')));
      expect(
        hostComposer.stages.whereType<_LifecycleStage>().map((s) => s.id),
        ['ko'],
      );
    });

    testWidgets('a host composer is finished but never disposed', (
      tester,
    ) async {
      final log = <String>[];
      final stages = <_LifecycleStage>[];
      final language = _language('ko', log, stages);
      final firstHostStage = _LifecycleStage('first host', []);
      final secondHostStage = _LifecycleStage('second host', []);
      final firstHost = InputComposer(stages: [firstHostStage]);
      final secondHost = InputComposer(stages: [secondHostStage]);
      addTearDown(firstHost.dispose);
      addTearDown(secondHost.dispose);

      await tester.pumpWidget(
        inputApp(
          language: language,
          composer: firstHost,
          body: const TextField(),
        ),
      );
      await focusField(tester);
      final target = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).textTarget.value;

      await tester.pumpWidget(
        inputApp(
          language: language,
          composer: secondHost,
          body: const TextField(),
        ),
      );
      await tester.pumpAndSettle();

      expect(firstHostStage.disposed, isFalse);
      final outgoing = stages.first;
      expect(
        outgoing.finishedTargets.every((t) => identical(t, target)),
        isTrue,
      );
      expect(outgoing.disposed, isTrue);
      expect(secondHost.stages.whereType<_LifecycleStage>().map((s) => s.id), [
        'second host',
        'ko',
      ]);
    });

    testWidgets('a language and composer change in the same rebuild', (
      tester,
    ) async {
      final log = <String>[];
      final koreanStages = <_LifecycleStage>[];
      final arabicStages = <_LifecycleStage>[];
      final korean = _language('ko', log, koreanStages);
      final arabic = _language('ar', log, arabicStages);
      final firstHostStage = _LifecycleStage('first host', []);
      final secondHostStage = _LifecycleStage('second host', []);
      final firstHost = InputComposer(stages: [firstHostStage]);
      final secondHost = InputComposer(stages: [secondHostStage]);
      addTearDown(firstHost.dispose);
      addTearDown(secondHost.dispose);

      await tester.pumpWidget(
        inputApp(
          language: korean,
          composer: firstHost,
          body: const TextField(),
        ),
      );
      await focusField(tester);
      final target = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).textTarget.value;

      await tester.pumpWidget(
        inputApp(
          language: arabic,
          composer: secondHost,
          body: const TextField(),
        ),
      );
      await tester.pumpAndSettle();

      final outgoing = koreanStages.first;
      expect(
        outgoing.finishedTargets.every((t) => identical(t, target)),
        isTrue,
      );
      expect(outgoing.disposed, isTrue);
      expect(secondHost.stages.whereType<_LifecycleStage>().map((s) => s.id), [
        'second host',
        'ar',
      ]);
    });

    testWidgets('unmounting clears language stages of a host composer', (
      tester,
    ) async {
      final log = <String>[];
      final stages = <_LifecycleStage>[];
      final language = _language('ko', log, stages);
      final hostStage = _LifecycleStage('host', []);
      final host = InputComposer(stages: [hostStage]);
      addTearDown(host.dispose);

      await tester.pumpWidget(
        inputApp(language: language, composer: host, body: const TextField()),
      );
      await focusField(tester);

      await tester.pumpWidget(const SizedBox());

      expect(
        hostStage.disposed,
        isFalse,
        reason: 'the host owns this composer',
      );
      expect(host.stages, [hostStage]);
      expect(stages.single.disposed, isTrue);
    });
  });
}
