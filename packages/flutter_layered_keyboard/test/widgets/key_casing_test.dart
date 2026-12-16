import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/alternate_popup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'keyboard_harness.dart';

void main() {
  const decomposed = KeyBinding(
    action: KeyboardAction.character('e\u0301'),
    label: 'e\u0301',
  );
  const explicitShifted = KeyBinding(
    action: KeyboardAction.character('a'),
    label: 'a',
    shiftedAction: KeyboardAction.character('x'),
    shiftedLabel: 'x',
  );
  const unlabelledShifted = KeyBinding(
    action: KeyboardAction.character('a'),
    label: 'a',
    shiftedAction: KeyboardAction.character('x'),
  );
  const shift = KeyBinding(action: KeyboardAction.shift(), label: '⇧');

  Future<KeyboardHarness> pumpKeys(
    WidgetTester tester,
    List<KeyBinding> keys,
  ) => pumpRows(tester, [
    [...keys, shift],
  ]);

  Finder keyText(String text) => find.descendant(
    of: find.byType(LayeredKeyboardKey),
    matching: find.text(text),
  );

  group('key label casing', () {
    testWidgets('a decomposed letter shows one upper-cased grapheme', (
      tester,
    ) async {
      final harness = await pumpKeys(tester, [decomposed]);

      harness.controller.setShift(true);
      await tester.pumpAndSettle();

      expect(keyText('E\u0301'), findsOneWidget);
      expect(keyText('e\u0301'), findsNothing);
    });

    testWidgets('explicit shifted text stays verbatim', (tester) async {
      final harness = await pumpKeys(tester, [explicitShifted]);

      harness.controller.setShift(true);
      await tester.pumpAndSettle();

      expect(keyText('x'), findsOneWidget);
      expect(keyText('X'), findsNothing);
    });
  });

  group('shifted character without a shifted label', () {
    testWidgets('the key shows what Shift types', (tester) async {
      final harness = await pumpKeys(tester, [unlabelledShifted]);

      harness.controller.setShift(true);
      await tester.pumpAndSettle();

      expect(keyText('x'), findsOneWidget);
      expect(keyText('A'), findsNothing);
    });
  });

  group('press preview casing', () {
    Finder inPopup(String text) => find.descendant(
      of: find.byKey(LayeredKeyboardWidgetKeys.pressPopup),
      matching: find.text(text),
    );

    Future<KeyboardHarness> pumpPreviewKeys(
      WidgetTester tester,
      List<KeyBinding> keys,
    ) => pumpRows(
      tester,
      [
        [...keys, shift],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        legendLayout: const KeyLegendLayout.stacked(),
      ),
    );

    testWidgets('a decomposed letter previews one upper-cased grapheme', (
      tester,
    ) async {
      final harness = await pumpPreviewKeys(tester, [decomposed]);
      KeyboardRuntime.of(harness.controller).tapBinding(shift);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(LayeredKeyboardKey).first),
      );
      await tester.pump();
      expect(inPopup('E\u0301'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('explicit shifted text previews verbatim', (tester) async {
      final harness = await pumpPreviewKeys(tester, [explicitShifted]);
      KeyboardRuntime.of(harness.controller).tapBinding(shift);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(LayeredKeyboardKey).first),
      );
      await tester.pump();
      expect(inPopup('x'), findsOneWidget);
      expect(inPopup('X'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('alternates popup casing', () {
    Widget popup(List<KeyAlternate> alternates) => MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            AlternatePopup(
              alternates: alternates,
              highlightedIndex: 0,
              theme: KeyboardTheme.materialLight,
              keyGlobalOffset: const Offset(100, 300),
              keySize: const Size(40, 50),
              isUpperCase: true,
            ),
          ],
        ),
      ),
    );

    testWidgets('a decomposed letter shows one upper-cased grapheme', (
      tester,
    ) async {
      await tester.pumpWidget(popup([KeyAlternate.character('e\u0301')]));
      await tester.pumpAndSettle();

      expect(find.text('E\u0301'), findsOneWidget);
      expect(find.text('e\u0301'), findsNothing);
    });

    testWidgets('text of several graphemes keeps its casing', (tester) async {
      await tester.pumpWidget(popup([KeyAlternate.character('.com')]));
      await tester.pumpAndSettle();

      expect(find.text('.com'), findsOneWidget);
      expect(find.text('.COM'), findsNothing);
    });
  });
}
