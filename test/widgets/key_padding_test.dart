import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/layered_keyboard_key.dart'
    as vk;
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';

/// Visuals of [vk.LayeredKeyboardKey]: theme key padding, reduced motion,
/// and the spacebar trackpad visual cue.
void main() {
  const baseTheme = KeyboardTheme(
    backgroundColor: Color(0xFFFFFFFF),
    keyColor: Color(0xFFEEEEEE),
    keyPressedColor: Color(0xFF999999),
    actionKeyColor: Color(0xFFDDDDDD),
    actionKeyPressedColor: Color(0xFF123456),
    textColor: Color(0xFF000000),
    keySpacing: 8,
  );

  Future<void> pumpKey(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
    required KeyDefinition definition,
    KeyboardTheme theme = baseTheme,
    double scaleFactor = 1.0,
    bool disableAnimations = false,
  }) async {
    final pressed = ValueNotifier<Set<KeyDefinition>>(const <KeyDefinition>{});
    addTearDown(pressed.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: LayeredKeyboardScope(
              controller: controller,
              theme: theme,
              feedback: KeyboardFeedback.none,
              showPressPopups: false,
              enableFocusNavigation: false,
              scaleFactor: scaleFactor,
              pressedKeys: pressed,
              child: Center(
                child: SizedBox(
                  width: 300,
                  height: 100,
                  child: Row(
                    children: [
                      vk.LayeredKeyboardKey(
                        definition: definition,
                        theme: theme,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const charKey = KeyDefinition(
    action: KeyboardAction.character('a'),
    label: 'a',
  );
  const spaceKey = KeyDefinition(action: KeyboardAction.space(), label: '');

  group('keyPadding', () {
    testWidgets('theme keyPadding is applied inside the key and scaled', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFEEEEEE),
        keyPressedColor: Color(0xFF999999),
        textColor: Color(0xFF000000),
        keySpacing: 8,
        keyPadding: EdgeInsets.only(left: 3, top: 4, right: 5, bottom: 6),
      );
      await pumpKey(
        tester,
        controller: controller,
        definition: charKey,
        theme: theme,
        scaleFactor: 2.0,
      );

      final inner = find.byWidgetPredicate(
        (w) =>
            w is Padding &&
            w.padding ==
                const EdgeInsets.only(left: 6, top: 8, right: 10, bottom: 12),
      );
      expect(inner, findsOneWidget);
      expect(tester.widget<Padding>(inner).child, isA<Center>());

      // The original outer keySpacing / 2 padding is preserved.
      expect(
        find.byWidgetPredicate(
          (w) => w is Padding && w.padding == const EdgeInsets.all(4),
        ),
        findsWidgets,
      );
    });
  });

  group('Reduced motion', () {
    testWidgets('disableAnimations zeroes key animation durations', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      await pumpKey(
        tester,
        controller: controller,
        definition: charKey,
        disableAnimations: true,
      );

      final key = find.byType(vk.LayeredKeyboardKey);
      final scales = find.descendant(
        of: key,
        matching: find.byType(AnimatedScale),
      );
      expect(scales, findsWidgets);
      for (final element in scales.evaluate()) {
        expect(
          (element.widget as AnimatedScale).duration,
          Duration.zero,
          reason: 'animations must be disabled',
        );
      }
      final containers = find.descendant(
        of: key,
        matching: find.byType(AnimatedContainer),
      );
      expect(containers, findsWidgets);
      for (final element in containers.evaluate()) {
        expect(
          (element.widget as AnimatedContainer).duration,
          Duration.zero,
          reason: 'animations must be disabled',
        );
      }
    });

    testWidgets('animations keep their durations when not disabled', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      await pumpKey(
        tester,
        controller: controller,
        definition: charKey,
        disableAnimations: false,
      );

      final key = find.byType(vk.LayeredKeyboardKey);
      final scale = tester.widget<AnimatedScale>(
        find.descendant(of: key, matching: find.byType(AnimatedScale)).first,
      );
      expect(scale.duration, isNot(Duration.zero));
      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(of: key, matching: find.byType(AnimatedContainer))
            .first,
      );
      expect(container.duration, isNot(Duration.zero));
    });
  });

  group('Spacebar trackpad visuals', () {
    testWidgets('trackpad activation recolors key without resizing it', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'space',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              rows: [
                [spaceKey],
              ],
            ),
          },
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              theme: baseTheme,
              showPressPopups: false,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final key = find.byType(KeyGestureHandler);
      final initialSize = tester.getSize(key);
      AnimatedContainer container() => tester.widget<AnimatedContainer>(
        find
            .descendant(of: key, matching: find.byType(AnimatedContainer))
            .first,
      );
      Color keyColor() => (container().decoration! as BoxDecoration).color!;

      expect(find.byIcon(Icons.swap_horiz), findsNothing);
      expect(keyColor(), const Color(0xFFEEEEEE));

      final gesture = await tester.startGesture(tester.getCenter(key));
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();

      expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
      expect(keyColor(), const Color(0xFF123456));
      expect(tester.getSize(key), initialSize);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.swap_horiz), findsNothing);
    });
  });
}
