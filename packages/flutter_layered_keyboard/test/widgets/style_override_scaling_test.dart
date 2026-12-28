import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';

/// Per-key widget theme whose key metrics deliberately differ from the scope
/// theme (materialLight uses keySpacing 8 / keycap elevation 1.5).
const _overrideTheme = KeyboardTheme(
  board: KeyboardBoardTheme(backgroundColor: Color(0xFFF0F2F5)),
  keyColor: Color(0xFFFFFFFF),
  keyPressedColor: Color(0xFFE4E7EB),
  textColor: Color(0xFF2D3136),
  keySpacing: 20.0,
  keycap: FlatKeycap(elevation: 2.0, shadow: KeyShadowStyle.soft),
  keyPadding: EdgeInsets.all(4),
);

/// The per-key style of [_styledKey]: a green keycap with a square-ish
/// corner and its own shadow.
const _styledKey = KeyBinding(
  action: KeyboardAction.character('a'),
  label: 'a',
  style: KeyStyle(
    color: Color(0xFF00AA00),
    pressedColor: Color(0xFF007700),
    textColor: Color(0xFFFFFFFF),
    borderRadius: BorderRadius.all(Radius.circular(10)),
    shadow: [
      BoxShadow(color: Color(0xFF000000), blurRadius: 4, offset: Offset(0, 2)),
    ],
  ),
);

void main() {
  testWidgets('a key style merges over the theme and scales with the key', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'single-key',
        layers: [
          KeyboardLayer.rows('default', [
            [_styledKey],
          ]),
        ],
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
            sizing: const KeyboardSizing.stretched(
              width: 600,
              baseWidth: 400,
              minWidth: 0,
              maxWidth: 2000,
              minScale: 0.5,
              maxScale: 2.0,
            ),
            behavior: const KeyboardBehavior(showPressPopups: false),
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

    final keyBox = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .firstWhere((box) => box.decoration is BoxDecoration);
    final decoration = keyBox.decoration! as BoxDecoration;

    // The style's color wins over the theme's key color for this key.
    expect(decoration.color, const Color(0xFF00AA00));

    // The style's radius is scaled by the scope scale: 10 * 1.5.
    final radius = decoration.borderRadius! as BorderRadius;
    expect(radius.topLeft.x, 15.0);

    // The style's shadow is scaled once, by the scope scale.
    final shadow = decoration.boxShadow!.single;
    expect(shadow.blurRadius, 6.0);
    expect(shadow.offset, const Offset(0, 3.0));

    // The label takes the style's text color.
    final label = tester.widget<Text>(find.text('a'));
    expect(label.style!.color, const Color(0xFFFFFFFF));
  });

  testWidgets('a key style colour does not hide D-pad focus', (tester) async {
    const focusColor = Color(0xFF3355FF);
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'single-key',
        layers: [
          KeyboardLayer.rows('default', [
            [_styledKey],
          ]),
        ],
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboard(
          controller: controller,
          theme: KeyboardTheme.materialLight.copyWith(
            focus: const KeyboardFocusTheme(keyColor: focusColor),
          ),
          behavior: const KeyboardBehavior(
            enableFocusNavigation: true,
            showPressPopups: false,
          ),
          feedback: KeyboardFeedback.none,
        ),
      ),
    );
    await tester.pumpAndSettle();

    Color keycapColor() {
      final box = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .firstWhere((box) => box.decoration is BoxDecoration);
      return (box.decoration! as BoxDecoration).color!;
    }

    expect(keycapColor(), const Color(0xFF00AA00));

    Focus.of(tester.element(find.text('a'))).requestFocus();
    await tester.pumpAndSettle();
    expect(keycapColor(), focusColor);
  });

  group('LayeredKeyboardKey.theme', () {
    /// Pumps one key of [_styledKey]'s row, with [keyBuilder] replacing the key
    /// so a test can pass the widget theme it wants.
    Future<LayeredKeyboardScope> pumpKey(
      WidgetTester tester, {
      required Widget Function(BuildContext context, KeyBinding binding)
      buildKey,
      KeyboardTheme? theme,
    }) async {
      final controller = LayeredKeyboardController(
        keymap: Keymap(
          name: 'single-key',
          layers: [
            KeyboardLayer.rows('default', [
              [_styledKey],
            ]),
          ],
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
              sizing: const KeyboardSizing.stretched(
                width: 600,
                baseWidth: 400,
                minWidth: 0,
                maxWidth: 2000,
                minScale: 0.5,
                maxScale: 2.0,
              ),
              behavior: const KeyboardBehavior(showPressPopups: false),
              feedback: KeyboardFeedback.none,
              keyBuilder: (context, details) =>
                  buildKey(context, details.binding),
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

    BoxDecoration keyDecoration(WidgetTester tester) =>
        tester
                .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
                .firstWhere((box) => box.decoration is BoxDecoration)
                .decoration!
            as BoxDecoration;

    testWidgets('the widget theme scales by the scope scale', (tester) async {
      // A plain key, so only the widget theme is in play.
      final plain = KeyBinding.character('a');
      await pumpKey(
        tester,
        buildKey: (context, binding) =>
            LayeredKeyboardKey(binding: plain, theme: _overrideTheme),
      );

      // keySpacing 20 * 1.5 / 2 = 15.
      expect(keycapPadding(tester), const EdgeInsets.all(15.0));
    });

    testWidgets('a binding style still wins over the widget theme', (
      tester,
    ) async {
      await pumpKey(
        tester,
        buildKey: (context, binding) =>
            LayeredKeyboardKey(binding: binding, theme: _overrideTheme),
      );

      // The style's green, not the widget theme's white key color.
      expect(keyDecoration(tester).color, const Color(0xFF00AA00));
    });

    testWidgets('the scope theme is not scaled twice', (tester) async {
      final scope = await pumpKey(
        tester,
        theme: _overrideTheme,
        buildKey: (context, binding) => LayeredKeyboardKey(
          binding: KeyBinding.character('a'),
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
    expect((scaled.keycap as FlatKeycap).elevation, 3.0);

    // Every other field is preserved.
    expect(scaled.board.backgroundColor, theme.board.backgroundColor);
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
