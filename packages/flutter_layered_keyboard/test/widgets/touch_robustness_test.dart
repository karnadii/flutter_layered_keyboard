import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/key_popup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _q = KeyBinding(action: KeyboardAction.character('q'), label: 'q');
const _fn = KeyBinding(
  action: KeyboardAction.layerMomentary('short'),
  label: 'fn',
);

/// A two-row layer, and a one-row layer that drops the row holding `a`.
final _shrinkingKeymap = KeyboardKeymap(
  name: 'shrinking',
  defaultLayerName: 'tall',
  layers: {
    'tall': KeyboardLayer.rows('tall', [
      [_fn],
      [_a],
    ]),
    'short': KeyboardLayer.rows('short', [
      [_fn],
    ]),
  },
);

void main() {
  testWidgets('a held key is released when its row disappears', (tester) async {
    final harness = await pumpKeymap(tester, _shrinkingKeymap);
    final held = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 50));

    harness.controller.switchLayer('short');
    await tester.pumpAndSettle();

    final releases = harness.events.where(
      (event) =>
          event.type == LayeredKeyboardEventType.keyUp && event.key == _a,
    );
    expect(
      releases,
      isEmpty,
      reason: 'a removed key keeps its press until the pointer lifts',
    );

    await held.up();
    await tester.pumpAndSettle();
    expect(releases, hasLength(1));
  });

  testWidgets('a held hold-tap modifier is released with its key', (
    tester,
  ) async {
    final holdCtrl = KeyBinding.holdTap(
      label: 'tab',
      tap: const KeyboardAction.tab(),
      hold: const KeyboardAction.modifier(ModifierType.ctrl),
    );
    final harness = await pumpKeymap(
      tester,
      KeyboardKeymap(
        name: 'shrinking',
        defaultLayerName: 'tall',
        layers: {
          'tall': KeyboardLayer.rows('tall', [
            [_q],
            [holdCtrl],
          ]),
          'short': KeyboardLayer.rows('short', [
            [_q],
          ]),
        },
      ),
    );
    final held = await tester.startGesture(tester.getCenter(find.text('tab')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(harness.controller.isModifierActive(ModifierType.ctrl), isTrue);

    harness.controller.switchLayer('short');
    await tester.pumpAndSettle();

    expect(
      harness.controller.isModifierActive(ModifierType.ctrl),
      isTrue,
      reason: 'the held modifier belongs to the pointer, not the key widget',
    );
    await held.up();
    await tester.pumpAndSettle();
    expect(harness.controller.isModifierActive(ModifierType.ctrl), isFalse);
  });

  testWidgets('a press preview does not block the key above it', (
    tester,
  ) async {
    final harness = await pumpRows(tester, const [
      [_q],
      [_a],
    ]);
    final first = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pumpAndSettle();
    expect(find.byKey(LayeredKeyboardWidgetKeys.pressPopup), findsOneWidget);

    final second = await tester.startGesture(
      tester.getCenter(find.text('q').first),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await second.up();
    await first.up();
    await tester.pumpAndSettle();

    final tapped = [
      for (final event in harness.events)
        if (event.type == LayeredKeyboardEventType.keyTap) event.key.label,
    ];
    expect(tapped, containsAll(<String>['q', 'a']));
  });

  testWidgets('two held keys preview at the same time', (tester) async {
    await pumpRows(tester, const [
      [_q],
      [_a],
    ]);
    final first = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pumpAndSettle();
    expect(find.byType(KeyPopup), findsOneWidget);

    final second = await tester.startGesture(
      tester.getCenter(find.text('q').first),
    );
    await tester.pump(const Duration(milliseconds: 20));

    // Both previews are up at once, one per held key.
    expect(find.byType(KeyPopup), findsNWidgets(2));
    expect(find.byKey(LayeredKeyboardWidgetKeys.pressPopup), findsNWidgets(2));

    await second.up();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(KeyPopup), findsOneWidget);

    await first.up();
    await tester.pumpAndSettle();
    expect(find.byType(KeyPopup), findsNothing);
  });

  testWidgets('a right-to-left host keeps keys in keymap order', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: keymapOf(const [
        [_q, _a],
      ]),
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: LayeredKeyboard(controller: controller),
      ),
    );

    expect(
      tester.getCenter(find.text('q')).dx,
      lessThan(tester.getCenter(find.text('a')).dx),
    );
  });
}
