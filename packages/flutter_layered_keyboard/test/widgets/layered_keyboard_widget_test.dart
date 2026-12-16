import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';

class _ConstantHalfCurve extends Curve {
  const _ConstantHalfCurve();

  @override
  double transform(double t) => t == 0 || t == 1 ? t : 0.5;
}

void main() {
  group('keyboard width', () {
    Future<void> checkWidth(
      WidgetTester tester, {
      double? parentWidth,
      bool unbounded = false,
      double? widgetWidth,
      required double expectedBody,
      required double expectedScale,
    }) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      Widget keyboard = LayeredKeyboard(
        controller: controller,
        sizing: KeyboardSizing.stretched(width: widgetWidth),
      );
      if (unbounded) {
        keyboard = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: keyboard,
        );
      } else if (parentWidth != null) {
        keyboard = SizedBox(width: parentWidth, height: 400, child: keyboard);
      }
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: keyboard)));
      await tester.pumpAndSettle();

      final body = tester.getSize(
        find.byKey(const ValueKey('layered-keyboard-body')),
      );
      expect(body.width, closeTo(expectedBody, 1.0));
      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope).first,
      );
      expect(scope.scaleFactor, closeTo(expectedScale, 0.001));
    }

    testWidgets('minWidth greater than maxWidth does not throw', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              sizing: const KeyboardSizing.stretched(
                minWidth: 500,
                maxWidth: 300,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final body = tester.getSize(
        find.byKey(const ValueKey('layered-keyboard-body')),
      );
      expect(body.width, greaterThan(0));
    });

    testWidgets(
      'bounded constraints limit a larger width',
      (tester) => checkWidth(
        tester,
        parentWidth: 500,
        widgetWidth: 650,
        expectedBody: 500,
        expectedScale: 1.25,
      ),
    );

    testWidgets(
      'width wins over a larger bounded parent',
      (tester) => checkWidth(
        tester,
        parentWidth: 1000,
        widgetWidth: 450,
        expectedBody: 450,
        expectedScale: 1.125,
      ),
    );

    testWidgets('scale stops at minScale and width at maxWidth', (
      tester,
    ) async {
      await checkWidth(
        tester,
        parentWidth: 1000,
        widgetWidth: 200,
        expectedBody: 200,
        expectedScale: 0.85,
      );
      await checkWidth(
        tester,
        unbounded: true,
        widgetWidth: 2000,
        expectedBody: 960,
        expectedScale: 1.4,
      );
    });

    testWidgets('without a width it fills bounded constraints', (tester) async {
      final previousSize = tester.view.physicalSize;
      tester.view.physicalSize = const Size(3000, 2400);
      await tester.pump();
      addTearDown(() => tester.view.physicalSize = previousSize);
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1000,
              height: 400,
              child: LayeredKeyboard(
                controller: controller,
                sizing: const KeyboardSizing.stretched(maxWidth: 1000),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final body = tester.getSize(
        find.byKey(const ValueKey('layered-keyboard-body')),
      );
      expect(body.width, 1000);
    });
  });

  group('momentary layer edge cases', () {
    test('holding two different momentary keys uses last layer', () {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);

      const symKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '?123',
      );
      const navKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbolsAlt'),
        label: 'Nav',
      );

      KeyboardRuntime.of(controller).pressBinding(symKey);
      expect(controller.currentLayerName, 'symbols');

      KeyboardRuntime.of(controller).pressBinding(navKey);
      expect(controller.currentLayerName, 'symbolsAlt');

      KeyboardRuntime.of(controller).releaseBinding(symKey);
      expect(controller.currentLayerName, 'symbolsAlt');

      KeyboardRuntime.of(controller).releaseBinding(navKey);
      expect(controller.currentLayerName, 'default');

      controller.dispose();
    });

    test('duplicate keyDown does not double-count momentary layer', () {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);

      const symKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '?123',
      );

      KeyboardRuntime.of(controller).pressBinding(symKey);
      KeyboardRuntime.of(controller).pressBinding(symKey); // duplicate
      expect(controller.currentLayerName, 'symbols');

      KeyboardRuntime.of(controller).releaseBinding(symKey);
      expect(controller.currentLayerName, 'default');

      controller.dispose();
    });
  });

  group('long press event', () {
    test('long press event is emitted for keys without alternates', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );

      const key = KeyBinding(
        action: KeyboardAction.custom('my_action'),
        label: 'Custom',
      );

      KeyboardRuntime.of(controller).longPressBinding(key);

      expect(events.length, 1);
      expect(events[0].type, LayeredKeyboardEventType.keyLongPress);
      expect(events[0].binding, key);

      controller.dispose();
    });

    test('long press event type exists in enum', () {
      expect(
        LayeredKeyboardEventType.values,
        contains(LayeredKeyboardEventType.keyLongPress),
      );
    });
  });

  group('KeyboardPopupTheme', () {
    test('effectivePopup returns sub-theme values', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        popup: KeyboardPopupTheme(
          backgroundColor: Color(0xFF111111),
          textColor: Color(0xFF222222),
        ),
      );

      expect(theme.effectivePopup.backgroundColor, const Color(0xFF111111));
      expect(theme.effectivePopup.textColor, const Color(0xFF222222));
      expect(theme.effectivePopup.borderRadius, isNotNull);
    });

    test('effectivePopup defaults when no sub-theme', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );

      expect(theme.effectivePopup.backgroundColor, const Color(0xFFE0E0E0));
      expect(theme.effectivePopup.textColor, const Color(0xFF000000));
      expect(theme.effectivePopup.borderRadius, isNotNull);
    });

    test('KeyboardPopupTheme copyWith', () {
      const popup = KeyboardPopupTheme(backgroundColor: Color(0xFF111111));
      final copy = popup.copyWith(textColor: const Color(0xFF222222));
      expect(copy.backgroundColor, const Color(0xFF111111));
      expect(copy.textColor, const Color(0xFF222222));
    });

    test('KeyboardPopupTheme equality', () {
      const a = KeyboardPopupTheme(backgroundColor: Color(0xFF111111));
      const b = KeyboardPopupTheme(backgroundColor: Color(0xFF111111));
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });
  });

  group('KeyboardFocusTheme', () {
    test('defaults from empty KeyboardTheme', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );

      expect(theme.effectiveFocus.scale, 1.0);
      // Intentional contract change: focused keys use a 0.7-alpha pressed color.
      expect(
        theme.effectiveFocus.keyColor,
        const Color(0xFFC0C0C0).withValues(alpha: 0.7),
      );
      expect(theme.effectiveFocus.border, isNull);
    });

    test('from sub-theme', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        focus: KeyboardFocusTheme(
          keyColor: Color(0xFF333333),
          scale: 1.1,
          border: BorderSide(color: Color(0xFF000000), width: 2),
        ),
      );

      expect(theme.effectiveFocus.keyColor, const Color(0xFF333333));
      expect(theme.effectiveFocus.scale, 1.1);
      expect(
        theme.effectiveFocus.border,
        const BorderSide(color: Color(0xFF000000), width: 2),
      );
    });

    test('sub-theme fully replaces defaults', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        focus: KeyboardFocusTheme(keyColor: Color(0xFF444444), scale: 1.2),
      );

      expect(theme.effectiveFocus.keyColor, const Color(0xFF444444));
      expect(theme.effectiveFocus.scale, 1.2);
    });

    test('KeyboardFocusTheme copyWith', () {
      const focus = KeyboardFocusTheme(scale: 1.1);
      final copy = focus.copyWith(keyColor: const Color(0xFF333333));
      expect(copy.scale, 1.1);
      expect(copy.keyColor, const Color(0xFF333333));
    });

    test('KeyboardFocusTheme equality', () {
      const a = KeyboardFocusTheme(scale: 1.1, keyColor: Color(0xFF333333));
      const b = KeyboardFocusTheme(scale: 1.1, keyColor: Color(0xFF333333));
      expect(a, equals(b));
    });
  });

  group('KeyboardTheme copyWith with sub-themes', () {
    test('preserves sub-themes', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        focus: KeyboardFocusTheme(scale: 1.2),
      );
      final copy = theme.copyWith(textColor: const Color(0xFF333333));
      expect(copy.focus?.scale, 1.2);
      expect(copy.textColor, const Color(0xFF333333));
    });

    test('replaces sub-themes', () {
      const theme = KeyboardTheme(
        board: KeyboardBoardTheme(backgroundColor: Color(0xFFFFFFFF)),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
        focus: KeyboardFocusTheme(scale: 1.2),
      );
      final copy = theme.copyWith(focus: const KeyboardFocusTheme(scale: 1.5));
      expect(copy.effectiveFocus.scale, 1.5);
    });
  });

  group('KeyBinding.copyWith', () {
    test('copies all fields', () {
      const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
      final copy = key.copyWith(label: 'A');
      expect(copy.label, 'A');
      expect((copy.action as CharacterAction).character, 'a');
    });

    test('preserves original when no changes', () {
      const key = KeyBinding(action: KeyboardAction.character('b'), label: 'b');
      final copy = key.copyWith();
      expect(copy.action, key.action);
      expect(copy.label, key.label);
    });
  });

  group('KeyboardTheme with sub-themes', () {
    test('material presets have no focus sub-theme (uses flat fields)', () {
      for (final theme in <KeyboardTheme>[
        KeyboardTheme.materialLight,
        KeyboardTheme.materialDark,
      ]) {
        expect(theme.focus, isNull);
        // effectiveFocus should still work
        expect(theme.effectiveFocus.scale, 1.0);
      }
    });

    test('derived Material themes carry a focus sub-theme', () {
      final fromSeed = KeyboardTheme.fromSeed(
        seedColor: const Color(0xFF6750A4),
        brightness: Brightness.dark,
      );
      expect(fromSeed.focus, isNotNull);
      expect(fromSeed.focus?.scale, 1.05);
    });
  });
  group('LayeredKeyboard lifecycle', () {
    testWidgets('swapping controllers clears pressed keys', (tester) async {
      final first = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      final second = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final qKey = UsEnKeymap.standard
          .layerFor('default')
          .bindings
          .values
          .firstWhere(
            (key) => key.action == const KeyboardAction.character('q'),
          );
      await tester.pumpWidget(
        MaterialApp(home: LayeredKeyboard(controller: first)),
      );
      await tester.pump();
      KeyboardRuntime.of(first).pressBinding(qKey);
      KeyboardRuntime.of(first).focusedBinding = qKey;
      await tester.pump();
      expect(
        tester
            .widget<LayeredKeyboardScope>(find.byType(LayeredKeyboardScope))
            .pressedBindings!
            .value,
        contains(qKey),
      );

      await tester.pumpWidget(
        MaterialApp(home: LayeredKeyboard(controller: second)),
      );
      await tester.pump();
      expect(first.focusedBinding, isNull);
      expect(
        tester
            .widget<LayeredKeyboardScope>(find.byType(LayeredKeyboardScope))
            .pressedBindings!
            .value,
        isEmpty,
      );
    });

    testWidgets('changing showCurve rebuilds the curved animation', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      Widget build({required bool visible, required Curve curve}) =>
          MaterialApp(
            home: LayeredKeyboard(
              controller: controller,
              isVisible: visible,
              theme: KeyboardTheme.materialLight.copyWith(
                motion: KeyboardMotionTheme(showCurve: curve),
              ),
            ),
          );
      await tester.pumpWidget(build(visible: false, curve: Curves.linear));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        build(visible: true, curve: const _ConstantHalfCurve()),
      );
      await tester.pump(const Duration(milliseconds: 60));

      final align = tester.widget<Align>(
        find.byWidgetPredicate(
          (w) => w is Align && w.alignment == Alignment.bottomCenter,
        ),
      );
      expect(align.heightFactor, closeTo(0.5, 0.02));
    });
  });

  group('explicit height', () {
    Keymap fourRowKeymap() => Keymap(
      name: 'FourRows',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          for (var r = 0; r < 4; r++)
            [
              KeyBinding(
                action: KeyboardAction.character('${r + 1}'),
                label: '${r + 1}',
              ),
            ],
        ]),
      ],
    );

    Future<LayeredKeyboardController> pumpKeyboard(
      WidgetTester tester, {
      double? height,
      double textScale = 1.0,
      double bottomPadding = 0.0,
    }) async {
      final controller = LayeredKeyboardController(keymap: fourRowKeymap());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              padding: EdgeInsets.only(bottom: bottomPadding),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              // Width 400 with the default baseWidth 400 gives a scale
              // factor of 1.0, so intrinsic row height is exactly
              // keyHeight (52).
              sizing: KeyboardSizing.stretched(width: 400, height: height),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    double keyAreaHeight(WidgetTester tester) =>
        tester.getSize(find.byType(KeyboardBody)).height;

    int rowCount(WidgetTester tester) {
      final tops = <double>{};
      for (final element in find.byType(LayeredKeyboardKey).evaluate()) {
        final box = element.renderObject! as RenderBox;
        tops.add(box.localToGlobal(Offset.zero).dy);
      }
      return tops.length;
    }

    testWidgets('height: 150 lays out four rows without overflow', (
      tester,
    ) async {
      await pumpKeyboard(tester, height: 150);
      expect(tester.takeException(), isNull);
      expect(rowCount(tester), 4);
    });

    testWidgets('rows share the available body height when height is set', (
      tester,
    ) async {
      await pumpKeyboard(tester, height: 150);
      expect(tester.takeException(), isNull);
      final bodyHeight = tester
          .getSize(find.byKey(const ValueKey('layered-keyboard-body')))
          .height;
      expect(bodyHeight, closeTo(150, 1.0));
      expect(keyAreaHeight(tester), closeTo(bodyHeight, 1.0));
    });

    testWidgets('height: null keeps intrinsic row heights', (tester) async {
      await pumpKeyboard(tester);
      expect(tester.takeException(), isNull);
      final rowSize = tester.getSize(find.byType(LayeredKeyboardKey).first);
      expect(
        rowSize.height,
        closeTo(KeyboardTheme.materialLight.keyHeight, 1.0),
      );
      final bodyHeight = tester
          .getSize(find.byKey(const ValueKey('layered-keyboard-body')))
          .height;
      expect(
        bodyHeight,
        closeTo(4 * KeyboardTheme.materialLight.keyHeight, 2.0),
      );
    });

    testWidgets('a very small height does not throw an overflow', (
      tester,
    ) async {
      await pumpKeyboard(tester, height: 60);
      expect(tester.takeException(), isNull);
      expect(keyAreaHeight(tester), closeTo(60, 1.0));
    });

    testWidgets('tiny heights do not overflow', (tester) async {
      for (final height in <double>[0, 1, 20, 23]) {
        await pumpKeyboard(tester, height: height);
        expect(tester.takeException(), isNull, reason: 'height $height');
        expect(keyAreaHeight(tester), closeTo(height, 1.0));
      }
    });

    testWidgets('negative height is rejected with a clear assertion', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: fourRowKeymap());
      addTearDown(controller.dispose);
      expect(
        () => LayeredKeyboard(
          controller: controller,
          sizing: KeyboardSizing.stretched(height: -1),
        ),
        throwsA(
          isA<AssertionError>().having(
            (error) => error.message.toString(),
            'message',
            contains('negative'),
          ),
        ),
      );
    });

    testWidgets('the bottom SafeArea inset is subtracted from the body '
        'height', (tester) async {
      await pumpKeyboard(tester, height: 40, bottomPadding: 34);
      expect(tester.takeException(), isNull);
      // 40 - 34 = 6 px of body left for the rows.
      expect(keyAreaHeight(tester), closeTo(6, 1.0));
    });

    testWidgets('a scaled body keeps the post-SafeArea height', (tester) async {
      await pumpKeyboard(tester, height: 50, textScale: 2.0, bottomPadding: 34);
      expect(tester.takeException(), isNull);
      // 50 - 34 = 16 px left for the rows.
      expect(keyAreaHeight(tester), closeTo(16, 1.0));
    });
  });
}
