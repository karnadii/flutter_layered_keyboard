// A popup is in the app's overlay, and still finds the keyboard's scope, theme
// and text style.
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Accent extends KeyboardThemeExtension<_Accent> {
  const _Accent(this.color);
  final Color color;
  @override
  _Accent copyWith({Color? color}) => _Accent(color ?? this.color);
  @override
  _Accent lerp(_Accent other, double t) =>
      _Accent(Color.lerp(color, other.color, t)!);
}

Widget _label(BuildContext context, KeyLabelInfo info) {
  final accent = LayeredKeyboardScope.of(context).theme.extension<_Accent>()!;
  return Text('x:${info.surface.name}', style: TextStyle(color: accent.color));
}

void main() {
  testWidgets('a label builder can read theme tokens in the popups too', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'k',
        layers: [
          KeyboardLayer.rows('base', [
            [
              KeyBinding(
                action: const KeyboardAction.character('x'),
                semanticLabel: 'x',
                labelBuilder: _label,
                alternates: [
                  KeyAlternate.character('y', labelBuilder: _label),
                  KeyAlternate.character('z', labelBuilder: _label),
                ],
              ),
            ],
          ]),
        ],
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 400,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight.copyWith(
                  extensions: {_Accent: const _Accent(Color(0xFFFF0000))},
                ),
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('x:key'), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('x:key')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull, reason: 'press preview');
    expect(find.text('x:pressPopup'), findsOneWidget);

    await tester.pump(kLongPressTimeout);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: 'alternates popup');
    expect(find.text('x:alternate'), findsNWidgets(2));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the popups keep the text style around the keyboard', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 'k',
        layers: [
          KeyboardLayer.rows('base', [
            [
              KeyBinding(
                action: const KeyboardAction.character('x'),
                labelBuilder: (context, info) => Text(
                  '${info.surface.name}:'
                  '${DefaultTextStyle.of(context).style.fontFamily}',
                ),
              ),
            ],
          ]),
        ],
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: 'Own'),
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('key:Own')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('pressPopup:Own'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
