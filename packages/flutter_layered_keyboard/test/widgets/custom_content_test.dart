import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Custom key widgets, corner hints and the theme values that style them.
void main() {
  Widget Function(BuildContext, KeyLabelInfo) tagged(
    String name, [
    List<KeyLabelInfo>? seen,
  ]) => (context, info) {
    seen?.add(info);
    return Text('$name:${info.surface.name}');
  };

  testWidgets('a label builder draws the key, preview and alternates', (
    tester,
  ) async {
    final seen = <KeyLabelInfo>[];
    final theme = KeyboardTheme.materialLight.copyWith(
      popup: const KeyboardPopupTheme(shouldHighlightSourceKey: true),
    );
    await pumpRows(tester, [
      [
        KeyBinding(
          action: const KeyboardAction.character('r'),
          labelBuilder: tagged('root', seen),
          alternates: [
            KeyAlternate.character('2', labelBuilder: tagged('first')),
            KeyAlternate.character('3', labelBuilder: tagged('second')),
          ],
        ),
      ],
    ], theme: theme);

    expect(find.text('root:key'), findsOneWidget);
    expect(seen.last.color, theme.textColor);
    expect(seen.last.isUpperCase, isFalse);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('root:key')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('root:pressPopup'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('first:alternate'), findsOneWidget);
    expect(find.text('second:alternate'), findsOneWidget);
    expect(find.text('root:sourceHighlight'), findsOneWidget);
    expect(
      find.byKey(LayeredKeyboardWidgetKeys.sourceKeyHighlight),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(LayeredKeyboardWidgetKeys.alternatesPopup), findsNothing);
  });

  testWidgets('the source key copy uses the popup font', (tester) async {
    await pumpRows(
      tester,
      [
        [
          KeyBinding(
            action: const KeyboardAction.character('a'),
            label: 'a',
            alternates: [
              KeyAlternate.character('1'),
              KeyAlternate.character('2'),
            ],
          ),
        ],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        popup: const KeyboardPopupTheme(
          shouldHighlightSourceKey: true,
          textStyle: TextStyle(fontFamily: 'Brand'),
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final copy = find.descendant(
      of: find.byKey(LayeredKeyboardWidgetKeys.sourceKeyHighlight),
      matching: find.byType(RichText),
    );
    expect(tester.widget<RichText>(copy).text.style!.fontFamily, 'Brand');
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a builder-only alternate gives no corner hint', (tester) async {
    await pumpRows(tester, [
      [
        KeyBinding(
          action: const KeyboardAction.character('a'),
          label: 'a',
          alternates: [
            KeyAlternate(
              action: const KeyboardAction.character('Z'),
              labelBuilder: tagged('alt'),
            ),
          ],
        ),
        KeyBinding(
          action: const KeyboardAction.character('b'),
          label: 'b',
          legends: {
            KeyLegendPosition.topRight: KeyLegend(
              null,
              builder: tagged('badge'),
            ),
          },
        ),
      ],
    ]);

    expect(find.text('Z'), findsNothing);
    expect(find.text('badge:hint'), findsOneWidget);
  });

  testWidgets('hint color and size come from the theme', (tester) async {
    await pumpRows(
      tester,
      const [
        [
          KeyBinding(
            action: KeyboardAction.character('a'),
            label: 'a',
            legends: {KeyLegendPosition.topRight: KeyLegend('1')},
          ),
        ],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        hintColor: const Color(0xFF112233),
        hintFontSize: 11,
      ),
    );

    final style = tester.widget<Text>(find.text('1')).style!;
    expect(style.color, const Color(0xFF112233));
    expect(style.fontSize, 11);
  });

  testWidgets('a scaling hint follows the key width', (tester) async {
    final theme = KeyboardTheme.materialLight.copyWith(
      shouldScaleHintWithKey: true,
    );
    const key = KeyBinding(
      action: KeyboardAction.character('a'),
      label: 'a',
      legends: {KeyLegendPosition.topRight: KeyLegend('1')},
    );
    double hintSize() => tester.widget<Text>(find.text('1')).style!.fontSize!;

    await pumpRows(tester, const [
      [key],
    ], theme: theme);
    expect(hintSize(), 12);

    await pumpRows(tester, [
      [key, for (var i = 0; i < 9; i++) KeyBinding.character('x')],
    ], theme: theme);
    expect(hintSize(), lessThan(12));
    expect(hintSize(), greaterThanOrEqualTo(8));
  });

  testWidgets('the hint moves inwards on a rounder key', (tester) async {
    const key = KeyBinding(
      action: KeyboardAction.character('q'),
      label: 'q',
      legends: {KeyLegendPosition.topRight: KeyLegend('1')},
    );
    Future<double> inset(double radius) async {
      await pumpRows(
        tester,
        const [
          [key],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          keyBorderRadius: BorderRadius.circular(radius),
        ),
      );
      return tester.getRect(find.byType(LayeredKeyboardKey)).right -
          tester.getRect(find.text('1')).right;
    }

    final slightlyRounded = await inset(2);
    expect(await inset(20), greaterThan(slightlyRounded));
  });

  testWidgets('keyBorder outlines keys and modifierActiveColor marks them', (
    tester,
  ) async {
    const border = BorderSide(color: Color(0xFF445566), width: 2);
    const active = Color(0xFF778899);
    final harness = await pumpRows(
      tester,
      const [
        [
          KeyBinding(
            action: KeyboardAction.modifier(ModifierType.ctrl),
            label: 'ctrl',
            role: KeyRole.character,
          ),
        ],
      ],
      theme: KeyboardTheme.materialLight.copyWith(
        keyBorder: border,
        modifierActiveColor: active,
      ),
    );

    await tester.tap(find.text('ctrl'));
    await tester.pumpAndSettle();
    expect(harness.controller.isModifierActive(ModifierType.ctrl), isTrue);

    final decoration =
        tester
                .widget<AnimatedContainer>(
                  find
                      .ancestor(
                        of: find.text('ctrl'),
                        matching: find.byType(AnimatedContainer),
                      )
                      .first,
                )
                .decoration!
            as BoxDecoration;
    expect(decoration.color, active);
    expect(decoration.border, const Border.fromBorderSide(border));
  });

  testWidgets('gapAboveKey moves the alternates popup up', (tester) async {
    Future<double> popupBottomGap(double? gap) async {
      await pumpRows(
        tester,
        [
          [
            KeyBinding(
              action: const KeyboardAction.character('a'),
              label: 'a',
              alternates: [
                KeyAlternate.character('1'),
                KeyAlternate.character('2'),
              ],
            ),
          ],
        ],
        theme: KeyboardTheme.materialLight.copyWith(
          popup: KeyboardPopupTheme(gapAboveKey: gap),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final bottom = tester
          .getRect(find.byKey(LayeredKeyboardWidgetKeys.alternateCell(0)))
          .bottom;
      await gesture.up();
      await tester.pumpAndSettle();
      return bottom;
    }

    final standard = await popupBottomGap(null);
    final wider = await popupBottomGap(16);

    expect(standard - wider, moreOrLessEquals(10, epsilon: 0.5));
  });

  testWidgets('showLongPressSemantics controls the long-press action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpRows(tester, const [
      [
        KeyBinding(
          action: KeyboardAction.character('a'),
          label: 'a',
          semanticLabel: 'offered',
          showLongPressSemantics: true,
        ),
        KeyBinding(
          action: KeyboardAction.custom('pi'),
          label: 'pi',
          semanticLabel: 'hidden',
          showLongPressSemantics: false,
        ),
      ],
    ]);

    bool offersLongPress(String label) => tester
        .getSemantics(find.bySemanticsLabel(label))
        .getSemanticsData()
        .hasAction(SemanticsAction.longPress);

    expect(offersLongPress('offered'), isTrue);
    expect(offersLongPress('hidden'), isFalse);
    semantics.dispose();
  });
}
