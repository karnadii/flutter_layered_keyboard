import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  testWidgets(
    'key down/up/tap updates only the affected key without ancestor rebuilds',
    (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);

      var keyBuilderInvocations = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: LayeredKeyboard(
            controller: controller,
            theme: KeyboardThemes.gboardLight,
            feedback: KeyboardFeedback.none,
            showPressPopups: false,
            keyBuilder: (context, definition, child) {
              keyBuilderInvocations++;
              return child;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Each key listens to the shared notifier itself; there must be no
      // ancestor ValueListenableBuilder wrapping every key.
      expect(
        find.byWidgetPredicate(
          (w) => w is ValueListenableBuilder<Set<KeyDefinition>>,
        ),
        findsNothing,
      );

      final qKey = UsEnKeymap.defaultKeymap
          .layerFor('default')
          .rows
          .expand((row) => row)
          .firstWhere(
            (key) => key.action == const KeyboardAction.character('q'),
          );
      final aKey = UsEnKeymap.defaultKeymap
          .layerFor('default')
          .rows
          .expand((row) => row)
          .firstWhere(
            (key) => key.action == const KeyboardAction.character('a'),
          );

      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );

      final invocationsBefore = keyBuilderInvocations;
      List<BoxDecoration?> decorations() => tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .map((w) => w.decoration as BoxDecoration?)
          .toList();

      var before = decorations();
      controller.pressKey(qKey);
      await tester.pump();
      var after = decorations();
      expect(
        before.asMap().entries.where((e) => e.value != after[e.key]).length,
        1,
        reason: 'exactly one key (the pressed one) changes visual state',
      );
      expect(scope.pressedKeys!.value, contains(qKey));

      before = after;
      controller.releaseKey(qKey);
      await tester.pump();
      after = decorations();
      expect(
        before.asMap().entries.where((e) => e.value != after[e.key]).length,
        1,
        reason: 'exactly one key (the released one) changes visual state',
      );
      expect(scope.pressedKeys!.value, isEmpty);

      before = after;
      controller.tapKey(aKey);
      await tester.pump();
      after = decorations();
      expect(after, equals(before));
      expect(keyBuilderInvocations, invocationsBefore);
    },
  );
}
