import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

Keymap _keymap() => Keymap(
  name: 'marks',
  defaultLayerName: 'default',
  layouts: const [
    KeyboardLayout(
      'main',
      RowNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(KeySlot('b'), 1),
        LayoutChild.flex(SensorSlot('pad'), 1),
      ]),
    ),
  ],
  sensors: const {'pad': DPadSensor()},
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'main',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
      },
      sensorBindings: const {'pad': DirectionBinding.arrows()},
    ),
  ],
);

Future<KeyboardHarness> _pump(
  WidgetTester tester, {
  KeyMarks? marks,
  KeyboardInteraction interaction = KeyboardInteraction.typing,
  KeyboardTheme? theme,
  bool enableFocusNavigation = false,
  KeyboardStrings? strings,
}) async {
  final controller = LayeredKeyboardController(keymap: _keymap());
  addTearDown(controller.dispose);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: theme ?? KeyboardTheme.materialLight,
      feedback: KeyboardFeedback.none,
      interaction: interaction,
      marks: marks,
      strings: strings,
      behavior: KeyboardBehavior(enableFocusNavigation: enableFocusNavigation),
    ),
  );
  return KeyboardHarness(controller);
}

/// The keycap decoration of the key showing [label].
BoxDecoration _keycapDecoration(WidgetTester tester, String label) {
  final key = find.ancestor(
    of: find.text(label),
    matching: find.byType(LayeredKeyboardKey),
  );
  final container = tester.widget<AnimatedContainer>(
    find.descendant(of: key, matching: find.byType(AnimatedContainer)).first,
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  group('KeyMarks', () {
    test('marks are set, replaced and removed by slot id', () {
      final marks = KeyMarks();
      var notifications = 0;
      marks.addListener(() => notifications++);
      addTearDown(marks.dispose);

      expect(marks['a'], isNull);
      marks['a'] = const KeyMark.success();
      expect(marks['a'], const KeyMark.success());
      expect(notifications, 1);

      marks['b'] = const KeyMark.warning();
      marks.setAll({'c': const KeyMark.selected()});
      expect(marks.all, {'c': const KeyMark.selected()});
      expect(notifications, 3);

      marks['c'] = null;
      expect(marks.all, isEmpty);
      marks['d'] = const KeyMark.muted();
      marks.clear();
      expect(marks.all, isEmpty);
      expect(notifications, 6);
      expect(
        () => marks.all['x'] = const KeyMark.muted(),
        throwsUnsupportedError,
      );
    });

    test('the presets set their kind and leave the style null', () {
      expect(const KeyMark.selected().kind, KeyMarkKind.selected);
      expect(const KeyMark.success().kind, KeyMarkKind.success);
      expect(const KeyMark.warning().kind, KeyMarkKind.warning);
      expect(const KeyMark.muted().kind, KeyMarkKind.muted);
      expect(const KeyMark.success().style, isNull);
    });
  });

  group('mark theme', () {
    test('every preset and factory carries mark defaults', () {
      for (final theme in [
        KeyboardTheme.materialLight,
        KeyboardTheme.materialDark,
        KeyboardTheme.iosLight,
        KeyboardTheme.iosDark,
        KeyboardTheme.windowsLight,
        KeyboardTheme.windowsDark,
      ]) {
        expect(theme.mark, isNotNull);
        expect(
          theme.effectiveMark.styleFor(KeyMarkKind.selected).border!.color,
          theme.primaryKeyColor,
        );
        expect(
          theme.effectiveMark.styleFor(KeyMarkKind.success).border,
          isNotNull,
        );
        expect(
          theme.effectiveMark.styleFor(KeyMarkKind.warning).border,
          isNotNull,
        );
        expect(
          theme.effectiveMark.styleFor(KeyMarkKind.muted).color!.a,
          closeTo(0.5, 0.01),
        );
      }

      final seeded = KeyboardTheme.fromSeed(seedColor: const Color(0xFF336699));
      expect(seeded.mark, isNotNull);
      expect(seeded.effectiveMark.selected.border, isNotNull);

      final paletted = KeyboardTheme.fromPalette(
        primary: const Color(0xFF336699),
        onPrimary: const Color(0xFFFFFFFF),
        surface: const Color(0xFFEEEEEE),
        surfaceContainer: const Color(0xFFDDDDDD),
        keySurface: const Color(0xFFFFFFFF),
        onSurface: const Color(0xFF111111),
      );
      expect(paletted.mark!.selected.border!.color, const Color(0xFF336699));

      final bare = paletted.copyWith(mark: null);
      expect(bare.effectiveMark.selected.border, isNotNull);
    });

    test('copyWith and lerp carry the mark theme', () {
      const replacement = KeyStyle(color: Color(0xFF123456));
      final copied = KeyboardTheme.materialLight.copyWith(
        mark: KeyboardTheme.materialLight.mark!.copyWith(muted: replacement),
      );
      expect(copied.mark!.muted, replacement);

      final lerped = KeyboardTheme.lerp(
        KeyboardTheme.materialLight,
        KeyboardTheme.materialDark,
        0.5,
      );
      expect(lerped.mark, isNotNull);
      expect(lerped.mark!.selected.border, isNotNull);
    });
  });

  group('marked keys', () {
    testWidgets('a mark paints without moving or retargeting the key', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final before = tester.getCenter(find.text('a'));
      final beforeSize = tester.getSize(find.text('a'));

      final marks = KeyMarks({'a': const KeyMark.success()});
      addTearDown(marks.dispose);
      await _pump(tester, marks: marks);

      expect(tester.getCenter(find.text('a')), before);
      expect(tester.getSize(find.text('a')), beforeSize);

      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      expect(harness.controller.pressedBindings.value, isEmpty);
    });

    testWidgets('the mark label is appended to the spoken label', (
      tester,
    ) async {
      final marks = KeyMarks({'a': const KeyMark.success()});
      addTearDown(marks.dispose);
      final handle = tester.ensureSemantics();
      await _pump(tester, marks: marks);

      final data = tester.getSemantics(find.text('a')).getSemanticsData();
      expect(data.label, 'a, tested');
      handle.dispose();
    });

    testWidgets('a preset mark is spoken through the keyboard strings', (
      tester,
    ) async {
      final marks = KeyMarks({
        'a': const KeyMark.success(),
        'pad': const KeyMark.warning(),
      });
      addTearDown(marks.dispose);
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        marks: marks,
        strings: const KeyboardStrings(tested: 'essayé', warning: 'alerte'),
      );

      final data = tester.getSemantics(find.text('a')).getSemanticsData();
      expect(data.label, 'a, essayé');
      expect(find.bySemanticsLabel(RegExp('alerte')), findsWidgets);
      handle.dispose();
    });

    testWidgets('an explicit mark label wins over the keyboard strings', (
      tester,
    ) async {
      final marks = KeyMarks({
        'a': const KeyMark(
          kind: KeyMarkKind.success,
          semanticLabel: 'passed-check',
        ),
      });
      addTearDown(marks.dispose);
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        marks: marks,
        strings: const KeyboardStrings(tested: 'essayé'),
      );

      final data = tester.getSemantics(find.text('a')).getSemanticsData();
      expect(data.label, 'a, passed-check');
      handle.dispose();
    });

    testWidgets('the badge sits in a quarter-size square', (tester) async {
      final marks = KeyMarks({
        'a': const KeyMark(
          badge: SizedBox(key: ValueKey('badge')),
          semanticLabel: 'badged',
        ),
      });
      addTearDown(marks.dispose);
      await _pump(tester, marks: marks);

      final badgeSize = tester.getSize(find.byKey(const ValueKey('badge')));
      expect(badgeSize.width, badgeSize.height);
      expect(badgeSize.width, greaterThan(0));
      expect(badgeSize.width, lessThan(20));
    });

    testWidgets('the mark sits under the pressed look', (tester) async {
      final marks = KeyMarks({
        'a': const KeyMark(
          style: KeyStyle(
            color: Color(0xFFFF0000),
            pressedColor: Color(0xFF0000FF),
          ),
        ),
      });
      addTearDown(marks.dispose);
      final harness = await _pump(tester, marks: marks);

      expect(
        _keycapDecoration(tester, 'a').color,
        const Color(0xFFFF0000),
        reason: 'the mark tints the resting key',
      );

      harness.controller.pressKey('a');
      await tester.pumpAndSettle();
      expect(
        _keycapDecoration(tester, 'a').color,
        const Color(0xFF0000FF),
        reason: 'the pressed look wins over the mark',
      );
      harness.controller.releaseKey('a');
    });

    testWidgets('the focus ring sits over the mark', (tester) async {
      final marks = KeyMarks({'a': const KeyMark.success()});
      addTearDown(marks.dispose);
      await _pump(
        tester,
        marks: marks,
        theme: KeyboardTheme.iosLight,
        enableFocusNavigation: true,
      );

      expect(
        _keycapDecoration(tester, 'a').border!.top.color,
        const Color(0xFF34C759),
      );

      Focus.of(tester.element(find.text('a'))).requestFocus();
      await tester.pumpAndSettle();
      expect(
        _keycapDecoration(tester, 'a').border!.top.color,
        const Color(0xFF007AFF),
        reason: 'the iOS focus border wins over the mark border',
      );
    });

    testWidgets('marks work in display mode', (tester) async {
      final marks = KeyMarks({'a': const KeyMark.success()});
      addTearDown(marks.dispose);
      final harness = await _pump(
        tester,
        marks: marks,
        interaction: KeyboardInteraction.display,
      );

      expect(
        _keycapDecoration(tester, 'a').border!.top.color,
        const Color(0xFF1E8E3E),
      );

      harness.controller.showPressed('a', isPressed: true);
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeyIds.value, {'a'});
      expect(harness.events, isEmpty);
    });

    testWidgets('marks work on sensors', (tester) async {
      final marks = KeyMarks({'pad': const KeyMark.warning()});
      addTearDown(marks.dispose);
      final handle = tester.ensureSemantics();
      await _pump(tester, marks: marks);

      expect(find.bySemanticsLabel(RegExp('warning')), findsWidgets);
      handle.dispose();
    });
  });

  testWidgets('a mark rebuilds the key it is on and no other', (tester) async {
    final marks = KeyMarks();
    addTearDown(marks.dispose);
    await _pump(tester, marks: marks);
    final rebuilt = <String>[];
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget case LayeredKeyboardKey(:final slotId?)) {
        rebuilt.add(slotId);
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    marks['a'] = const KeyMark.success();
    await tester.pump();
    marks['a'] = const KeyMark.success();
    await tester.pump();
    marks.setAll({'a': const KeyMark.success(), 'b': const KeyMark.warning()});
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, ['a', 'b']);
  });
}
