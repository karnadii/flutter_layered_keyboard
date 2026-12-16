import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_face.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Corner hints and captions keep clear of the label.
void main() {
  KeyBinding key(String label, {String? hint, String? caption}) => KeyBinding(
    action: KeyboardAction.character(label),
    label: label,
    legends: {
      if (hint != null) KeyLegendPosition.topRight: KeyLegend(hint),
      if (caption != null) KeyLegendPosition.bottomCenter: KeyLegend(caption),
    },
  );

  List<KeyBinding> row(KeyBinding first) => [
    first,
    for (var i = 0; i < 9; i++) key('x'),
  ];

  RenderKeyFace faceOf(WidgetTester tester, [int index = 0]) =>
      tester.renderObject<RenderKeyFace>(find.byType(KeyFace).at(index));

  void expectClear(RenderKeyFace face, String reason) {
    for (final badge in [
      face.legendRect(KeyLegendPosition.topRight),
      face.legendRect(KeyLegendPosition.bottomCenter),
    ]) {
      if (badge == null) continue;
      // The empty margins of the badge's own line may touch.
      final ink = Rect.fromLTRB(
        badge.left,
        badge.top + badge.height * 0.1,
        badge.right,
        badge.bottom - badge.height * 0.2,
      );
      expect(
        ink.overlaps(face.labelInkRect),
        isFalse,
        reason: '$reason: $ink over ${face.labelInkRect}',
      );
    }
  }

  testWidgets('a short hint sits in the top-right corner at full size', (
    tester,
  ) async {
    await pumpRows(tester, [row(key('q', hint: '1'))]);

    final face = faceOf(tester);
    final keycap = tester.getRect(
      find.ancestor(
        of: find.byType(KeyFace),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final hint = tester.getRect(find.text('1'));
    expect(hint.top - keycap.top, lessThanOrEqualTo(3));
    expect(keycap.right - hint.right, lessThanOrEqualTo(4));
    expect(hint.height, greaterThanOrEqualTo(9));
    expectClear(face, 'q');
  });

  testWidgets('a hint stays inside a rounded corner', (tester) async {
    for (final radius in [0.0, 8.0, 16.0]) {
      await pumpRows(
        tester,
        [row(key('q', hint: '1'))],
        theme: KeyboardTheme.materialLight.copyWith(
          keyBorderRadius: BorderRadius.circular(radius),
        ),
      );

      final keycap = tester.getRect(
        find.ancestor(
          of: find.byType(KeyFace),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final outline = RRect.fromRectAndRadius(keycap, Radius.circular(radius));
      expect(
        outline.contains(tester.getRect(find.text('1')).topRight),
        isTrue,
        reason: 'radius $radius',
      );
    }
  });

  testWidgets('a hint over a tall label shrinks to the room above it', (
    tester,
  ) async {
    await pumpRows(tester, [
      row(key('b', hint: 'ab')),
    ], theme: KeyboardTheme.materialLight.copyWith(keyHeight: 52));

    final face = faceOf(tester);
    expectClear(face, 'b');
    expect(face.legendRect(KeyLegendPosition.topRight), isNotNull);
    expect(face.legendRect(KeyLegendPosition.topRight)!.height, lessThan(9));
    expect(
      face.legendRect(KeyLegendPosition.topRight)!.height,
      greaterThanOrEqualTo(RenderKeyFace.minHintHeight),
    );
  });

  testWidgets('text from a label builder is measured by its glyphs', (
    tester,
  ) async {
    KeyBinding custom(Widget label) => KeyBinding(
      action: const KeyboardAction.character('q'),
      legends: const {KeyLegendPosition.topRight: KeyLegend('1')},
      labelBuilder: (context, info) => label,
    );
    const text = Text('x', style: TextStyle(fontSize: 22, height: 1.43));

    await pumpRows(tester, [
      row(
        custom(
          LayoutBuilder(
            builder: (context, constraints) => const FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [text]),
            ),
          ),
        ),
      ),
    ]);
    expect(
      faceOf(tester).labelInkRect.height,
      lessThan(tester.getSize(find.text('x').first).height / 2),
    );
    expect(faceOf(tester).legendRect(KeyLegendPosition.topRight), isNotNull);

    await pumpRows(tester, [
      row(
        custom(
          const DecoratedBox(
            decoration: BoxDecoration(color: Color(0xFF000000)),
            child: text,
          ),
        ),
      ),
    ]);
    expect(
      faceOf(tester).labelInkRect.height,
      tester
          .getSize(
            find
                .ancestor(
                  of: find.text('x').first,
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .height,
    );
  });

  testWidgets('a hint with no readable size left is not drawn', (tester) async {
    await pumpRows(tester, [row(key('W', hint: 'a very long hint'))]);

    final face = faceOf(tester);
    expect(face.legendRect(KeyLegendPosition.topRight), isNull);
    final hidden = tester.renderObject(find.text('a very long hint'));
    var child = hidden;
    while (child.parent != face) {
      child = child.parent!;
    }
    expect(face.paintsChild(child as RenderBox), isFalse);
  });

  testWidgets('a long caption shrinks to the key width', (tester) async {
    await pumpRows(tester, [
      [key('υ', caption: 'upsilon'), for (var i = 0; i < 6; i++) key('x')],
    ]);

    final face = faceOf(tester);
    final natural = tester.getSize(find.text('upsilon'));
    expect(face.legendRect(KeyLegendPosition.bottomCenter), isNotNull);
    expect(
      face.legendRect(KeyLegendPosition.bottomCenter)!.width,
      lessThan(natural.width),
    );
    expectClear(face, 'upsilon');
  });

  testWidgets('the label stays centered with a hint and a caption', (
    tester,
  ) async {
    await pumpRows(tester, [
      [key('γ', hint: 'Γ', caption: 'gamma'), key('x')],
    ]);

    expect(
      tester.getCenter(find.text('γ')).dy,
      tester.getCenter(find.text('x')).dy,
    );
  });

  testWidgets('a label shrunk to fit is measured at its drawn size', (
    tester,
  ) async {
    await pumpRows(tester, [row(key('arcsinh', hint: '1'))]);

    final face = faceOf(tester);
    final box = tester.getRect(
      find.ancestor(of: find.text('arcsinh'), matching: find.byType(FittedBox)),
    );
    expect(face.labelInkRect.height, lessThanOrEqualTo(box.height + 0.5));
    expectClear(face, 'arcsinh');
  });

  testWidgets('every hint of the stock layouts is drawn', (tester) async {
    for (final width in [320.0, 360.0, 412.0, 840.0]) {
      for (final keymap in [
        UsEnKeymap.standard,
        NumericKeymap.standard,
        PasswordKeymap.standard,
      ]) {
        final controller = LayeredKeyboardController(keymap: keymap);
        addTearDown(controller.dispose);
        await pumpHosted(
          tester,
          DefaultTextStyle.merge(
            style: const TextStyle(height: 1.43),
            child: LayeredKeyboard(
              key: UniqueKey(),
              controller: controller,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
            ),
          ),
          width: width,
        );

        final faces = tester.renderObjectList<RenderKeyFace>(
          find.byType(KeyFace),
        );
        for (final face in faces) {
          expectClear(face, '${keymap.name} at $width');
        }
        final hidden = faces
            .where(
              (face) => face.legendRect(KeyLegendPosition.topRight) == null,
            )
            .length;
        expect(hidden, 0, reason: '${keymap.name} at $width');
      }
    }
  });

  testWidgets('nothing overlaps across widths, line heights and keys', (
    tester,
  ) async {
    const labels = ['q', 'w', 'm', 'b', 'g', 'W', '?', 'sin', 'abs', 'γ', 'θ'];
    const hints = ['1', '%', 'sin⁻¹', 'floor', 'ϑ', 'CLR'];
    const captions = ['pi', 'gamma', 'epsilon'];
    for (final width in [320.0, 360.0, 412.0, 840.0]) {
      for (final height in [null, 1.43]) {
        for (var i = 0; i < labels.length; i++) {
          final controller = LayeredKeyboardController(
            keymap: keymapOf([
              row(
                key(
                  labels[i],
                  hint: hints[i % hints.length],
                  caption: captions[i % captions.length],
                ),
              ),
            ]),
          );
          addTearDown(controller.dispose);
          await pumpHosted(
            tester,
            DefaultTextStyle.merge(
              style: TextStyle(height: height),
              child: LayeredKeyboard(
                key: UniqueKey(),
                controller: controller,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
              ),
            ),
            width: width,
          );

          expectClear(faceOf(tester), '${labels[i]} at $width/$height');
        }
      }
    }
  });
}
