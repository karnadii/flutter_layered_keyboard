import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';

import '../controller/apply_event.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KeyboardAction labels and equality', () {
    test('runtime construction covers generative ctors', () {
      // Non-const invocations so that equality is not satisfied
      // by canonicalization (const instances are canonicalized at compile time).
      // ignore: prefer_const_constructors
      final clear = KeyboardAction.clear();
      // ignore: prefer_const_constructors
      final dismiss = KeyboardAction.dismiss();
      expect(clear.defaultLabel, 'Clear');
      expect(dismiss.defaultLabel, 'Dismiss');
    });

    test('defaultLabel for every action', () {
      expect(const KeyboardAction.character('x').defaultLabel, 'x');
      expect(const KeyboardAction.backspace().defaultLabel, '⌫');
      expect(const KeyboardAction.deleteWord().defaultLabel, '⌫W');
      expect(const KeyboardAction.enter().defaultLabel, '↵');
      expect(const KeyboardAction.space().defaultLabel, ' ');
      expect(const KeyboardAction.shift().defaultLabel, '⇧');
      expect(const KeyboardAction.capsLock().defaultLabel, '⇪');
      expect(
        const KeyboardAction.modifier(ModifierType.ctrl).defaultLabel,
        'Ctrl',
      );
      expect(
        const KeyboardAction.modifier(ModifierType.alt).defaultLabel,
        'Alt',
      );
      expect(
        const KeyboardAction.modifier(ModifierType.meta).defaultLabel,
        'Meta',
      );
      expect(
        const KeyboardAction.modifier(ModifierType.shift).defaultLabel,
        'Shift',
      );
      expect(const KeyboardAction.layerTo('sym').defaultLabel, 'sym');
      expect(const KeyboardAction.layerMomentary('sym').defaultLabel, 'sym');
      expect(const KeyboardAction.arrowLeft().defaultLabel, '←');
      expect(const KeyboardAction.arrowRight().defaultLabel, '→');
      expect(const KeyboardAction.arrowUp().defaultLabel, '↑');
      expect(const KeyboardAction.arrowDown().defaultLabel, '↓');
      expect(const KeyboardAction.home().defaultLabel, 'Home');
      expect(const KeyboardAction.end().defaultLabel, 'End');
      expect(const KeyboardAction.pageUp().defaultLabel, 'PgUp');
      expect(const KeyboardAction.pageDown().defaultLabel, 'PgDn');
      expect(const KeyboardAction.noop().defaultLabel, '');
      expect(const KeyboardAction.custom('copy').defaultLabel, 'copy');
      expect(const KeyboardAction.tab().defaultLabel, '⇥');
      expect(const KeyboardAction.selectAll().defaultLabel, 'Sel All');
      expect(const KeyboardAction.clear().defaultLabel, 'Clear');
      expect(const KeyboardAction.dismiss().defaultLabel, 'Dismiss');
      expect(const KeyboardAction.macro('hi').defaultLabel, 'hi');
    });

    test('equality and hashCode per action type', () {
      // Runtime instances (not identical) exercise the field comparisons;
      // const instances would short-circuit on identical().
      // ignore: prefer_const_constructors
      final charA = KeyboardAction.character('a');
      // ignore: prefer_const_constructors
      final charA2 = KeyboardAction.character('a');
      expect(charA, charA2);
      expect(charA.hashCode, charA2.hashCode);
      expect(
        const KeyboardAction.character('a'),
        isNot(const KeyboardAction.character('b')),
      );
      expect(
        const KeyboardAction.character('a'),
        isNot(const KeyboardAction.backspace()),
      );
      // ignore: prefer_const_constructors
      final layerA = KeyboardAction.layerTo('a');
      // ignore: prefer_const_constructors
      final layerA2 = KeyboardAction.layerTo('a');
      expect(layerA, layerA2);
      expect(layerA.hashCode, layerA2.hashCode);
      expect(
        const KeyboardAction.layerTo('a'),
        isNot(const KeyboardAction.layerTo('b')),
      );
      expect(
        const KeyboardAction.layerTo('a'),
        isNot(const KeyboardAction.layerMomentary('a')),
      );
      // ignore: prefer_const_constructors
      final momentaryA = KeyboardAction.layerMomentary('a');
      // ignore: prefer_const_constructors
      final momentaryA2 = KeyboardAction.layerMomentary('a');
      expect(momentaryA, momentaryA2);
      expect(momentaryA.hashCode, momentaryA2.hashCode);
      expect(
        const KeyboardAction.layerMomentary('a'),
        isNot(const KeyboardAction.layerMomentary('b')),
      );
      // ignore: prefer_const_constructors
      final modCtrl = KeyboardAction.modifier(ModifierType.ctrl);
      // ignore: prefer_const_constructors
      final modCtrl2 = KeyboardAction.modifier(ModifierType.ctrl);
      expect(modCtrl, modCtrl2);
      expect(modCtrl.hashCode, modCtrl2.hashCode);
      expect(
        const KeyboardAction.modifier(ModifierType.ctrl),
        isNot(const KeyboardAction.modifier(ModifierType.alt)),
      );
      // ignore: prefer_const_constructors
      final customA = KeyboardAction.custom('a');
      // ignore: prefer_const_constructors
      final customA2 = KeyboardAction.custom('a');
      expect(customA, customA2);
      expect(customA.hashCode, customA2.hashCode);
      expect(
        const KeyboardAction.custom('a', data: {'k': 1}),
        const KeyboardAction.custom('a', data: {'k': 1}),
      );
      expect(
        const KeyboardAction.custom('a'),
        isNot(const KeyboardAction.custom('b')),
      );
      expect(
        const KeyboardAction.custom('a'),
        isNot(const KeyboardAction.custom('a', data: {'k': 1})),
      );
      expect(
        const KeyboardAction.custom('a', data: {'k': 1}),
        isNot(const KeyboardAction.custom('a', data: {'k': 2})),
      );
      // ignore: prefer_const_constructors
      final macroA = KeyboardAction.macro('a');
      // ignore: prefer_const_constructors
      final macroA2 = KeyboardAction.macro('a');
      expect(macroA, macroA2);
      expect(macroA.hashCode, macroA2.hashCode);
      expect(
        const KeyboardAction.macro('a'),
        isNot(const KeyboardAction.macro('b')),
      );
      // Stateless singleton actions compare/hash by runtime type, so distinct
      // non-const instances must still be equal. Compare runtime instances
      // rather than const singletons, which would short-circuit on identical().
      // ignore: prefer_const_constructors
      final tab = KeyboardAction.tab();
      // ignore: prefer_const_constructors
      final tab2 = KeyboardAction.tab();
      expect(tab, tab2);
      expect(tab.hashCode, tab2.hashCode);
      // ignore: prefer_const_constructors
      final backspace = KeyboardAction.backspace();
      expect(tab, isNot(backspace));
      // ignore: prefer_const_constructors
      final selectAll = KeyboardAction.selectAll();
      // ignore: prefer_const_constructors
      final clear = KeyboardAction.clear();
      expect(selectAll, isNot(clear));
      // ignore: prefer_const_constructors
      final dismiss = KeyboardAction.dismiss();
      // ignore: prefer_const_constructors
      final noop = KeyboardAction.noop();
      expect(dismiss, isNot(noop));
    });
  });

  group('KeyboardKeymap', () {
    // Built via helper so instances are distinct at runtime: const
    // instances would be canonicalized (identical) and short-circuit ==.
    KeyboardLayer makeLayer(String name) => KeyboardLayer.rows(name, const []);
    KeyboardKeymap buildMap() => KeyboardKeymap(
      name: 'test',
      defaultLayerName: 'base',
      layers: {'base': makeLayer('base'), 'other': makeLayer('other')},
    );

    test('defaultLayer falls back to first layer', () {
      final map = KeyboardKeymap(
        name: 'test',
        defaultLayerName: 'missing',
        layers: {'base': KeyboardLayer.rows('base', [])},
      );
      expect(map.defaultLayer.name, 'base');
    });

    test('throws StateError when empty', () {
      const map = KeyboardKeymap(
        name: 'empty',
        defaultLayerName: 'base',
        layers: {},
      );
      expect(() => map.defaultLayer, throwsStateError);
    });

    test('equality and hashCode', () {
      expect(buildMap(), buildMap());
      expect(buildMap().hashCode, buildMap().hashCode);
      expect(
        buildMap(),
        isNot(
          KeyboardKeymap(
            name: 'other',
            defaultLayerName: 'base',
            layers: {'base': KeyboardLayer.rows('base', [])},
          ),
        ),
      );
      expect(
        buildMap(),
        isNot(
          KeyboardKeymap(
            name: 'test',
            defaultLayerName: 'other',
            layers: {'base': KeyboardLayer.rows('base', [])},
          ),
        ),
      );
      expect(
        buildMap(),
        isNot(
          KeyboardKeymap(
            name: 'test',
            defaultLayerName: 'base',
            layers: {
              'base': KeyboardLayer.rows('base', []),
              'extra': KeyboardLayer.rows('extra', []),
            },
          ),
        ),
      );
      expect(buildMap(), isNot('not a keymap'));
    });
  });

  group('KeyboardLayer', () {
    KeyboardLayer makeLayer(String name) => KeyboardLayer.rows(name, const []);

    test('equality and hashCode', () {
      final a = makeLayer('a');
      final b = makeLayer('a');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(KeyboardLayer.rows('b', [])));
      expect(
        KeyboardLayer.rows('a', [
          [const KeyBinding(action: KeyboardAction.character('x'))],
        ]),
        isNot(KeyboardLayer.rows('a', [])),
      );
      expect(a, isNot('not a layer'));
    });

    test('copyWith keeps the rows layout only for its own id', () {
      final layer = KeyboardLayer.rows('a', [
        [const KeyBinding(action: KeyboardAction.character('x'))],
      ]);
      expect(layer.layout, isNotNull);
      expect(layer.copyWith().layout, same(layer.layout));
      expect(layer.copyWith(name: 'b').layout, same(layer.layout));
      expect(layer.copyWith(layoutId: 'a').layout, same(layer.layout));
      expect(
        layer.copyWith(layoutId: 'other').layout,
        isNull,
        reason: 'a layout belongs to the id it was built for',
      );
    });
  });

  group('LayeredKeyboardEvent', () {
    const base = LayeredKeyboardEvent(
      type: LayeredKeyboardEventType.keyTap,
      key: KeyBinding(action: KeyboardAction.character('a')),
      layerName: 'default',
      character: 'a',
      isShifted: true,
      isCapsLocked: true,
      modifiers: {ModifierType.ctrl},
    );

    test('equality per field and hashCode', () {
      LayeredKeyboardEvent copyWith({
        LayeredKeyboardEventType? type,
        KeyBinding? key,
        String? layerName,
        String? character,
        bool? isShifted,
        bool? isCapsLocked,
        Set<ModifierType>? modifiers,
      }) {
        return LayeredKeyboardEvent(
          type: type ?? base.type,
          key: key ?? base.key,
          layerName: layerName ?? base.layerName,
          character: character ?? base.character,
          isShifted: isShifted ?? base.isShifted,
          isCapsLocked: isCapsLocked ?? base.isCapsLocked,
          modifiers: modifiers ?? base.modifiers,
        );
      }

      expect(base, base);
      expect(base, copyWith());
      expect(base.hashCode, copyWith().hashCode);

      expect(base, isNot(copyWith(type: LayeredKeyboardEventType.keyDown)));
      expect(
        base,
        isNot(
          copyWith(
            key: const KeyBinding(action: KeyboardAction.character('b')),
          ),
        ),
      );
      expect(base, isNot(copyWith(layerName: 'other')));
      expect(base, isNot(copyWith(character: 'b')));
      expect(base, isNot(copyWith(isShifted: false)));
      expect(base, isNot(copyWith(isCapsLocked: false)));
      expect(base, isNot(copyWith(modifiers: const {})));
      expect(base, isNot('not an event'));
    });
  });

  group('KeyAlternate', () {
    test('equality per field and hashCode', () {
      const base = KeyAlternate(
        action: KeyboardAction.character('é'),
        label: 'é',
      );
      // ignore: prefer_const_constructors
      final runtimeEqual = KeyAlternate(
        action: const KeyboardAction.character('é'),
        label: 'é',
      );
      expect(base, base);
      expect(base, runtimeEqual);
      expect(base.hashCode, runtimeEqual.hashCode);
      expect(
        base,
        isNot(
          const KeyAlternate(action: KeyboardAction.character('è'), label: 'é'),
        ),
      );
      expect(
        base,
        isNot(
          const KeyAlternate(action: KeyboardAction.character('é'), label: 'è'),
        ),
      );
      expect(
        base,
        isNot(
          const KeyAlternate(
            action: KeyboardAction.character('é'),
            label: 'é',
            icon: Icons.ac_unit,
          ),
        ),
      );
      expect(base, isNot('not an alternate'));
    });
  });

  group('KeyboardRepeatConfig', () {
    test('intervalForTick ramps then floors', () {
      const config = KeyboardRepeatConfig();
      expect(config.intervalForTick(1), const Duration(milliseconds: 75));
      expect(config.intervalForTick(9), const Duration(milliseconds: 35));
      expect(config.intervalForTick(10), const Duration(milliseconds: 30));
      expect(config.intervalForTick(11), const Duration(milliseconds: 30));
      expect(config.intervalForTick(100), const Duration(milliseconds: 30));

      const clamped = KeyboardRepeatConfig(
        startInterval: Duration(milliseconds: 40),
        intervalStep: Duration(milliseconds: 30),
        minInterval: Duration(milliseconds: 30),
      );
      expect(clamped.intervalForTick(1), const Duration(milliseconds: 30));
    });

    test('equality per field and hashCode', () {
      const base = KeyboardRepeatConfig();
      // ignore: prefer_const_constructors
      final runtimeEqual = KeyboardRepeatConfig();
      expect(base, base);
      expect(base, runtimeEqual);
      expect(base.hashCode, runtimeEqual.hashCode);
      expect(
        base,
        isNot(
          const KeyboardRepeatConfig(initialDelay: Duration(milliseconds: 1)),
        ),
      );
      expect(
        base,
        isNot(const KeyboardRepeatConfig(startInterval: Duration.zero)),
      );
      expect(
        base,
        isNot(const KeyboardRepeatConfig(intervalStep: Duration.zero)),
      );
      expect(base, isNot(const KeyboardRepeatConfig(rampTicks: 1)));
      expect(
        base,
        isNot(const KeyboardRepeatConfig(minInterval: Duration.zero)),
      );
      expect(base, isNot('not a config'));
    });
  });

  group('PopupGeometry edges', () {
    test('touch far above/below returns -1', () {
      const screenWidth = 400.0;
      const keySize = Size(36.0, 52.0);
      const keyOffset = Offset(182.0, 700.0);
      final g = PopupGeometry(
        keySize: keySize,
        keyGlobalOffset: keyOffset,
        screenWidth: screenWidth,
        screenHeight: 800.0,
        itemCount: 3,
      );
      final left = g.leftPosition - keyOffset.dx;
      final x = left + g.popupPadding + g.itemSize / 2;
      expect(g.computeHighlightedIndex(Offset(x, 500.0)), -1);
      expect(g.computeHighlightedIndex(Offset(x, -500.0)), -1);
    });

    test('touch on empty grid cell returns -1', () {
      const screenWidth = 400.0;
      const keySize = Size(36.0, 52.0);
      const keyOffset = Offset(182.0, 700.0);
      // 9 items on a 400dp screen lay out as 2 rows x 5 cols with one
      // empty cell; touching it must not select anything.
      final g = PopupGeometry(
        keySize: keySize,
        keyGlobalOffset: keyOffset,
        screenWidth: screenWidth,
        screenHeight: 800.0,
        itemCount: 9,
      );
      expect(g.rowCount * g.itemsPerRow, greaterThan(9));
      var foundEmpty = false;
      for (var r = 0; r < g.rowCount; r++) {
        for (var c = 0; c < g.itemsPerRow; c++) {
          final localPos = Offset(
            (g.leftPosition - keyOffset.dx) +
                g.popupPadding +
                c * g.itemSize +
                g.itemSize / 2,
            -g.popupHeight -
                12.0 +
                g.popupPadding +
                r * g.itemSize +
                g.itemSize / 2,
          );
          final idx = g.computeHighlightedIndex(localPos);
          final displayIndex = r * g.itemsPerRow + c;
          if (displayIndex >= g.itemOrder.length ||
              g.itemOrder[displayIndex] < 0) {
            expect(idx, -1);
            foundEmpty = true;
          }
        }
      }
      expect(foundEmpty, isTrue);
    });

    test('pivotIndex places that alternate at the pivot cell', () {
      PopupGeometry makeGeometry({int pivotIndex = 0}) => PopupGeometry(
        keySize: const Size(36.0, 52.0),
        keyGlobalOffset: const Offset(182.0, 700.0),
        screenWidth: 400.0,
        screenHeight: 800.0,
        itemCount: 5,
        pivotIndex: pivotIndex,
      );
      final g0 = makeGeometry();
      final g3 = makeGeometry(pivotIndex: 3);
      final pivotCell0 = (g0.rowCount - 1) * g0.itemsPerRow + g0.pivotCol;
      final pivotCell3 = (g3.rowCount - 1) * g3.itemsPerRow + g3.pivotCol;
      expect(g0.itemOrder[pivotCell0], 0);
      expect(g3.itemOrder[pivotCell3], 3);
    });
  });

  group('LayeredKeyboardController', () {
    LayeredKeyboardController createController() {
      return LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
    }

    const shiftKey = KeyBinding(action: KeyboardAction.shift());
    const capsKey = KeyBinding(action: KeyboardAction.capsLock());
    const charKey = KeyBinding(action: KeyboardAction.character('a'));

    test('macro consumes shift like a character', () {
      final c = createController();
      addTearDown(c.dispose);
      c.tapKey(shiftKey);
      expect(c.isShifted, isTrue);
      const macro = KeyBinding(action: KeyboardAction.macro('hi'));
      c.tapKey(macro);
      expect(c.isShifted, isFalse);
      expect(c.isCapsLocked, isFalse);
    });

    test('macro keeps caps lock', () {
      final c = createController();
      addTearDown(c.dispose);
      c.tapKey(capsKey);
      expect(c.isCapsLocked, isTrue);
      const macro = KeyBinding(action: KeyboardAction.macro('hi'));
      c.tapKey(macro);
      expect(c.isCapsLocked, isTrue);
    });

    test('modifier toggles off and syncs shift off', () {
      final c = createController();
      addTearDown(c.dispose);
      const ctrl = KeyBinding(
        action: KeyboardAction.modifier(ModifierType.ctrl),
      );
      c.tapKey(ctrl);
      expect(c.isModifierActive(ModifierType.ctrl), isTrue);
      c.tapKey(ctrl);
      expect(c.isModifierActive(ModifierType.ctrl), isFalse);
    });

    test('shift modifier toggle syncs ShiftAction state', () {
      final c = createController();
      addTearDown(c.dispose);
      const modShift = KeyBinding(
        action: KeyboardAction.modifier(ModifierType.shift),
      );
      c.tapKey(modShift);
      expect(c.isShifted, isTrue);
      expect(c.isModifierActive(ModifierType.shift), isTrue);
      // Caps on, then explicit shift-modifier off clears both.
      c.tapKey(capsKey);
      expect(c.isCapsLocked, isTrue);
      c.tapKey(modShift);
      expect(c.isShifted, isFalse);
      expect(c.isCapsLocked, isFalse);
      expect(c.isModifierActive(ModifierType.shift), isFalse);
    });

    test('tapKey hits every action branch', () {
      final c = createController();
      addTearDown(c.dispose);
      const actions = [
        KeyboardAction.end(),
        KeyboardAction.pageUp(),
        KeyboardAction.pageDown(),
        KeyboardAction.noop(),
        KeyboardAction.custom('x'),
        KeyboardAction.tab(),
        KeyboardAction.selectAll(),
        KeyboardAction.clear(),
        KeyboardAction.dismiss(),
        KeyboardAction.layerMomentary('symbols'),
        KeyboardAction.layerTo('nope'),
      ];
      for (final action in actions) {
        c.tapKey(KeyBinding(action: action));
      }
      // Unknown layers are ignored, momentary tap is a no-op.
      expect(c.currentLayerName, 'default');
    });

    test('repeatKey without shift and tapKey alias', () {
      final events = <LayeredKeyboardEvent>[];
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(c.dispose);
      const key = KeyBinding(action: KeyboardAction.character('a'));
      c.repeatKey(key);
      expect(events.last.type, LayeredKeyboardEventType.keyRepeat);
      expect(events.last.character, 'a');
      events.clear();
      c.tapKey(key);
      expect(events.last.type, LayeredKeyboardEventType.keyTap);
    });

    test('removeKeyEventListener stops events', () {
      var count = 0;
      void listener(LayeredKeyboardEvent event) => count++;
      final c = createController();
      addTearDown(c.dispose);
      c.addKeyEventListener(listener);
      c.tapKey(charKey);
      expect(count, 1);
      c.removeKeyEventListener(listener);
      c.tapKey(charKey);
      expect(count, 1);
    });

    test('keymap setter resets transient state', () {
      final c = createController();
      addTearDown(c.dispose);
      c.tapKey(shiftKey);
      expect(c.isShifted, isTrue);
      c.keymap = NumericKeymap.defaultKeymap;
      expect(c.isShifted, isFalse);
      expect(c.isCapsLocked, isFalse);
      expect(c.activeModifiers, isEmpty);
      expect(c.focusedKey, isNull);
      expect(c.currentLayerName, 'default');
    });

    test('focusedKey same value does not notify twice', () {
      final c = createController();
      addTearDown(c.dispose);
      var count = 0;
      c.addListener(() => count++);
      const key = KeyBinding(action: KeyboardAction.character('a'));
      c.focusedKey = key;
      expect(count, 1);
      c.focusedKey = key;
      expect(count, 1);
    });

    test('replaceFocusedKey is identity-scoped, silent, and dispose-safe', () {
      final c = createController();
      var count = 0;
      c.addListener(() => count++);
      const a = KeyBinding(action: KeyboardAction.character('a'));
      const b = KeyBinding(action: KeyboardAction.character('b'));
      c.focusedKey = a;
      count = 0;

      // A mismatched previous key is ignored.
      c.replaceFocusedKey(b, a);
      expect(c.focusedKey, a);
      expect(count, 0);

      c.replaceFocusedKey(a, b);
      expect(c.focusedKey, b);
      expect(count, 0);

      // Safe after dispose: no notifier access and no throw.
      c.dispose();
      expect(c.focusedKey, b);
      expect(() => c.replaceFocusedKey(b, null), returnsNormally);
      expect(c.focusedKey, isNull);
    });
  });

  group('TextInputHandler', () {
    LayeredKeyboardEvent spaceEvent() => const LayeredKeyboardEvent(
      type: LayeredKeyboardEventType.keyTap,
      key: KeyBinding(action: KeyboardAction.space()),
      layerName: 'default',
    );

    LayeredKeyboardEvent keyEvent(KeyboardAction action, [String? character]) {
      return LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: action),
        layerName: 'default',
        character: character,
      );
    }

    test('double-space after a cursor jump inserts a normal space', () {
      var now = DateTime(2026, 1, 1);
      final handler = TextInputHandler(
        enableDoubleSpacePeriod: true,
        clock: () => now,
      );
      // First tap anywhere starts the timer.
      final first = handler.applyEvent('', spaceEvent());
      expect(first.text, ' ');
      // The cursor moved away from the first space, so no replacement.
      now = now.add(const Duration(milliseconds: 100));
      final second = handler.applyEvent('a ', spaceEvent(), cursorPosition: 0);
      expect(second.text, ' a ');
      expect(second.cursorPosition, 1);
    });

    test('arrow keys collapsed and with selection', () {
      final handler = TextInputHandler();
      const right = KeyboardAction.arrowRight();
      // Collapsed: moves right by one.
      expect(
        handler
            .applyEvent('hello', keyEvent(right), cursorPosition: 2)
            .cursorPosition,
        3,
      );
      // Collapsed at end: clamps.
      expect(
        handler
            .applyEvent('hello', keyEvent(right), cursorPosition: 5)
            .cursorPosition,
        5,
      );
      // With selection: jumps to end.
      expect(
        handler
            .applyEvent(
              'hello',
              keyEvent(right),
              cursorPosition: 1,
              selectionEnd: 4,
            )
            .cursorPosition,
        4,
      );
    });

    test('vertical navigation and line edges', () {
      final handler = TextInputHandler();
      const text = 'ab\ncdef\ngh';
      // Up from second line preserves column ('e' is column 2 of "cdef").
      expect(
        handler
            .applyEvent(
              text,
              keyEvent(const KeyboardAction.arrowUp()),
              cursorPosition: 5,
            )
            .cursorPosition,
        2,
      );
      // Up on first line goes to 0.
      expect(
        handler
            .applyEvent(
              text,
              keyEvent(const KeyboardAction.arrowUp()),
              cursorPosition: 1,
            )
            .cursorPosition,
        0,
      );
      // Down from first line preserves column.
      expect(
        handler
            .applyEvent(
              text,
              keyEvent(const KeyboardAction.arrowDown()),
              cursorPosition: 1,
            )
            .cursorPosition,
        4,
      );
      // Down on last line goes to end.
      expect(
        handler
            .applyEvent(
              text,
              keyEvent(const KeyboardAction.arrowDown()),
              cursorPosition: 8,
            )
            .cursorPosition,
        text.length,
      );
      // Home/End within a line.
      expect(
        handler
            .applyEvent(
              text,
              keyEvent(const KeyboardAction.home()),
              cursorPosition: 5,
            )
            .cursorPosition,
        3,
      );
      expect(
        handler
            .applyEvent(
              text,
              keyEvent(const KeyboardAction.end()),
              cursorPosition: 4,
            )
            .cursorPosition,
        7,
      );
      // Home at 0 and End with no newline.
      expect(
        handler
            .applyEvent(
              'hello',
              keyEvent(const KeyboardAction.home()),
              cursorPosition: 0,
            )
            .cursorPosition,
        0,
      );
      expect(
        handler
            .applyEvent(
              'hello',
              keyEvent(const KeyboardAction.end()),
              cursorPosition: 2,
            )
            .cursorPosition,
        5,
      );
      // PageUp/PageDown move by pages.
      final manyLines = List.generate(25, (i) => 'l$i').join('\n');
      final pageUp = handler.applyEvent(
        manyLines,
        keyEvent(const KeyboardAction.pageUp()),
        cursorPosition: manyLines.length,
      );
      expect(pageUp.cursorPosition, lessThan(manyLines.length));
      final pageDown = handler.applyEvent(
        manyLines,
        keyEvent(const KeyboardAction.pageDown()),
        cursorPosition: 0,
      );
      expect(pageDown.cursorPosition, greaterThan(0));
    });

    test('non-text actions are no-ops returning cursor', () {
      final handler = TextInputHandler();
      const actions = [
        KeyboardAction.shift(),
        KeyboardAction.capsLock(),
        KeyboardAction.modifier(ModifierType.ctrl),
        KeyboardAction.layerTo('symbols'),
        KeyboardAction.layerMomentary('symbols'),
        KeyboardAction.noop(),
        KeyboardAction.custom('x'),
        KeyboardAction.dismiss(),
      ];
      for (final action in actions) {
        final update = handler.applyEvent(
          'hello',
          keyEvent(action),
          cursorPosition: 2,
        );
        expect(update.text, 'hello', reason: '$action');
        expect(update.cursorPosition, 2, reason: '$action');
      }
    });

    test('invalid selection falls back to end of text', () {
      final handler = TextInputHandler();
      const value = TextEditingValue(
        text: 'hi',
        selection: TextSelection(baseOffset: -1, extentOffset: -1),
      );
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('x')),
        layerName: 'default',
        character: 'x',
      );
      final updated = handler.applyEventToValue(value, event);
      expect(updated.text, 'hix');
    });

    test('applyEventToValue handles keyRepeat like keyTap', () {
      final handler = TextInputHandler();
      const value = TextEditingValue(
        text: 'hi',
        selection: TextSelection.collapsed(offset: 2),
      );
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyRepeat,
        key: KeyBinding(action: KeyboardAction.space()),
        layerName: 'default',
      );
      final updated = handler.applyEventToValue(value, event);
      expect(updated.text, 'hi ');
      expect(updated.selection.baseOffset, 3);
    });

    test('keymap defaultLayer and equality edge cases', () {
      final fallback = KeyboardKeymap(
        name: 'test',
        defaultLayerName: 'missing',
        layers: {'base': KeyboardLayer.rows('base', [])},
      );
      expect(fallback.defaultLayer.name, 'base');
      expect(fallback.layerFor('nope').name, 'base');
    });
  });

  group('Theme copyWith and equality', () {
    const basePopup = KeyboardPopupTheme(
      backgroundColor: Color(0xFF111111),
      textColor: Color(0xFF222222),
      textStyle: TextStyle(fontSize: 12),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      highlightColor: Color(0xFF333333),
      highlightTextColor: Color(0xFF444444),

      backdropBlur: 8.0,
    );

    test('KeyboardPopupTheme copyWith covers every field', () {
      expect(basePopup.copyWith(), basePopup);
      expect(
        basePopup.copyWith(backgroundColor: const Color(0xFFAAAAAA)),
        isNot(basePopup),
      );
      expect(
        basePopup.copyWith(textColor: const Color(0xFFBBBBBB)),
        isNot(basePopup),
      );
      expect(
        basePopup.copyWith(textStyle: const TextStyle(fontSize: 20)),
        isNot(basePopup),
      );
      expect(
        basePopup.copyWith(
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        isNot(basePopup),
      );
      expect(
        basePopup.copyWith(highlightColor: const Color(0xFFCCCCCC)),
        isNot(basePopup),
      );
      expect(
        basePopup.copyWith(highlightTextColor: const Color(0xFFDDDDDD)),
        isNot(basePopup),
      );
      expect(basePopup.copyWith(backdropBlur: 2.0), isNot(basePopup));
    });

    test('KeyboardPopupTheme equality per field and hashCode', () {
      expect(basePopup, basePopup);
      expect(basePopup.hashCode, basePopup.copyWith().hashCode);
      const otherBg = KeyboardPopupTheme(
        backgroundColor: Color(0xFF000000),
        textColor: Color(0xFF222222),
        textStyle: TextStyle(fontSize: 12),
        borderRadius: BorderRadius.all(Radius.circular(4)),
        highlightColor: Color(0xFF333333),
        highlightTextColor: Color(0xFF444444),

        backdropBlur: 8.0,
      );
      const otherHighlightText = KeyboardPopupTheme(
        backgroundColor: Color(0xFF111111),
        textColor: Color(0xFF222222),
        textStyle: TextStyle(fontSize: 12),
        borderRadius: BorderRadius.all(Radius.circular(4)),
        highlightColor: Color(0xFF333333),
        highlightTextColor: Color(0xFF999999),

        backdropBlur: 8.0,
      );
      expect(basePopup, isNot(otherBg));
      expect(basePopup, isNot(otherHighlightText));
      expect(basePopup, isNot(const KeyboardPopupTheme()));
      expect(basePopup, isNot('not a theme'));
    });

    const baseBar = KeyboardModifierBarTheme(
      backgroundColor: Color(0xFF111111),
      chipColor: Color(0xFF222222),
      textColor: Color(0xFF333333),
      textStyle: TextStyle(fontSize: 11),
    );

    test('KeyboardModifierBarTheme copyWith covers every field', () {
      expect(baseBar.copyWith(), baseBar);
      expect(
        baseBar.copyWith(backgroundColor: const Color(0xFFAAAAAA)),
        isNot(baseBar),
      );
      expect(
        baseBar.copyWith(chipColor: const Color(0xFFBBBBBB)),
        isNot(baseBar),
      );
      expect(
        baseBar.copyWith(textColor: const Color(0xFFCCCCCC)),
        isNot(baseBar),
      );
      expect(
        baseBar.copyWith(textStyle: const TextStyle(fontSize: 20)),
        isNot(baseBar),
      );
    });

    test('KeyboardModifierBarTheme equality per field and hashCode', () {
      expect(baseBar, baseBar);
      expect(baseBar.hashCode, baseBar.copyWith().hashCode);
      expect(
        baseBar,
        isNot(const KeyboardModifierBarTheme(chipColor: Color(0xFF222222))),
      );
      expect(baseBar, isNot('not a theme'));
    });

    const baseFocus = KeyboardFocusTheme(
      keyColor: Color(0xFF111111),
      highlightColor: Color(0xFF222222),
      border: BorderSide(color: Color(0xFF333333), width: 2),
      scale: 1.1,
      textStyle: TextStyle(fontSize: 12),
    );

    test('KeyboardFocusTheme copyWith covers every field', () {
      expect(baseFocus.copyWith(), baseFocus);
      expect(
        baseFocus.copyWith(keyColor: const Color(0xFFAAAAAA)),
        isNot(baseFocus),
      );
      expect(
        baseFocus.copyWith(highlightColor: const Color(0xFFBBBBBB)),
        isNot(baseFocus),
      );
      expect(
        baseFocus.copyWith(
          border: const BorderSide(color: Color(0xFF000000), width: 1),
        ),
        isNot(baseFocus),
      );
      expect(baseFocus.copyWith(scale: 2.0), isNot(baseFocus));
      expect(
        baseFocus.copyWith(textStyle: const TextStyle(fontSize: 20)),
        isNot(baseFocus),
      );
    });

    test('KeyboardFocusTheme equality per field and hashCode', () {
      expect(baseFocus, baseFocus);
      expect(baseFocus.hashCode, baseFocus.copyWith().hashCode);
      expect(baseFocus, isNot(const KeyboardFocusTheme()));
      expect(baseFocus, isNot('not a theme'));
    });

    test('KeyboardTheme equality per field and hashCode', () {
      const base = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      expect(base, base);
      expect(base.hashCode, base.copyWith().hashCode);
      final variants = <KeyboardTheme>[
        base.copyWith(backgroundColor: const Color(0xFF000001)),
        base.copyWith(keyColor: const Color(0xFF000002)),
        base.copyWith(keyPressedColor: const Color(0xFF000003)),
        base.copyWith(textColor: const Color(0xFF000004)),
        base.copyWith(actionKeyColor: const Color(0xFF000005)),
        base.copyWith(actionKeyPressedColor: const Color(0xFF000006)),
        base.copyWith(
          keyBorderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
        base.copyWith(keySpacing: 99.0),
        base.copyWith(keyElevation: 99.0),
        base.copyWith(hoverColor: const Color(0xFF000007)),
        base.copyWith(keyTextStyle: const TextStyle(fontSize: 99)),
        base.copyWith(keyPadding: const EdgeInsets.all(99)),
        base.copyWith(keyHeight: 99.0),
        base.copyWith(iconColor: const Color(0xFF000008)),
        base.copyWith(actionIconColor: const Color(0xFF000009)),
        base.copyWith(outerBackgroundColor: const Color(0xFF000010)),
        base.copyWith(popup: const KeyboardPopupTheme()),
        base.copyWith(modifierBar: const KeyboardModifierBarTheme()),
        base.copyWith(focus: const KeyboardFocusTheme()),
      ];
      for (final v in variants) {
        expect(base, isNot(v));
      }
      expect(base, isNot('not a theme'));
    });
  });
}
