import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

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

      expect(controller.panels.hasOpenPanel, isFalse);
      expect(controller.panels.topPanelId, isNull);
      expect(controller.panels.stack, isEmpty);

      controller.panels.open('emoji');
      expect(controller.panels.stack, ['emoji']);
      expect(controller.panels.topPanelId, 'emoji');
      expect(controller.panels.hasOpenPanel, isTrue);
      expect(notifications, 1);

      controller.panels.open('emoji');
      expect(controller.panels.stack, [
        'emoji',
      ], reason: 'opening the panel on top is a no-op');
      expect(notifications, 1);

      controller.panels.open('symbols');
      expect(controller.panels.stack, ['emoji', 'symbols']);
      expect(controller.panels.topPanelId, 'symbols');
      expect(notifications, 2);

      controller.panels.close();
      expect(controller.panels.stack, ['emoji']);
      expect(controller.panels.topPanelId, 'emoji');
      expect(notifications, 3);

      controller.panels.closeAll();
      expect(controller.panels.stack, isEmpty);
      expect(controller.panels.topPanelId, isNull);
      expect(notifications, 4);

      controller.panels.close();
      controller.panels.closeAll();
      expect(notifications, 4, reason: 'nothing left to close');
    });

    test('replacing the top panel swaps it without stacking', () {
      final controller = createController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.panels.open('menu');
      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);
      KeyboardRuntime.of(controller).redirectPanelText('menu', target);
      expect(KeyboardRuntime.of(controller).redirectedTextTarget, same(target));

      controller.panels.replaceTop('text_editing');
      expect(controller.panels.stack, ['text_editing']);
      expect(
        KeyboardRuntime.of(controller).redirectedTextTarget,
        isNull,
        reason: 'a replaced panel must not keep the keys',
      );
      expect(notifications, 2, reason: 'one notification for the swap');

      controller.panels.replaceTop('text_editing');
      expect(
        notifications,
        2,
        reason: 'replacing the top with itself is a no-op',
      );

      controller.panels.close();
      expect(
        controller.panels.stack,
        isEmpty,
        reason: 'closing returns to the keyboard, not the menu',
      );
    });

    test('replacing with nothing open opens the panel', () {
      final controller = createController();

      controller.panels.replaceTop('emoji');
      expect(controller.panels.stack, ['emoji']);
    });

    test('the stack is read-only', () {
      final controller = createController()..panels.open('emoji');
      expect(
        () => controller.panels.stack.add('symbols'),
        throwsUnsupportedError,
      );
      expect(controller.panels.stack, ['emoji']);
    });

    test('reopening a panel in the stack returns to it', () {
      final controller = createController();

      controller.panels.open('emoji');
      controller.panels.open('emoji_search');
      expect(controller.panels.stack, ['emoji', 'emoji_search']);

      // The emoji key while the search panel is open returns to the
      // picker instead of nesting another panel above the search.
      controller.panels.open('emoji');
      expect(controller.panels.stack, ['emoji']);
      expect(controller.panels.topPanelId, 'emoji');

      controller.panels.close();
      expect(controller.panels.stack, isEmpty);
    });

    test('panels leave the layers alone', () {
      final controller = createController();
      final layersBefore = controller.activeLayerNames;
      controller.panels.open('emoji');
      expect(controller.activeLayerNames, layersBefore);
      expect(controller.currentLayerName, 'default');
    });

    test('open and close panel actions change the stack and emit events', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = createController(events: events);

      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.openPanel('emoji')));
      expect(controller.panels.topPanelId, 'emoji');
      expect(
        events.last.effectiveAction,
        const KeyboardAction.openPanel('emoji'),
      );

      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.openPanel('symbols')),
      );
      expect(controller.panels.stack, ['emoji', 'symbols']);

      KeyboardRuntime.of(
        controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.closePanel()));
      expect(controller.panels.topPanelId, 'emoji');
      expect(events.last.effectiveAction, const KeyboardAction.closePanel());
    });

    test('a keymap change closes panels and clears the redirect', () {
      final controller = createController()..panels.open('emoji');
      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);
      KeyboardRuntime.of(controller).redirectPanelText('emoji', target);
      expect(KeyboardRuntime.of(controller).redirectedTextTarget, same(target));

      controller.keymap = testKeymap();

      expect(controller.panels.stack, isEmpty);
      expect(KeyboardRuntime.of(controller).redirectedTextTarget, isNull);
    });

    test('the redirect belongs to the top panel', () {
      final controller = createController()..panels.open('emoji');
      final text = TextEditingController();
      addTearDown(text.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);

      KeyboardRuntime.of(controller).redirectPanelText('emoji', target);
      expect(KeyboardRuntime.of(controller).redirectedTextTarget, same(target));

      controller.panels.open('symbols');
      expect(
        KeyboardRuntime.of(controller).redirectedTextTarget,
        isNull,
        reason: 'a replaced panel must not keep the keys',
      );

      // The panel below is no longer on top, so it cannot take the redirect.
      KeyboardRuntime.of(controller).redirectPanelText('emoji', target);
      expect(KeyboardRuntime.of(controller).redirectedTextTarget, isNull);

      controller.panels.close();
      expect(controller.panels.topPanelId, 'emoji');
      expect(
        KeyboardRuntime.of(controller).redirectedTextTarget,
        isNull,
        reason: 'closing a panel clears the redirect',
      );

      KeyboardRuntime.of(controller).redirectPanelText('emoji', target);
      controller.panels.close();
      expect(KeyboardRuntime.of(controller).redirectedTextTarget, isNull);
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
