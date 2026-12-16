import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/layers_example.dart';
import 'package:flutter_layered_keyboard_example/layers_keymap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('keymap', () {
    test('validates, with Code conditional on Numbers and Navigate', () {
      final keymap = LayersKeymap.keymap;
      expect(() => keymap.validate(), returnsNormally);
      expect(keymap.defaultLayerName, LayersLayerIds.letters);
      expect(keymap.layerNames, [
        LayersLayerIds.letters,
        LayersLayerIds.numbers,
        LayersLayerIds.navigate,
        LayersLayerIds.code,
      ]);
      expect(keymap.conditionalLayers, hasLength(1));
      expect(keymap.conditionalLayers.single.ifLayerNames, {
        LayersLayerIds.numbers,
        LayersLayerIds.navigate,
      });
      expect(
        keymap.conditionalLayers.single.thenLayerName,
        LayersLayerIds.code,
      );
    });

    test('toggling both switch layers brings Code in on top', () {
      final controller = LayeredKeyboardController(keymap: LayersKeymap.keymap);
      addTearDown(controller.dispose);

      expect(controller.activeLayerNames, [LayersLayerIds.letters]);

      controller.toggleLayer(LayersLayerIds.numbers);
      expect(controller.activeLayerNames, [
        LayersLayerIds.letters,
        LayersLayerIds.numbers,
      ]);

      controller.toggleLayer(LayersLayerIds.navigate);
      expect(controller.activeLayerNames, [
        LayersLayerIds.letters,
        LayersLayerIds.numbers,
        LayersLayerIds.navigate,
        LayersLayerIds.code,
      ]);

      controller.resetLayers();
      expect(controller.activeLayerNames, [LayersLayerIds.letters]);
    });
  });

  group('page', () {
    Future<void> pumpPage(WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: LayersExampleView())),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the stack, the steps and the letter rows', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(find.text('Layers, stacked'), findsOneWidget);
      expect(find.text('The layer stack, top first'), findsOneWidget);
      expect(find.text('Try it in steps'), findsOneWidget);
      expect(find.text('q'), findsOneWidget);
      expect(find.text('123'), findsOneWidget);
      expect(find.text('NAV'), findsOneWidget);
      // Neither switch layer is on yet, so Code stays away.
      expect(find.text('await'), findsNothing);
    });

    testWidgets('the steps switch layers, and both bring in Code', (
      tester,
    ) async {
      await pumpPage(tester);

      Future<void> tapStep(String key) async {
        final finder = find.byKey(ValueKey(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tapStep('layers-try-numbers');
      // The Numbers layer replaced the letters: bracket pairs are
      // here, the Q row is not. (The 123 toggle key stays put.)
      expect(find.text('q'), findsNothing);
      expect(find.text('()'), findsWidgets);

      await tapStep('layers-try-both');
      // The conditional Code layer is on top now.
      expect(find.text('await'), findsOneWidget);
      expect(find.text('if{}'), findsOneWidget);
      expect(
        find.text(
          'Numbers and Navigate are both on, so the conditional '
          'Code layer appeared on top.',
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const ValueKey('layers-try-both')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('layers-try-both')));
      await tester.pumpAndSettle();
      expect(find.text('await'), findsNothing, reason: 'back to letters');
      expect(find.text('q'), findsOneWidget);
    });
  });
}
