import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_node.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

void main() {
  group('UsEnKeymap', () {
    test('validates', () {
      expect(UsEnKeymap.standard.validate, returnsNormally);
    });

    test(
      'standard has no emoji key, and build(hasEmojiKey: true) adds one',
      () {
        expect(UsEnKeymap.build(hasEmojiKey: true).validate, returnsNormally);
        bool hasEmojiKey(Keymap keymap) => keymap
            .layer('default')!
            .bindings
            .values
            .any((binding) => binding.fallThroughId == 'emoji');
        expect(hasEmojiKey(UsEnKeymap.standard), isFalse);
        expect(hasEmojiKey(UsEnKeymap.build(hasEmojiKey: true)), isTrue);
        final emoji = UsEnKeymap.build(hasEmojiKey: true)
            .layer('default')!
            .bindings
            .values
            .firstWhere((binding) => binding.fallThroughId == 'emoji');
        expect(
          emoji.action,
          const KeyboardAction.openPanel(KeyboardPanelIds.emoji),
        );
      },
    );

    test('build takes the pointing stick\'s sensor and binding', () {
      const sensor = PointingStickSensor(semanticLabel: 'Stick');
      final keymap = UsEnKeymap.build(
        pointingStick: PointingStickPlacement.ghvb,
        pointingStickSensor: sensor,
        pointingStickBinding: const MotionBinding.mouse(),
      );

      expect(keymap.validate, returnsNormally);
      expect(keymap.sensors[UsEnKeymap.pointingStickId], same(sensor));
      expect(
        keymap.defaultLayer.sensorBindings[UsEnKeymap.pointingStickId],
        const MotionBinding.mouse(),
      );
    });

    test('build(hasNumberRow: true) puts the digit row above the letters', () {
      final keymap = UsEnKeymap.build(hasNumberRow: true, hasEmojiKey: true);
      expect(keymap.validate, returnsNormally);

      final layer = keymap.layer('default')!;
      final digits = [
        for (var column = 0; column < 10; column++)
          layer.bindings['auto:0:$column']?.label,
      ];
      expect(digits, ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']);

      // The letters move one row down, unchanged.
      expect(layer.bindings['auto:1:0']?.label, 'q');
      expect(
        layer.bindings.length,
        UsEnKeymap.build(hasEmojiKey: true).layer('default')!.bindings.length +
            10,
      );

      // The digit keys are the symbols layer's own top row, so a digit
      // keeps its alternates across layers.
      for (var column = 0; column < 10; column++) {
        expect(layer.bindings['auto:0:$column'], UsEnKeymap.numberRow[column]);
      }

      // The other layers are the emoji keymap's.
      for (final name in ['symbols', 'symbolsAlt', 'numbers']) {
        expect(
          keymap.layer(name),
          UsEnKeymap.build(hasEmojiKey: true).layer(name),
          reason: '$name changed',
        );
      }
      expect(
        layer.bindings.values.map((binding) => binding.fallThroughId),
        contains('emoji'),
      );
    });

    test(
      'build(hasNumberRow: true) without the emoji key keeps the wide spacebar',
      () {
        final keymap = UsEnKeymap.build(hasNumberRow: true, hasEmojiKey: false);
        expect(keymap.validate, returnsNormally);

        final layer = keymap.layer('default')!;
        expect(
          layer.bindings.values.map((binding) => binding.fallThroughId),
          isNot(contains('emoji')),
        );
        expect(layer.bindings['auto:0:0']?.label, '1');
        expect(layer.bindings['auto:1:0']?.label, 'q');
        expect(
          layer.bindings.length,
          UsEnKeymap.standard.layer('default')!.bindings.length + 10,
        );
      },
    );

    testWidgets('the number row paints above the letters', (tester) async {
      await pumpKeymap(tester, UsEnKeymap.build(hasNumberRow: true));

      final one = tester.getRect(find.text('1').first);
      final zero = tester.getRect(find.text('0').first);
      final q = tester.getRect(find.text('q').first);
      expect(one.top, lessThan(q.top));
      expect(zero.top, one.top);
      expect(zero.left, greaterThan(one.left));
    });

    test('the first alternate is the one hinted in the corner', () {
      final bindings = UsEnKeymap.standard
          .layer('symbols')!
          .bindings
          .values
          .toList();
      KeyBinding key(String label) =>
          bindings.firstWhere((binding) => binding.label == label);

      // The corner hint is the first alternate, so it must be the default
      // choice of the reference layout, not a rarely used one.
      expect(key('(').alternates.first.label, '<');
      expect(key(')').alternates.first.label, '>');
      expect(key('"').alternates.first.label, '„');
      expect(key("'").alternates.first.label, '‚');
      expect(key('_').alternates.first.label, '%');
    });

    test('the letters layer hints match the Gboard symbol rows', () {
      final bindings = UsEnKeymap.standard
          .layer('default')!
          .bindings
          .values
          .toList();
      String? firstAlt(String label) => bindings
          .firstWhere((binding) => binding.label == label)
          .alternates
          .firstOrNull
          ?.label;

      expect(firstAlt('a'), '@');
      expect(firstAlt('s'), '#');
      expect(firstAlt('d'), '\$');
      expect(firstAlt('f'), '_');
      expect(firstAlt('g'), '&');
      expect(firstAlt('h'), '-');
      expect(firstAlt('j'), '+');
      expect(firstAlt('k'), '(');
      expect(firstAlt('l'), ')');
      expect(firstAlt('z'), '*');
      expect(firstAlt('x'), '"');
      expect(firstAlt('c'), "'");
      expect(firstAlt('v'), ':');
      expect(firstAlt('b'), ';');
      expect(firstAlt('n'), '!');
      expect(firstAlt('m'), '?');
    });

    test('symbolsAlt places pilcrow primary with section sign alternate', () {
      final bindings = UsEnKeymap.standard
          .layer('symbolsAlt')!
          .bindings
          .values
          .toList();
      final pilcrow = bindings.firstWhere((binding) => binding.label == '¶');
      expect(pilcrow.alternates.first.label, '§');
    });

    test('letters hold the accents current Gboard shows', () {
      final bindings = UsEnKeymap.standard
          .layer('default')!
          .bindings
          .values
          .toList();
      List<String?> alternatesOf(String label) => [
        for (final alternate
            in bindings
                .firstWhere((binding) => binding.label == label)
                .alternates)
          alternate.label,
      ];

      expect(alternatesOf('a'), contains('ą'));
      expect(alternatesOf('e'), contains('ě'));
      expect(alternatesOf('i'), contains('ı'));
      expect(alternatesOf('u'), containsAll(['ų', 'ů']));
      expect(alternatesOf('s'), containsAll(['ş', 'ș']));
      expect(alternatesOf('n'), contains('ň'));
      expect(alternatesOf('c'), contains('ĉ'));
      expect(alternatesOf('y'), contains('ŷ'));
      expect(alternatesOf('d'), contains('ď'));
    });

    test('the period key offers the punctuation panel', () {
      final period = UsEnKeymap.standard
          .layer('default')!
          .bindings
          .values
          .firstWhere((binding) => binding.label == '.');
      final labels = [
        for (final alternate in period.alternates) alternate.label,
      ];

      // … leads, so Shift keeps typing it, then the AOSP panel follows.
      expect(labels.first, '…');
      expect(
        period.resolveTapAction(isShifted: true),
        const KeyboardAction.character('…'),
      );
      expect(
        labels,
        containsAll([
          '!',
          '?',
          ',',
          '#',
          '(',
          ')',
          '/',
          ';',
          '\'',
          '@',
          ':',
          '-',
          '"',
          '+',
          '%',
          '&',
        ]),
      );
    });

    test('angle and symbol keys hold their reference alternates', () {
      final keymap = UsEnKeymap.standard;
      List<String?> alternatesOf(String layer, String label) => [
        for (final alternate
            in keymap
                .layer(layer)!
                .bindings
                .values
                .firstWhere((binding) => binding.label == label)
                .alternates)
          alternate.label,
      ];

      expect(alternatesOf('symbolsAlt', '<'), ['‹', '≤', '«']);
      expect(alternatesOf('symbolsAlt', '>'), ['›', '≥', '»']);
      expect(
        alternatesOf('symbolsAlt', '•'),
        containsAll(['\u25E6', '\u2023', '\u2661']),
      );
      expect(
        alternatesOf('symbolsAlt', '✓'),
        containsAll(['\u2714', '\u2717', '\u2606', '\u2605']),
      );
      expect(
        alternatesOf('symbolsAlt', '='),
        containsAll(['≤', '≥', '\u2206']),
      );
      expect(alternatesOf('symbolsAlt', '%'), containsAll(['‰', '\u2105']));
      expect(alternatesOf('symbols', '0'), ['ⁿ', '∅']);
      expect(alternatesOf('numbers', '%'), containsAll(['‰', '\u2105']));
    });

    test('the numbers layer has a scrollable operator strip', () {
      final keymap = UsEnKeymap.standard;
      final layout = keymap.layoutFor('numbers')!;
      final strip = walkLayout(layout.root).whereType<ScrollNode>().single;

      expect(strip.id, 'numbers.operators');
      expect(strip.axis, Axis.vertical);

      final bindings = keymap.layer('numbers')!.bindings;
      final labels = [
        for (final slot in strip.children.whereType<KeySlot>())
          bindings[slot.id]!.label,
      ];
      expect(labels.take(4), ['+', '-', '*', '/']);
      expect(
        labels.length,
        greaterThan(strip.visibleUnits),
        reason: 'the strip has more operators than it shows',
      );
      expect(bindings['space']?.action, const KeyboardAction.space());
    });

    testWidgets('all numbers bottom-row keys fit within keyboard width', (
      tester,
    ) async {
      final harness = await pumpKeymap(tester, UsEnKeymap.standard);
      harness.controller.switchLayer('numbers');
      await tester.pumpAndSettle();

      final bodyRect = tester.getRect(find.byType(KeyboardBody));
      for (final label in ['ABC', ',', '!?#', '0', '=', '.']) {
        final rect = tester.getRect(find.text(label).last);
        expect(
          rect.left,
          greaterThanOrEqualTo(bodyRect.left),
          reason: '$label clipped on left',
        );
        expect(
          rect.right,
          lessThanOrEqualTo(bodyRect.right),
          reason: '$label clipped on right',
        );
      }
      final enterRect = tester.getRect(find.byIcon(KeyboardIcons.enter));
      expect(enterRect.left, greaterThanOrEqualTo(bodyRect.left));
      expect(enterRect.right, lessThanOrEqualTo(bodyRect.right));
    });

    testWidgets('dragging the operator strip scrolls it', (tester) async {
      final harness = await pumpKeymap(tester, UsEnKeymap.standard);
      harness.controller.switchLayer('numbers');
      await tester.pumpAndSettle();

      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(KeyboardScrollStrip),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(position.pixels, 0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('+')),
      );
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();

      expect(position.pixels, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
