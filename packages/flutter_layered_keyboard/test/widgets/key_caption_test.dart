import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_face.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Names drawn under key labels.
void main() {
  const gamma = KeyBinding(
    action: KeyboardAction.character('γ'),
    label: 'γ',
    semanticLabel: 'gamma',
    legends: {KeyLegendPosition.bottomCenter: KeyLegend('gam')},
  );
  const plain = KeyBinding(action: KeyboardAction.character('x'), label: 'x');

  bool captionShown(WidgetTester tester) =>
      tester
          .renderObject<RenderKeyFace>(find.byType(KeyFace))
          .legendRect(KeyLegendPosition.bottomCenter) !=
      null;

  testWidgets('a caption sits under the label without moving it', (
    tester,
  ) async {
    await pumpRows(tester, const [
      [gamma, plain],
    ]);

    expect(captionShown(tester), isTrue);
    expect(
      tester.getCenter(find.text('γ')).dy,
      tester.getCenter(find.text('x')).dy,
    );
    expect(
      tester.getTopLeft(find.text('gam')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('γ')).dy - 0.5),
    );
  });

  testWidgets('a tall line height from the app does not hide captions', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: keymapOf(const [
        [gamma],
      ]),
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      DefaultTextStyle.merge(
        // The line height of Material's body text.
        style: const TextStyle(height: 1.43),
        child: LayeredKeyboard(
          controller: controller,
          theme: KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
        ),
      ),
    );

    expect(captionShown(tester), isTrue);
  });

  testWidgets('a caption never changes the key size', (tester) async {
    Future<Size> keyboardSize(KeyBinding key) async {
      await pumpRows(tester, [
        [key],
      ]);
      return tester.getSize(find.byType(LayeredKeyboard));
    }

    expect(await keyboardSize(gamma), await keyboardSize(plain));
  });

  testWidgets('a caption without room is hidden', (tester) async {
    await pumpRows(tester, const [
      [gamma],
    ], theme: KeyboardTheme.materialLight.copyWith(keyHeight: 34));
    expect(captionShown(tester), isFalse);
  });

  testWidgets('a caption wider than its key is hidden', (tester) async {
    await pumpRows(tester, [
      [
        gamma.copyWith(
          legends: const {
            KeyLegendPosition.bottomCenter: KeyLegend(
              'a very long name that cannot fit',
            ),
          },
        ),
        for (var i = 0; i < 6; i++) plain,
      ],
    ]);

    expect(captionShown(tester), isFalse);
  });

  testWidgets('large text hides rather than grows the caption', (tester) async {
    await pumpRows(tester, const [
      [gamma],
    ], textScale: 3);

    final text = tester.widget<Text>(find.text('gam'));
    expect(text.textScaler!.scale(10), 12);
  });

  testWidgets('captions use the theme and printed legends always show', (
    tester,
  ) async {
    await pumpRows(
      tester,
      const [
        [gamma],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        captionColor: const Color(0xFF102030),
        captionFontSize: 8,
      ),
    );
    final style = tester.widget<Text>(find.text('gam')).style!;
    expect(style.color, const Color(0xFF102030));
    expect(style.fontSize, 8);

    final controller = LayeredKeyboardController(
      keymap: keymapOf(const [
        [gamma],
      ]),
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        behavior: const KeyboardBehavior(showKeyCaptions: false),
        feedback: KeyboardFeedback.none,
      ),
    );

    // A printed legend always shows; the flag only hides generated ones.
    expect(find.text('gam'), findsOneWidget);
  });

  testWidgets('a caption is not part of the key semantics', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpRows(tester, const [
      [gamma],
    ]);

    expect(find.bySemanticsLabel('gamma'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^gam\$')), findsNothing);
    semantics.dispose();
  });
}
