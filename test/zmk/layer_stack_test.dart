import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('ZMK layer stack & transparent fall-through', () {
    final keymap = KeyboardKeymap(
      name: 'zmk-stack',
      defaultLayerName: 'base',
      conditionalLayers: const [
        ConditionalLayer(ifLayers: {'lower', 'raise'}, thenLayer: 'adjust'),
      ],
      layers: {
        'base': KeyboardLayer(
          name: 'base',
          rows: [
            [KeyDefinition.char('q'), KeyDefinition.char('w')],
            [
              KeyDefinition.layerToggle('lower', label: 'LWR'),
              const KeyDefinition.space(flex: 3.0),
              const KeyDefinition.enter(),
            ],
          ],
        ),
        'lower': KeyboardLayer(
          name: 'lower',
          rows: [
            [KeyDefinition.char('1'), const KeyDefinition.transparent()],
            const [
              KeyDefinition.transparent(),
              KeyDefinition.transparent(),
              KeyDefinition.transparent(),
            ],
          ],
        ),
        'raise': KeyboardLayer(
          name: 'raise',
          rows: [
            [const KeyDefinition.transparent(), KeyDefinition.char('!')],
            [
              const KeyDefinition.transparent(),
              const KeyDefinition.transparent(),
              KeyDefinition.char('?'),
            ],
          ],
        ),
        'adjust': KeyboardLayer(
          name: 'adjust',
          rows: [
            [KeyDefinition.macro('ADJ'), const KeyDefinition.transparent()],
            const [
              KeyDefinition.transparent(),
              KeyDefinition.transparent(),
              KeyDefinition.transparent(),
            ],
          ],
        ),
      },
    );

    test('base layer starts alone on activeLayerNames', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      expect(c.activeLayerNames, ['base']);
      expect(c.baseLayerName, 'base');
      expect(c.currentLayerName, 'base');
      expect(c.toggledLayerNames, isEmpty);
      expect(c.stickyLayerName, isNull);
      expect(c.isLayerActive('base'), isTrue);
      expect(c.isLayerActive('lower'), isFalse);
    });

    test('&trans falls through across multiple stacked layers', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      c.toggleLayer('lower');
      expect(c.activeLayerNames, ['base', 'lower']);
      expect(c.currentLayerName, 'lower');

      final lowerResolved = c.currentLayer;
      // Row 0: col 0 is '1', col 1 falls through via &trans to base ('w').
      expect(
        lowerResolved.rows[0][0].action,
        const KeyboardAction.character('1'),
      );
      expect(
        lowerResolved.rows[0][1].action,
        const KeyboardAction.character('w'),
      );
      // Row 1: col 1 falls through via &trans to Space and preserves flex 3.0.
      expect(lowerResolved.rows[1][1].action, const KeyboardAction.space());
      expect(lowerResolved.rows[1][1].flex, 3.0);
    });

    test('&tog toggles overlay layers on and off without losing base', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      c.tapKey(KeyDefinition.layerToggle('lower'));
      expect(c.activeLayerNames, ['base', 'lower']);
      expect(c.toggledLayerNames, {'lower'});

      c.tapKey(KeyDefinition.layerToggle('lower'));
      expect(c.activeLayerNames, ['base']);
      expect(c.toggledLayerNames, isEmpty);
    });

    test('&sl arms one-shot sticky layer and auto-pops after text tap', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      final stickyKey = KeyDefinition.layerSticky('raise');
      c.tapKey(stickyKey);
      expect(c.stickyLayerName, 'raise');
      expect(c.activeLayerNames, ['base', 'raise']);

      // Modifiers keep the sticky layer armed for modified keystrokes.
      c.tapKey(const KeyDefinition.shift());
      expect(c.stickyLayerName, 'raise');
      expect(c.isShifted, isTrue);

      // Re-tapping sticky layer cancels it.
      c.tapKey(stickyKey);
      expect(c.stickyLayerName, isNull);
      expect(c.activeLayerNames, ['base']);

      // Re-arm and consume with a character tap.
      c.tapKey(stickyKey);
      expect(c.currentLayerName, 'raise');
      c.tapKey(KeyDefinition.char('!'));
      expect(c.stickyLayerName, isNull);
      expect(c.activeLayerNames, ['base']);
    });

    test('conditional tri-layer activates and resolves stacked &trans', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      final moRaise = KeyDefinition.layerMomentary('raise');
      c.toggleLayer('lower');
      expect(c.activeLayerNames, ['base', 'lower']);

      // Holding raise while lower is toggled triggers adjust tri-layer.
      c.pressKey(moRaise);
      expect(c.activeLayerNames, ['base', 'lower', 'raise', 'adjust']);
      expect(c.currentLayerName, 'adjust');

      final adjustResolved = c.currentLayer;
      // Row 0: col 0 is ADJ, col 1 falls through adjust -> raise ('!').
      expect(
        adjustResolved.rows[0][0].action,
        const KeyboardAction.macro('ADJ'),
      );
      expect(
        adjustResolved.rows[0][1].action,
        const KeyboardAction.character('!'),
      );
      // Row 1: col 1 falls through adjust -> raise -> lower -> base (Space).
      expect(adjustResolved.rows[1][1].action, const KeyboardAction.space());

      // Releasing momentary raise removes adjust cleanly, keeping lower active.
      c.releaseKey(moRaise);
      expect(c.activeLayerNames, ['base', 'lower']);
    });

    test('&to and resetLayers clear overlays and restore persistent base', () {
      final c = LayeredKeyboardController(keymap: keymap);
      addTearDown(c.dispose);

      c.toggleLayer('lower');
      c.setStickyLayer('raise');
      expect(c.activeLayerNames, ['base', 'lower', 'raise', 'adjust']);

      c.resetLayers();
      expect(c.activeLayerNames, ['base']);
      expect(c.toggledLayerNames, isEmpty);
      expect(c.stickyLayerName, isNull);

      c.tapKey(KeyDefinition.layerTo('lower'));
      expect(c.baseLayerName, 'lower');
      expect(c.activeLayerNames, ['lower']);
    });
  });
}
