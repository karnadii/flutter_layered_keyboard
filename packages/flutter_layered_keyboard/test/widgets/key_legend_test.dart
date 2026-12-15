import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_face.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Legends at their positions, and the rules that keep them readable.
void main() {
  RenderKeyFace faceOf(WidgetTester tester, [int index = 0]) =>
      tester.renderObject<RenderKeyFace>(find.byType(KeyFace).at(index));

  Map<KeyLegendPosition, Rect?> rects(WidgetTester tester) {
    final face = faceOf(tester);
    return {
      for (final position in KeyLegendPosition.values)
        position: face.legendRect(position),
    };
  }

  /// One key with a shifted character and an alternate.
  final shiftedKey = KeyBinding.character(
    '1',
    shifted: '!',
    alternates: const [
      KeyAlternate(action: KeyboardAction.character('①'), label: '①'),
    ],
  );

  group('legend layouts', () {
    const presets =
        <
          (
            String,
            KeyLegendLayout,
            KeyLegendPosition,
            KeyLegendPosition?,
            KeyLegendPosition?,
          )
        >[
          (
            'phone',
            KeyLegendLayout.phone(),
            KeyLegendPosition.center,
            KeyLegendPosition.topRight,
            null,
          ),
          (
            'topLeft',
            KeyLegendLayout.topLeft(),
            KeyLegendPosition.topLeft,
            KeyLegendPosition.topRight,
            null,
          ),
          (
            'stacked left',
            KeyLegendLayout.stacked(),
            KeyLegendPosition.bottomLeft,
            null,
            KeyLegendPosition.topLeft,
          ),
          (
            'stacked center',
            KeyLegendLayout.stacked(align: KeyLegendAlignment.center),
            KeyLegendPosition.bottomCenter,
            null,
            KeyLegendPosition.topCenter,
          ),
          (
            'centered',
            KeyLegendLayout.centered(),
            KeyLegendPosition.center,
            null,
            KeyLegendPosition.topCenter,
          ),
        ];

    for (final (name, layout, primary, hint, shifted) in presets) {
      testWidgets('$name places its legends and stays physical in RTL', (
        tester,
      ) async {
        Future<Map<KeyLegendPosition, Rect?>> pump(
          TextDirection direction,
        ) async {
          await pumpRows(
            tester,
            [
              [shiftedKey],
            ],
            theme: KeyboardTheme.materialLight.copyWith(legendLayout: layout),
            textDirection: direction,
          );
          return rects(tester);
        }

        final leftToRight = await pump(TextDirection.ltr);
        expect(leftToRight[primary], isNotNull, reason: 'primary');
        if (hint != null) expect(leftToRight[hint], isNotNull, reason: 'hint');
        if (shifted != null) {
          expect(leftToRight[shifted], isNotNull, reason: 'shifted');
        }
        for (final position in KeyLegendPosition.values) {
          if (position != primary && position != hint && position != shifted) {
            expect(leftToRight[position], isNull, reason: '$position');
          }
        }

        // Physical positions: the same rects in a right-to-left app.
        final rightToLeft = await pump(TextDirection.rtl);
        expect(rightToLeft, leftToRight);
      });
    }

    testWidgets('a key can move its primary legend', (tester) async {
      await pumpRows(tester, [
        [KeyBinding.character('1', primaryPosition: KeyLegendPosition.topLeft)],
      ]);
      expect(faceOf(tester).legendRect(KeyLegendPosition.topLeft), isNotNull);
      expect(faceOf(tester).legendRect(KeyLegendPosition.center), isNull);
    });

    testWidgets('the stacked preset puts the shifted form above', (
      tester,
    ) async {
      await pumpRows(
        tester,
        [
          [shiftedKey],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          legendLayout: const KeyLegendLayout.stacked(),
        ),
      );
      final stacked = rects(tester);
      expect(
        stacked[KeyLegendPosition.topLeft]!.bottom,
        lessThan(stacked[KeyLegendPosition.bottomLeft]!.top),
      );
    });

    testWidgets('the centered preset draws the shifted form small', (
      tester,
    ) async {
      Future<double> shiftedHeight(KeyLegendLayout layout) async {
        await pumpRows(tester, [
          [shiftedKey],
        ], theme: KeyboardTheme.materialLight.copyWith(legendLayout: layout));
        return rects(tester)[layout.shiftedPosition!]!.height;
      }

      expect(
        await shiftedHeight(const KeyLegendLayout.centered()),
        lessThan(await shiftedHeight(const KeyLegendLayout.stacked())),
      );
    });
  });

  group('printed presets', () {
    const stacked = KeyLegendLayout.stacked();

    testWidgets('print a letter once, in upper case, whatever Shift says', (
      tester,
    ) async {
      final harness = await pumpRows(tester, [
        [KeyBinding.character('q'), const KeyBinding.shift()],
      ], theme: KeyboardTheme.materialLight.copyWith(legendLayout: stacked));
      expect(find.text('Q'), findsOneWidget);
      expect(find.text('q'), findsNothing);

      KeyboardRuntime.of(
        harness.controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();
      expect(find.text('Q'), findsOneWidget);
      expect(find.text('q'), findsNothing);
    });

    testWidgets('keep a shifted pair in place under Shift', (tester) async {
      final harness = await pumpRows(tester, [
        [shiftedKey, const KeyBinding.shift()],
      ], theme: KeyboardTheme.materialLight.copyWith(legendLayout: stacked));
      KeyboardRuntime.of(
        harness.controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();

      final faceRect = tester.getRect(find.byType(KeyFace).first);
      final primary = faceOf(
        tester,
      ).legendRect(KeyLegendPosition.bottomLeft)!.shift(faceRect.topLeft);
      expect(primary.contains(tester.getCenter(find.text('1'))), isTrue);
    });

    testWidgets('print the shifted form in the primary legend\'s ink', (
      tester,
    ) async {
      await pumpRows(tester, [
        [shiftedKey],
      ], theme: KeyboardTheme.materialLight.copyWith(legendLayout: stacked));
      final base = tester.widget<Text>(find.text('1')).style!;
      final shifted = tester.widget<Text>(find.text('!')).style!;
      expect(shifted.color, base.color);
      expect(shifted.fontWeight, FontWeight.w400);
    });

    testWidgets('keep legends off the keycap edges in proportion', (
      tester,
    ) async {
      await pumpRows(tester, [
        [shiftedKey],
      ], theme: KeyboardTheme.materialLight.copyWith(legendLayout: stacked));
      final face = faceOf(tester);
      final keycap = tester
          .widget<KeyFace>(find.byType(KeyFace).first)
          .bleed
          .inflateRect(Offset.zero & face.size);
      final margin = 0.16 * keycap.shortestSide;
      final primary = face.legendRect(KeyLegendPosition.bottomLeft)!;
      final shifted = face.legendRect(KeyLegendPosition.topLeft)!;
      expect(primary.left - keycap.left, closeTo(margin, 0.01));
      expect(shifted.left - keycap.left, closeTo(margin, 0.01));
      expect(
        keycap.bottom - primary.bottom,
        greaterThanOrEqualTo(margin * 0.8),
      );
    });

    test('only the phone preset follows Shift', () {
      expect(const KeyLegendLayout.phone().isPrinted, isFalse);
      expect(const KeyLegendLayout.topLeft().isPrinted, isTrue);
      expect(const KeyLegendLayout.centered().isPrinted, isTrue);
      expect(stacked.isPrinted, isTrue);
    });
  });

  group('collisions', () {
    /// The top-right legend of a key with a [width] by [height] primary.
    Future<Rect?> topRight(
      WidgetTester tester, {
      double width = 30,
      double height = 24,
      String hint = 'hint',
    }) async {
      await pumpRows(tester, [
        [
          KeyBinding(
            action: const KeyboardAction.character('a'),
            labelBuilder: (context, info) =>
                SizedBox(width: width, height: height),
            legends: {KeyLegendPosition.topRight: KeyLegend(hint)},
          ),
          for (var i = 0; i < 3; i++) KeyBinding.character('x'),
        ],
      ]);
      return faceOf(tester).legendRect(KeyLegendPosition.topRight);
    }

    testWidgets('a secondary legend shrinks as the primary grows, then hides', (
      tester,
    ) async {
      final small = await topRight(tester, width: 5, height: 4);
      final medium = await topRight(tester);
      final large = await topRight(tester, hint: 'a very long hint');
      expect(small, isNotNull);
      expect(medium, isNotNull);
      expect(medium!.height, lessThan(small!.height));
      expect(large, isNull);
    });
  });

  testWidgets('bottom and front legends stay clear of each other', (
    tester,
  ) async {
    await pumpRows(
      tester,
      [
        [
          const KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
            legends: {
              KeyLegendPosition.bottomCenter: KeyLegend('bot'),
              KeyLegendPosition.frontCenter: KeyLegend('fr'),
            },
          ),
        ],
      ],
      width: 800,
      theme: KeyboardTheme.materialLight.copyWith(keyHeight: 52),
    );
    final face = faceOf(tester);
    final bottom = face.legendRect(KeyLegendPosition.bottomCenter)!;
    final front = face.legendRect(KeyLegendPosition.frontCenter)!;
    expect(bottom.overlaps(front), isFalse);
  });

  group('printed legends', () {
    testWidgets('win at their position over the generated hint', (
      tester,
    ) async {
      await pumpRows(tester, [
        [
          KeyBinding.character(
            '1',
            shifted: '!',
            legends: const {KeyLegendPosition.topRight: KeyLegend('X')},
          ),
        ],
      ]);
      expect(find.text('X'), findsOneWidget);
      expect(find.text('!'), findsNothing);
    });

    testWidgets('suppress a generated hint of the same text elsewhere', (
      tester,
    ) async {
      await pumpRows(tester, [
        [
          KeyBinding.character(
            '1',
            shifted: '!',
            legends: const {KeyLegendPosition.topLeft: KeyLegend('!')},
          ),
        ],
      ]);
      expect(find.text('!'), findsOneWidget);
    });

    testWidgets('always show, whatever showKeyHints says', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: keymapOf([
          [
            KeyBinding.character(
              '1',
              legends: const {KeyLegendPosition.topRight: KeyLegend('X')},
            ),
          ],
        ]),
      );
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardTheme.materialLight,
          behavior: const KeyboardBehavior(showKeyHints: false),
          feedback: KeyboardFeedback.none,
        ),
      );
      expect(find.text('X'), findsOneWidget);
    });
  });

  testWidgets('legends respect text scaling without growing the key', (
    tester,
  ) async {
    Future<(Size, List<Rect>)> pump(double scale) async {
      await pumpRows(tester, [
        [
          KeyBinding.character(
            '1',
            shifted: '!',
            legends: const {
              KeyLegendPosition.bottomCenter: KeyLegend('bottom'),
              KeyLegendPosition.topLeft: KeyLegend('left'),
            },
          ),
          for (var i = 0; i < 9; i++) KeyBinding.character('x'),
        ],
      ], textScale: scale);
      final face = faceOf(tester);
      return (
        face.size,
        [
          for (final position in KeyLegendPosition.values)
            ?face.legendRect(position),
        ],
      );
    }

    final (size, rects) = await pump(1);
    for (final scale in [2.0, 3.0]) {
      final (scaledSize, scaledRects) = await pump(scale);
      expect(scaledSize, size);
      for (final rect in scaledRects) {
        expect(size.width + 16, greaterThanOrEqualTo(rect.width));
        expect(size.height + 16, greaterThanOrEqualTo(rect.height));
      }
    }
  });

  testWidgets('legends are not part of the semantics', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpRows(tester, [
      [
        KeyBinding.character(
          '1',
          semanticLabel: 'one',
          shifted: '!',
          legends: const {KeyLegendPosition.bottomCenter: KeyLegend('bottom')},
        ),
      ],
    ]);
    expect(find.bySemanticsLabel('one'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('bottom|!')), findsNothing);
    semantics.dispose();
  });

  testWidgets('Shift swaps the primary legend and the hint', (tester) async {
    final harness = await pumpRows(tester, [
      [shiftedKey, const KeyBinding.shift()],
    ]);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('!'), findsOneWidget);

    KeyboardRuntime.of(
      harness.controller,
    ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
    await tester.pumpAndSettle();

    // The primary becomes the shifted character, and the hint the base one.
    expect(find.text('!'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    final faceRect = tester.getRect(find.byType(KeyFace).first);
    expect(
      faceOf(tester)
          .legendRect(KeyLegendPosition.center)!
          .shift(faceRect.topLeft)
          .contains(tester.getCenter(find.text('!'))),
      isTrue,
    );
  });

  testWidgets('a key with alternates hints its first one', (tester) async {
    await pumpRows(tester, [
      [
        const KeyBinding(
          action: KeyboardAction.character('e'),
          label: 'e',
          alternates: [
            KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
            KeyAlternate(action: KeyboardAction.character('è'), label: 'è'),
          ],
        ),
      ],
    ]);
    expect(find.text('é'), findsOneWidget);
    expect(find.text('è'), findsNothing);
  });

  testWidgets('an off-centre primary slides towards the middle', (
    tester,
  ) async {
    await pumpRows(
      tester,
      [
        [
          KeyBinding.character(
            '1',
            shifted: '!',
            alternates: const [
              KeyAlternate(action: KeyboardAction.character('①'), label: '①'),
            ],
          ),
        ],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        legendLayout: const KeyLegendLayout.stacked(),
      ),
    );
    // The press popup shows the same text, so take the key's own.
    Offset labelCentre() => tester.getCenter(find.text('1').first);
    final atRest = labelCentre().dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(LayeredKeyboardKey)),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(labelCentre().dy, lessThan(atRest));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an active toggle shows its active icon', (tester) async {
    final harness = await pumpRows(tester, [
      [
        const KeyBinding(
          action: KeyboardAction.shift(),
          label: '',
          icon: KeyboardIcons.arrowUp,
          activeIcon: KeyboardIcons.arrowDown,
        ),
      ],
    ]);
    expect(find.byIcon(KeyboardIcons.arrowUp), findsOneWidget);
    KeyboardRuntime.of(
      harness.controller,
    ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
    await tester.pumpAndSettle();
    expect(find.byIcon(KeyboardIcons.arrowDown), findsOneWidget);
  });

  testWidgets('an icon and text share one line, the icon first', (
    tester,
  ) async {
    const icon = KeyboardIcons.language;
    await pumpRows(tester, [
      [
        const KeyBinding(
          action: KeyboardAction.character('a'),
          label: 'a',
          legends: {
            KeyLegendPosition.bottomCenter: KeyLegend.icon(icon, text: 'lang'),
          },
        ),
      ],
    ]);
    final iconCentre = tester.getCenter(find.byIcon(icon));
    final textCentre = tester.getCenter(find.text('lang'));
    expect(iconCentre.dx, lessThan(textCentre.dx));
    expect(iconCentre.dy, moreOrLessEquals(textCentre.dy, epsilon: 1));
  });

  group('KeyLegendLayout copyWith', () {
    test('can clear every nullable field', () {
      const base = KeyLegendLayout(
        hintPosition: KeyLegendPosition.topLeft,
        shiftedPosition: KeyLegendPosition.topCenter,
        edgeInset: 0.2,
      );
      final cleared = base.copyWith(
        hintPosition: null,
        shiftedPosition: null,
        edgeInset: null,
      );
      expect(cleared.hintPosition, isNull);
      expect(cleared.shiftedPosition, isNull);
      expect(cleared.edgeInset, isNull);
      // Omitted arguments keep their value.
      expect(base.copyWith().hintPosition, KeyLegendPosition.topLeft);
      expect(base.copyWith().shiftedPosition, KeyLegendPosition.topCenter);
      expect(base.copyWith().edgeInset, 0.2);
    });
  });

  group('the primary legend', () {
    testWidgets('takes the legend style, colour and scale', (tester) async {
      await pumpRows(tester, [
        [
          const KeyBinding(
            action: KeyboardAction.character('x'),
            primaryLegend: KeyLegend(
              'X',
              style: TextStyle(color: Color(0xFFFF0000), fontSize: 33),
              scale: 2,
            ),
          ),
        ],
      ], theme: KeyboardTheme.physical());
      final style = tester.widget<Text>(find.text('X')).style!;
      expect(style.color, const Color(0xFFFF0000));
      expect(style.fontSize, closeTo(66, 0.001));
    });

    testWidgets('calls the legend builder', (tester) async {
      await pumpRows(tester, [
        [
          KeyBinding(
            action: const KeyboardAction.character('x'),
            primaryLegend: KeyLegend(
              'X',
              builder: (context, info) => const Text('built'),
            ),
          ),
        ],
      ]);
      expect(find.text('built'), findsOneWidget);
      expect(find.text('X'), findsNothing);
    });

    testWidgets('the binding label builder wins over the legend builder', (
      tester,
    ) async {
      await pumpRows(tester, [
        [
          KeyBinding(
            action: const KeyboardAction.character('x'),
            primaryLegend: KeyLegend(
              'X',
              builder: (context, info) => const Text('legend'),
            ),
            labelBuilder: (context, info) => const Text('binding'),
          ),
        ],
      ]);
      expect(find.text('binding'), findsOneWidget);
      expect(find.text('legend'), findsNothing);
    });

    testWidgets('draws an icon and its text, the icon first', (tester) async {
      const icon = KeyboardIcons.language;
      await pumpRows(tester, [
        [
          const KeyBinding(
            action: KeyboardAction.character('a'),
            primaryLegend: KeyLegend.icon(icon, text: 'Word'),
          ),
        ],
      ]);
      expect(find.byIcon(icon), findsOneWidget);
      expect(find.text('Word'), findsOneWidget);
      expect(
        tester.getCenter(find.byIcon(icon)).dx,
        lessThan(tester.getCenter(find.text('Word')).dx),
      );
    });
  });

  testWidgets('an explicit legend size is honoured at every position', (
    tester,
  ) async {
    Future<double?> sizeAt(KeyLegendPosition position) async {
      await pumpRows(
        tester,
        [
          [
            KeyBinding(
              action: const KeyboardAction.character('a'),
              label: 'a',
              legends: {
                position: const KeyLegend(
                  'legend',
                  style: TextStyle(fontSize: 23),
                ),
              },
            ),
          ],
        ],
        width: 800,
        theme: KeyboardTheme.materialLight.copyWith(keyHeight: 52),
      );
      return tester.widget<Text>(find.text('legend')).style?.fontSize;
    }

    for (final position in [
      KeyLegendPosition.topLeft,
      KeyLegendPosition.bottomCenter,
      KeyLegendPosition.frontCenter,
    ]) {
      expect(await sizeAt(position), closeTo(23, 0.001), reason: '$position');
    }
  });

  group('Shift legends', () {
    Finder shiftGlyphs() => find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          widget.painter.runtimeType.toString().contains('ShiftGlyph'),
    );

    testWidgets('a Shift key with legend text shows the text, not the arrow', (
      tester,
    ) async {
      await pumpRows(tester, [
        [const KeyBinding.shift(primaryLegend: KeyLegend('Shift'))],
      ]);
      expect(find.text('Shift'), findsOneWidget);
      expect(shiftGlyphs(), findsNothing);
    });

    testWidgets('a Shift key without legend text keeps the arrow', (
      tester,
    ) async {
      await pumpRows(tester, [
        [const KeyBinding.shift()],
      ]);
      expect(shiftGlyphs(), findsOneWidget);
    });
  });

  group('the press popup of a printed key', () {
    Finder inPopup(String text) => find.descendant(
      of: find.byKey(LayeredKeyboardWidgetKeys.pressPopup),
      matching: find.text(text),
    );

    testWidgets('shows the shifted character while the cap keeps its pair', (
      tester,
    ) async {
      final harness = await pumpRows(
        tester,
        [
          [shiftedKey, const KeyBinding.shift()],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          legendLayout: const KeyLegendLayout.stacked(),
        ),
      );
      KeyboardRuntime.of(
        harness.controller,
      ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(LayeredKeyboardKey).first),
      );
      await tester.pump();
      expect(inPopup('!'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('shows a letter as it types, not as it prints', (tester) async {
      await pumpRows(
        tester,
        [
          [KeyBinding.character('a')],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          legendLayout: const KeyLegendLayout.stacked(),
        ),
      );
      expect(find.text('A'), findsOneWidget);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(LayeredKeyboardKey)),
      );
      await tester.pump();
      expect(inPopup('a'), findsOneWidget);
      expect(inPopup('A'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a printed shifted legend shares the main printed style', (
    tester,
  ) async {
    await pumpRows(
      tester,
      [
        [shiftedKey],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        legendLayout: const KeyLegendLayout.centered(),
        keyTextStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    final main = tester.widget<Text>(find.text('1')).style!;
    final shifted = tester.widget<Text>(find.text('!')).style!;
    expect(shifted.fontWeight, main.fontWeight);
    expect(shifted.color, main.color);
    expect(shifted.fontSize, closeTo(main.fontSize! * 0.62, 0.001));
  });

  group('icon and text in right-to-left apps', () {
    const icon = KeyboardIcons.language;

    void expectIconFirst(WidgetTester tester) {
      expect(find.byIcon(icon), findsOneWidget);
      expect(find.text('lang'), findsOneWidget);
      expect(
        tester.getCenter(find.byIcon(icon)).dx,
        lessThan(tester.getCenter(find.text('lang')).dx),
      );
    }

    testWidgets('a secondary legend keeps the icon first', (tester) async {
      await pumpRows(tester, [
        [
          const KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
            legends: {
              KeyLegendPosition.bottomCenter: KeyLegend.icon(
                icon,
                text: 'lang',
              ),
            },
          ),
        ],
      ], textDirection: TextDirection.rtl);
      expectIconFirst(tester);
    });

    testWidgets('the primary legend keeps the icon first', (tester) async {
      await pumpRows(tester, [
        [
          const KeyBinding(
            action: KeyboardAction.character('a'),
            primaryLegend: KeyLegend.icon(icon, text: 'lang'),
          ),
        ],
      ], textDirection: TextDirection.rtl);
      expectIconFirst(tester);
    });
  });

  group('printed words', () {
    KeyBinding word(String label) =>
        KeyBinding(action: KeyboardAction.custom(label), label: label);

    testWidgets('a word wider than its key stays on the keycap', (
      tester,
    ) async {
      await pumpRows(
        tester,
        [
          [word('Scroll Lock'), for (var i = 0; i < 7; i++) word('F$i')],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          legendLayout: const KeyLegendLayout.stacked(),
        ),
      );
      final face = faceOf(tester);
      final rect = face.legendRect(KeyLegendPosition.bottomLeft)!;
      expect(rect.left, greaterThan(0));
      expect(rect.right, lessThan(face.size.width));
    });

    testWidgets('long and short words share one size', (tester) async {
      await pumpRows(
        tester,
        [
          [word('Delete'), word('End')],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          legendLayout: const KeyLegendLayout.stacked(),
        ),
      );
      double? sizeOf(String label) =>
          tester.widget<Text>(find.text(label)).style?.fontSize;
      expect(sizeOf('Delete'), sizeOf('End'));
    });
  });

  group('an icon key', () {
    const icon = IconData(0x41);
    const red = KeyStyle(color: Color(0xFFFF0000));
    const whole = KeyLegend.icon(icon, text: 'Word');

    final shorthands = <String, KeyBinding>{
      'Backspace': const KeyBinding.backspace(),
      'a styled copy of Backspace': const KeyBinding.backspace().copyWith(
        style: red,
      ),
      'a relabelled copy': const KeyBinding.backspace().copyWith(label: 'Del'),
      'a layer key with an icon': KeyBinding.layerTo('symbols', icon: icon),
      'a styled copy of that': KeyBinding.layerTo(
        'symbols',
        icon: icon,
      ).copyWith(style: red),
    };

    for (final MapEntry(key: name, value: binding) in shorthands.entries) {
      testWidgets('shows only the icon for $name', (tester) async {
        await pumpRows(tester, [
          [binding],
        ], width: 120);

        expect(find.byType(Icon), findsOneWidget);
        expect(find.byType(Text), findsNothing);
      });
    }

    testWidgets('keeps its text in a copy of a whole legend', (tester) async {
      await pumpRows(tester, [
        [const KeyBinding.backspace(primaryLegend: whole).copyWith(style: red)],
      ], width: 120);

      expect(find.byType(Icon), findsOneWidget);
      expect(find.text('Word'), findsOneWidget);
    });

    test('tells the two apart', () {
      const action = KeyboardAction.backspace();
      expect(
        const KeyBinding(action: action, icon: icon, label: 'Word'),
        isNot(const KeyBinding(action: action, primaryLegend: whole)),
      );
    });
  });
}
