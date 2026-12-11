import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';

/// Per-key override whose key metrics deliberately differ from the scope
/// theme (materialLight uses keySpacing 8 / keyElevation 1.5).
const _overrideTheme = KeyboardTheme(
  backgroundColor: Color(0xFFF0F2F5),
  keyColor: Color(0xFFFFFFFF),
  keyPressedColor: Color(0xFFE4E7EB),
  textColor: Color(0xFF2D3136),
  keySpacing: 20.0,
  keyElevation: 2.0,
  keyShadowStyle: KeyShadowStyle.soft,
  keyPadding: EdgeInsets.all(4),
);

const _styledKey = KeyBinding(
  action: KeyboardAction.character('a'),
  label: 'a',
  themeOverride: _overrideTheme,
);

void main() {
  testWidgets('themeOverride key spacing and elevation use the scope scale', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: KeyboardKeymap(
        name: 'single-key',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer.rows('default', [
            [_styledKey],
          ]),
        },
      ),
    );
    addTearDown(controller.dispose);

    // width 600 / baseWidth 400 => scale factor 1.5.
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 800,
          child: LayeredKeyboard(
            controller: controller,
            width: 600,
            baseWidth: 400,
            minWidth: 0,
            maxWidth: 2000,
            minScale: 0.5,
            maxScale: 2.0,
            showPressPopups: false,
            feedback: KeyboardFeedback.none,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const scaleFactor = 1.5;
    final scope = tester.widget<LayeredKeyboardScope>(
      find.byType(LayeredKeyboardScope),
    );
    expect(scope.scaleFactor, scaleFactor);

    // keySpacing from the override is scaled before the key halves it inside
    // KeyGestureHandler: 20 * 1.5 / 2 = 15 (unscaled would give 10).
    final keyPadding = tester
        .widgetList<Padding>(
          find.descendant(
            of: find.byType(KeyGestureHandler),
            matching: find.byType(Padding),
          ),
        )
        .firstWhere((padding) => padding.padding == const EdgeInsets.all(15.0));
    expect(keyPadding.padding, const EdgeInsets.all(15.0));

    final keyBox = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .firstWhere((box) => box.decoration is BoxDecoration);
    final decoration = keyBox.decoration! as BoxDecoration;
    final shadow = decoration.boxShadow!.single;
    // keyElevation from the override is scaled by 1.5 in _effectiveTheme and
    // again by the key's own elevation scaling: 2 * 1.5 * 2.5 * 1.5 = 11.25
    // (an unscaled override would give 7.5).
    expect(shadow.blurRadius, 11.25);
    expect(shadow.offset, const Offset(0, 4.5));

    // Only keySpacing/keyElevation are scaled: keyPadding is applied by the
    // key at 4 * 1.5 = 6, not 4 * 1.5 * 1.5.
    expect(keyBox.child, isA<Padding>());
    expect((keyBox.child! as Padding).padding, const EdgeInsets.all(6.0));
  });

  group('LayeredKeyboardKey.theme', () {
    /// Pumps one key of [_styledKey]'s row, with [keyBuilder] replacing the key
    /// so a test can pass the widget theme it wants.
    Future<LayeredKeyboardScope> pumpKey(
      WidgetTester tester, {
      required Widget Function(BuildContext context, KeyBinding definition)
      buildKey,
      KeyboardTheme? theme,
    }) async {
      final controller = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'single-key',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer.rows('default', [
              [_styledKey],
            ]),
          },
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 800,
            child: LayeredKeyboard(
              controller: controller,
              theme: theme,
              width: 600,
              baseWidth: 400,
              minWidth: 0,
              maxWidth: 2000,
              minScale: 0.5,
              maxScale: 2.0,
              showPressPopups: false,
              feedback: KeyboardFeedback.none,
              keyBuilder: (context, definition, _) =>
                  buildKey(context, definition),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
    }

    /// The keycap margin of the key: the first padding in the gesture
    /// handler, which wraps the painted key.
    EdgeInsetsGeometry keycapPadding(WidgetTester tester) => tester
        .widgetList<Padding>(
          find.descendant(
            of: find.byType(KeyGestureHandler),
            matching: find.byType(Padding),
          ),
        )
        .first
        .padding;

    testWidgets('scales like a KeyBinding.themeOverride', (tester) async {
      // _styledKey has a themeOverride, so drop it to exercise the widget
      // theme alone.
      final plain = KeyBinding.char('a');
      await pumpKey(
        tester,
        buildKey: (context, definition) =>
            LayeredKeyboardKey(definition: plain, theme: _overrideTheme),
      );

      // keySpacing 20 * 1.5 / 2 = 15, as for a themeOverride.
      expect(keycapPadding(tester), const EdgeInsets.all(15.0));
    });

    testWidgets('a themeOverride still wins over the widget theme', (
      tester,
    ) async {
      await pumpKey(
        tester,
        buildKey: (context, definition) => LayeredKeyboardKey(
          definition: definition,
          theme: _overrideTheme.copyWith(keySpacing: 40),
        ),
      );

      // The override's 20, not the widget theme's 40, at 1.5.
      expect(keycapPadding(tester), const EdgeInsets.all(15.0));
    });

    testWidgets('the scope theme is not scaled twice', (tester) async {
      final scope = await pumpKey(
        tester,
        theme: _overrideTheme,
        buildKey: (context, definition) => LayeredKeyboardKey(
          definition: KeyBinding.char('a'),
          // Already scaled by the scope.
          theme: LayeredKeyboardScope.of(context).theme,
        ),
      );

      expect(scope.scaleFactor, 1.5);
      expect(scope.theme.keySpacing, 30.0);
      // 30 / 2, not 30 * 1.5 / 2.
      expect(keycapPadding(tester), const EdgeInsets.all(15.0));
    });
  });

  test('KeyboardTheme.scaled scales only key metrics', () {
    const theme = _overrideTheme;

    // A factor of 1.0 returns the same instance.
    expect(identical(theme.scaled(1.0), theme), isTrue);

    final scaled = theme.scaled(1.5);
    expect(scaled.keySpacing, 30.0);
    expect(scaled.keyElevation, 3.0);

    // Every other field is preserved.
    expect(scaled.backgroundColor, theme.backgroundColor);
    expect(scaled.keyColor, theme.keyColor);
    expect(scaled.keyPressedColor, theme.keyPressedColor);
    expect(scaled.textColor, theme.textColor);
    expect(scaled.keyPadding, theme.keyPadding);
    expect(scaled.keyBorderRadius, theme.keyBorderRadius);
    expect(scaled.popup, theme.popup);
    expect(scaled.focus, theme.focus);

    // The scaling factor must be positive in debug builds.
    expect(() => theme.scaled(0), throwsAssertionError);
    expect(() => theme.scaled(-1), throwsAssertionError);
  });
}
