import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

void main() {
  testWidgets(
    'key down/up/tap updates only the affected key without ancestor rebuilds',
    (tester) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);

      var keyBuilderInvocations = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            feedback: KeyboardFeedback.none,
            behavior: const KeyboardBehavior(showPressPopups: false),
            keyBuilder: (context, details) {
              keyBuilderInvocations++;
              return details.child;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Each key listens to the shared notifier itself; there must be no
      // ancestor ValueListenableBuilder wrapping every key.
      expect(
        find.byWidgetPredicate(
          (w) => w is ValueListenableBuilder<Set<KeyBinding>>,
        ),
        findsNothing,
      );

      final qKey = UsEnKeymap.standard
          .layerFor('default')
          .bindings
          .values
          .firstWhere(
            (key) => key.action == const KeyboardAction.character('q'),
          );
      final aKey = UsEnKeymap.standard
          .layerFor('default')
          .bindings
          .values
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
      KeyboardRuntime.of(controller).pressBinding(qKey);
      await tester.pump();
      var after = decorations();
      expect(
        before.asMap().entries.where((e) => e.value != after[e.key]).length,
        1,
        reason: 'exactly one key (the pressed one) changes visual state',
      );
      expect(scope.pressedBindings!.value, contains(qKey));

      before = after;
      KeyboardRuntime.of(controller).releaseBinding(qKey);
      await tester.pump();
      after = decorations();
      expect(
        before.asMap().entries.where((e) => e.value != after[e.key]).length,
        1,
        reason: 'exactly one key (the released one) changes visual state',
      );
      expect(scope.pressedBindings!.value, isEmpty);

      before = after;
      KeyboardRuntime.of(controller).tapBinding(aKey);
      await tester.pump();
      after = decorations();
      expect(after, equals(before));
      expect(keyBuilderInvocations, invocationsBefore);
    },
  );
}
