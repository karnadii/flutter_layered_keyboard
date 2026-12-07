import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

KeyboardKeymap _keymap() => KeyboardKeymap(
  name: 'ids',
  defaultLayerName: 'base',
  layers: {
    'base': KeyboardLayer(
      name: 'base',
      rows: [
        [
          KeyDefinition.char('a'),
          const KeyDefinition.space(),
          KeyDefinition.char('b'),
        ],
      ],
    ),
    'upper': KeyboardLayer(
      name: 'upper',
      rows: [
        [
          const KeyDefinition.transparent(id: KeyId('space')),
          KeyDefinition.char('x'),
          KeyDefinition.char('y'),
        ],
      ],
    ),
  },
);

void main() {
  group('KeyId', () {
    test('is equal by value', () {
      expect(const KeyId('space'), const KeyId('space'));
      expect(const KeyId('space'), isNot(const KeyId('enter')));
    });
  });

  group('KeyDefinition ids', () {
    test('function keys carry theirs', () {
      expect(const KeyDefinition.space().id, const KeyId('space'));
      expect(const KeyDefinition.enter().id, const KeyId('enter'));
      expect(const KeyDefinition.backspace().id, const KeyId('backspace'));
      expect(const KeyDefinition.shift().id, const KeyId('shift'));
    });

    test('other keys have none', () {
      expect(KeyDefinition.char('a').id, isNull);
      expect(const KeyDefinition.transparent().id, isNull);
    });

    test('copyWith keeps or replaces it', () {
      final key = KeyDefinition.char('a').copyWith(id: const KeyId('a'));
      expect(key.id, const KeyId('a'));
      expect(key.copyWith(label: 'A').id, const KeyId('a'));
      expect(key.copyWith(id: const KeyId('b')).id, const KeyId('b'));
    });
  });

  group('transparent keys with an id', () {
    test('fall through to the same id in another position', () {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);

      controller.toggleLayer('upper');

      expect(controller.currentLayer.rows[0][0].action, isA<SpaceAction>());
    });

    test('still fall through by position without an id', () {
      final keymap = _keymap().withLayer(
        KeyboardLayer(
          name: 'positional',
          rows: [
            [
              const KeyDefinition.transparent(),
              KeyDefinition.char('x'),
              KeyDefinition.char('y'),
            ],
          ],
        ),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.toggleLayer('positional');

      final resolved = controller.currentLayer.rows[0][0];
      expect(resolved.action, const KeyboardAction.character('a'));
    });

    test('skip a matching id that is itself transparent', () {
      final keymap = _keymap().withLayer(
        KeyboardLayer(
          name: 'middle',
          rows: [
            [
              const KeyDefinition.transparent(id: KeyId('space')),
              KeyDefinition.char('m'),
              KeyDefinition.char('n'),
            ],
          ],
        ),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller
        ..toggleLayer('middle')
        ..toggleLayer('upper');

      expect(controller.currentLayer.rows[0][0].action, isA<SpaceAction>());
    });

    test('an id found nowhere does nothing', () {
      final keymap = _keymap().withLayer(
        KeyboardLayer(
          name: 'unknown',
          rows: [
            [
              const KeyDefinition.transparent(id: KeyId('missing')),
              KeyDefinition.char('x'),
              KeyDefinition.char('y'),
            ],
          ],
        ),
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.toggleLayer('unknown');

      expect(controller.currentLayer.rows[0][0].action, isA<NoopAction>());
    });

    testWidgets('a resolved key is tappable', (tester) async {
      final controller = LayeredKeyboardController(keymap: _keymap());
      addTearDown(controller.dispose);
      final events = <LayeredKeyboardEvent>[];
      controller.addKeyEventListener(events.add);
      controller.toggleLayer('upper');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is LayeredKeyboardKey &&
              widget.definition.action is SpaceAction,
        ),
      );
      await tester.pump();

      expect(
        events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
        isNotEmpty,
      );
      expect(
        events
            .lastWhere((event) => event.type == LayeredKeyboardEventType.keyTap)
            .effectiveAction,
        isA<SpaceAction>(),
      );
    });
  });
}
