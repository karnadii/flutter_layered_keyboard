import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  KeyboardKeymap testKeymap() => KeyboardKeymap(
    name: 'test',
    defaultLayerName: 'default',
    layers: {
      'default': KeyboardLayer.rows('default', [
        [KeyBinding.char('a')],
      ]),
      'symbols': KeyboardLayer.rows('symbols', [
        [KeyBinding.char('1')],
      ]),
    },
  );

  LayeredKeyboardController createController({
    List<LayeredKeyboardEvent>? events,
  }) {
    final controller = LayeredKeyboardController(
      keymap: testKeymap(),
      onKeyEvent: events?.add,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  group('panel stack', () {
    test('opens, stacks and closes with one notification each', () {
      final controller = createController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.hasOpenPanel, isFalse);
      expect(controller.topPanelId, isNull);
      expect(controller.panelStack, isEmpty);

      controller.openPanel('emoji');
      expect(controller.panelStack, ['emoji']);
      expect(controller.topPanelId, 'emoji');
      expect(controller.hasOpenPanel, isTrue);
      expect(notifications, 1);

      controller.openPanel('emoji');
      expect(controller.panelStack, [
        'emoji',
      ], reason: 'opening the panel on top is a no-op');
      expect(notifications, 1);

      controller.openPanel('symbols');
      expect(controller.panelStack, ['emoji', 'symbols']);
      expect(controller.topPanelId, 'symbols');
      expect(notifications, 2);

      controller.closePanel();
      expect(controller.panelStack, ['emoji']);
      expect(controller.topPanelId, 'emoji');
      expect(notifications, 3);

      controller.closeAllPanels();
      expect(controller.panelStack, isEmpty);
      expect(controller.topPanelId, isNull);
      expect(notifications, 4);

      controller.closePanel();
      controller.closeAllPanels();
      expect(notifications, 4, reason: 'nothing left to close');
    });

    test('replacing the top panel swaps it without stacking', () {
      final controller = createController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.openPanel('menu');
      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);
      controller.redirectPanelText('menu', target);
      expect(controller.redirectedTextTarget, same(target));

      controller.replaceTopPanel('text_editing');
      expect(controller.panelStack, ['text_editing']);
      expect(
        controller.redirectedTextTarget,
        isNull,
        reason: 'a replaced panel must not keep the keys',
      );
      expect(notifications, 2, reason: 'one notification for the swap');

      controller.replaceTopPanel('text_editing');
      expect(
        notifications,
        2,
        reason: 'replacing the top with itself is a no-op',
      );

      controller.closePanel();
      expect(
        controller.panelStack,
        isEmpty,
        reason: 'closing returns to the keyboard, not the menu',
      );
    });

    test('replacing with nothing open opens the panel', () {
      final controller = createController();

      controller.replaceTopPanel('emoji');
      expect(controller.panelStack, ['emoji']);
    });

    test('the stack is read-only', () {
      final controller = createController()..openPanel('emoji');
      expect(
        () => controller.panelStack.add('symbols'),
        throwsUnsupportedError,
      );
      expect(controller.panelStack, ['emoji']);
    });

    test('reopening a panel in the stack returns to it', () {
      final controller = createController();

      controller.openPanel('emoji');
      controller.openPanel('emoji_search');
      expect(controller.panelStack, ['emoji', 'emoji_search']);

      // The emoji key while the search panel is open returns to the
      // picker instead of nesting another panel above the search.
      controller.openPanel('emoji');
      expect(controller.panelStack, ['emoji']);
      expect(controller.topPanelId, 'emoji');

      controller.closePanel();
      expect(controller.panelStack, isEmpty);
    });

    test('panels leave the layers alone', () {
      final controller = createController();
      final layersBefore = controller.activeLayerNames;
      controller.openPanel('emoji');
      expect(controller.activeLayerNames, layersBefore);
      expect(controller.currentLayerName, 'default');
    });

    test('open and close panel actions change the stack and emit events', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = createController(events: events);

      controller.tapKey(
        const KeyBinding(action: KeyboardAction.openPanel('emoji')),
      );
      expect(controller.topPanelId, 'emoji');
      expect(
        events.last.effectiveAction,
        const KeyboardAction.openPanel('emoji'),
      );

      controller.tapKey(
        const KeyBinding(action: KeyboardAction.openPanel('symbols')),
      );
      expect(controller.panelStack, ['emoji', 'symbols']);

      controller.tapKey(const KeyBinding(action: KeyboardAction.closePanel()));
      expect(controller.topPanelId, 'emoji');
      expect(events.last.effectiveAction, const KeyboardAction.closePanel());
    });

    test('a keymap change closes panels and clears the redirect', () {
      final controller = createController()..openPanel('emoji');
      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);
      controller.redirectPanelText('emoji', target);
      expect(controller.redirectedTextTarget, same(target));

      controller.keymap = testKeymap();

      expect(controller.panelStack, isEmpty);
      expect(controller.redirectedTextTarget, isNull);
    });

    test('the redirect belongs to the top panel', () {
      final controller = createController()..openPanel('emoji');
      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);

      controller.redirectPanelText('emoji', target);
      expect(controller.redirectedTextTarget, same(target));

      controller.openPanel('symbols');
      expect(
        controller.redirectedTextTarget,
        isNull,
        reason: 'a replaced panel must not keep the keys',
      );

      // The panel below is no longer on top, so it cannot take the redirect.
      controller.redirectPanelText('emoji', target);
      expect(controller.redirectedTextTarget, isNull);

      controller.closePanel();
      expect(controller.topPanelId, 'emoji');
      expect(
        controller.redirectedTextTarget,
        isNull,
        reason: 'closing a panel clears the redirect',
      );

      controller.redirectPanelText('emoji', target);
      controller.closePanel();
      expect(controller.redirectedTextTarget, isNull);
    });
  });

  group('panel actions', () {
    test('compare by panel id', () {
      expect(
        const KeyboardAction.openPanel('emoji'),
        const KeyboardAction.openPanel('emoji'),
      );
      expect(
        const KeyboardAction.openPanel('emoji'),
        isNot(const KeyboardAction.openPanel('symbols')),
      );
      expect(
        const KeyboardAction.closePanel(),
        const KeyboardAction.closePanel(),
      );
      expect(
        const KeyboardAction.closePanel().hashCode,
        const KeyboardAction.closePanel().hashCode,
      );
    });

    test('have labels for keys and screen readers', () {
      expect(const KeyboardAction.openPanel('emoji').defaultLabel, 'emoji');
      expect(
        const KeyboardAction.openPanel('emoji').defaultSemanticLabel,
        'Open emoji panel',
      );
      expect(const KeyboardAction.closePanel().defaultLabel, 'Close');
      expect(
        const KeyboardAction.closePanel().defaultSemanticLabel,
        'Close panel',
      );
    });
  });
}
