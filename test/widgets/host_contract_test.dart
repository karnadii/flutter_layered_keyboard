import 'package:flutter/semantics.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// The events a host app can rely on, and the per-key options that change them.
void main() {
  KeyDefinition keyWithAlternates({bool primaryOnStillRelease = false}) =>
      KeyDefinition(
        action: const KeyboardAction.custom('integral'),
        label: 'int',
        releaseWithoutMovingTypesKey: primaryOnStillRelease,
        alternates: const [
          KeyAlternate(action: KeyboardAction.custom('sum'), label: 'sum'),
          KeyAlternate(action: KeyboardAction.custom('prod'), label: 'prod'),
        ],
      );

  String describe(LayeredKeyboardEvent event) {
    final action = event.effectiveAction;
    final id = action is CustomAction ? ' ${action.id}' : '';
    return '${event.type.name}$id';
  }

  List<String> log(KeyboardHarness harness) =>
      harness.events.map(describe).toList();

  Future<TestGesture> hold(WidgetTester tester, String label) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(label)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    return gesture;
  }

  Future<void> release(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('a tap is down, tap, up', (tester) async {
    final harness = await pumpRows(tester, [
      [keyWithAlternates()],
    ]);

    await tester.tap(find.text('int'));
    await tester.pumpAndSettle();

    expect(log(harness), [
      'keyDown integral',
      'keyTap integral',
      'keyUp integral',
    ]);
  });

  testWidgets('a long press without alternates reports longPress', (
    tester,
  ) async {
    final harness = await pumpRows(tester, const [
      [KeyDefinition(action: KeyboardAction.custom('pi'), label: 'pi')],
    ]);

    await release(tester, await hold(tester, 'pi'));

    expect(log(harness), ['keyDown pi', 'keyLongPress pi', 'keyUp pi']);
  });

  testWidgets('releasing on a still long press picks the first alternate', (
    tester,
  ) async {
    final harness = await pumpRows(tester, [
      [keyWithAlternates()],
    ]);

    await release(tester, await hold(tester, 'int'));

    expect(log(harness), ['keyDown integral', 'keyTap sum', 'keyUp integral']);
  });

  testWidgets('a key can keep its own action for a still release', (
    tester,
  ) async {
    final harness = await pumpRows(tester, [
      [keyWithAlternates(primaryOnStillRelease: true)],
    ]);

    await release(tester, await hold(tester, 'int'));

    expect(log(harness), [
      'keyDown integral',
      'keyTap integral',
      'keyUp integral',
    ]);
  });

  testWidgets('sliding still picks an alternate on such a key', (tester) async {
    final harness = await pumpRows(tester, [
      [keyWithAlternates(primaryOnStillRelease: true)],
    ]);

    final gesture = await hold(tester, 'int');
    await gesture.moveTo(
      tester.getCenter(find.byKey(LayeredKeyboardWidgetKeys.alternateCell(1))),
    );
    await release(tester, gesture);

    expect(log(harness), ['keyDown integral', 'keyTap prod', 'keyUp integral']);
  });

  testWidgets('screen readers can tap and long press', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await pumpRows(tester, const [
      [
        KeyDefinition(
          action: KeyboardAction.custom('pi'),
          label: 'pi',
          semanticLabel: 'Pi',
        ),
      ],
    ]);
    final node = tester.getSemantics(find.bySemanticsLabel('Pi'));

    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(log(harness), contains('keyTap pi'));

    harness.events.clear();
    node.owner!.performAction(node.id, SemanticsAction.longPress);
    await tester.pumpAndSettle();
    expect(log(harness), contains('keyLongPress pi'));
    semantics.dispose();
  });

  testWidgets('showPressPopup overrides which keys preview', (tester) async {
    await pumpRows(tester, const [
      [
        KeyDefinition(
          action: KeyboardAction.character('a'),
          label: 'a',
          showPressPopup: false,
        ),
        KeyDefinition(
          action: KeyboardAction.custom('pi'),
          label: 'pi',
          showPressPopup: true,
        ),
      ],
    ]);
    final popup = find.byKey(LayeredKeyboardWidgetKeys.pressPopup);

    var gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(popup, findsNothing);
    await release(tester, gesture);

    gesture = await tester.startGesture(tester.getCenter(find.text('pi')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(popup, findsOneWidget);
    await release(tester, gesture);
  });

  for (final enabled in [null, false]) {
    testWidgets('backspace word swipe: ${enabled ?? 'default'}', (
      tester,
    ) async {
      final harness = await pumpRows(tester, [
        [
          KeyDefinition.char('a'),
          KeyDefinition.char('b'),
          KeyDefinition(
            action: const KeyboardAction.backspace(),
            label: 'del',
            enableBackspaceWordSwipe: enabled ?? true,
          ),
        ],
      ]);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('del')),
      );
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(-30, 0));
        await tester.pump();
      }
      await release(tester, gesture);

      final deletedWords = harness.events.any(
        (event) => event.effectiveAction == const KeyboardAction.deleteWord(),
      );
      expect(deletedWords, enabled ?? true);
    });
  }
}
