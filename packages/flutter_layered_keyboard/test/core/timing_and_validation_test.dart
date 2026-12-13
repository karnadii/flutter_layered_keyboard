import 'package:material_ui/material_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';

import '../controller/apply_event.dart';

void main() {
  group('Timing config', () {
    test('defaults preserve legacy behavior', () {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
      expect(c.shiftLongPressDuration, const Duration(milliseconds: 600));
      expect(c.shiftDoubleTapTimeout, const Duration(milliseconds: 300));
      expect(c.repeatConfig, const KeyboardRepeatConfig());
      expect(c.repeatConfig.initialDelay, const Duration(milliseconds: 300));
      expect(
        c.repeatConfig.intervalForTick(1),
        const Duration(milliseconds: 75),
      );
      expect(
        c.repeatConfig.intervalForTick(10),
        const Duration(milliseconds: 30),
      );
      expect(
        c.repeatConfig.intervalForTick(11),
        const Duration(milliseconds: 30),
      );
      c.dispose();
    });

    test('fake clock controls double-tap window', () {
      var now = DateTime(2026, 1, 1);
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        clock: () => now,
      );
      const shift = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
      KeyboardRuntime.of(c).tapBinding(shift);
      expect(c.isShifted, isTrue);
      now = now.add(const Duration(milliseconds: 200));
      KeyboardRuntime.of(c).tapBinding(shift);
      expect(c.isCapsLocked, isTrue);
      c.dispose();
    });

    test('double-tap outside window does not caps', () {
      var now = DateTime(2026, 1, 1);
      final c = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        clock: () => now,
        shiftDoubleTapTimeout: const Duration(milliseconds: 100),
      );
      const shift = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
      KeyboardRuntime.of(c).tapBinding(shift);
      now = now.add(const Duration(milliseconds: 200));
      KeyboardRuntime.of(c).tapBinding(shift);
      expect(c.isCapsLocked, isFalse);
      expect(c.isShifted, isFalse);
      c.dispose();
    });

    test('custom shiftLongPressDuration fires early', () {
      fakeAsync((async) {
        var now = DateTime(2026, 1, 1);
        final c = LayeredKeyboardController(
          keymap: UsEnKeymap.defaultKeymap,
          shiftLongPressDuration: const Duration(milliseconds: 50),
          clock: () => now,
        );
        const shift = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
        KeyboardRuntime.of(c).pressBinding(shift);
        now = now.add(const Duration(milliseconds: 120));
        async.elapse(const Duration(milliseconds: 120));
        expect(c.isCapsLocked, isTrue);
        KeyboardRuntime.of(c).releaseBinding(shift);
        c.dispose();
      });
    });
  });

  group('Text handling', () {
    test('OOB cursor clamped, reversed normalized', () {
      final h = TextInputHandler();
      const ev = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
        layerName: 'default',
        character: 'x',
      );
      expect(h.applyEvent('hi', ev, cursorPosition: 100).text, 'hix');
      expect(h.applyEvent('hi', ev, cursorPosition: -5).text, 'xhi');
      final r = h.applyEvent('hello', ev, cursorPosition: 4, selectionEnd: 1);
      expect(r.text, 'hxo');
      expect(r.cursorPosition, 2);
    });

    test('backspace deletes grapheme cluster', () {
      final h = TextInputHandler();
      const ev = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.backspace()),
        layerName: 'default',
      );
      final r1 = h.applyEvent('a👨‍👩‍👧‍👦', ev);
      expect(r1.text, 'a');
      final r2 = h.applyEvent('🇮🇩', ev);
      expect(r2.text, '');
    });

    test('composing is adjusted by edits and preserved on move', () {
      final h = TextInputHandler();
      const charEv = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
        layerName: 'default',
        character: 'x',
      );
      const leftEv = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.arrowLeft()),
        layerName: 'default',
      );
      const value = TextEditingValue(
        text: 'hi',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      // Typing at the end of the composing word extends it, instead of
      // clearing composing on every change.
      final changed = h.applyEventToValue(value, charEv);
      expect(changed.text, 'hix');
      expect(changed.composing, const TextRange(start: 0, end: 3));
      final moved = h.applyEventToValue(value, leftEv);
      expect(moved.composing, value.composing);
      // An edit that overlaps the composing range still clears it.
      const inside = TextEditingValue(
        text: 'hi',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 2),
      );
      expect(h.applyEventToValue(inside, charEv).composing, TextRange.empty);
    });

    test('tabSize clamped 1..8', () {
      expect(TextInputHandler(tabSize: 0).tabSize, 1);
      expect(TextInputHandler(tabSize: 100).tabSize, 8);
      expect(TextInputHandler(tabSize: 2).tabSize, 2);
    });
  });

  group('Validation', () {
    test('empty keymap throws clear StateError', () {
      const km = KeyboardKeymap(
        name: 'empty',
        layers: {},
        defaultLayerName: 'default',
      );
      expect(() => km.defaultLayer, throwsStateError);
    });

    test('unknown LayerTo ignored', () {
      final c = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
      const bad = KeyBinding(
        action: KeyboardAction.layerTo('nope'),
        label: 'bad',
      );
      KeyboardRuntime.of(c).tapBinding(bad);
      expect(c.currentLayerName, 'default');
      c.dispose();
    });

    test('row spans and gaps assert a positive width', () {
      final zero = double.parse('0');
      expect(
        () => RowSpan(const KeyBinding.noop(), zero),
        throwsA(isA<AssertionError>()),
      );
      expect(() => RowGap(flex: zero), throwsA(isA<AssertionError>()));
    });
  });

  group('Popup geometry edges', () {
    test('oversize popup pinned, no clamp throw', () {
      final g = PopupGeometry(
        keySize: const Size(36, 52),
        keyGlobalOffset: const Offset(10, 5),
        screenWidth: 200,
        screenHeight: 400,
        itemCount: 30,
      );
      expect(() => g.leftPosition, returnsNormally);
      expect(g.leftPosition, 8.0);
      expect(g.topPosition, greaterThanOrEqualTo(8.0));
      expect(g.popupWidth, lessThanOrEqualTo(200 - 16 + 0.01));
    });
  });

  group('Semantics + focus', () {
    testWidgets('keys expose button semantics with tap', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();
      // Assert the resolved, merged semantics tree rather than raw Semantics
      // widget properties: that is what an accessibility service actually sees.
      final aFinder = find.semantics.byLabel('a');
      expect(aFinder, findsOneWidget);
      final node = aFinder.evaluate().single;
      expect(node.label, 'a');
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('shift change updates label without parent rebuild hack', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LayeredKeyboard(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('a'), findsWidgets);
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      await tester.pump();
      expect(find.text('A'), findsWidgets);
    });
  });
}
