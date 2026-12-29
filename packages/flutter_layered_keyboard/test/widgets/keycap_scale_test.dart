// A keycap's lengths follow the keyboard's scale, once.
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// A cap with an edge in pixels.
final class _EdgeCap extends CustomKeycap {
  const _EdgeCap(this.edge, this.painted);
  final double edge;
  final Set<double> painted;

  @override
  Path face(Path outline, KeycapState state) => outline;

  @override
  KeycapStyle scaled(double scaleFactor) =>
      _EdgeCap(edge * scaleFactor, painted);

  @override
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  ) => painted.add(edge);
}

Keymap _keymap(List<List<RowItem>> rows) =>
    Keymap(name: 'k', layers: [KeyboardLayer.rows('base', rows)]);

Future<void> _pump(WidgetTester tester, Widget child, {double width = 400}) =>
    tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a theme keycap shadow scales once with the keyboard', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(
      keymap: _keymap([
        [KeyBinding.character('a')],
      ]),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight.copyWith(
          keycap: const FlatKeycap(elevation: 2),
        ),
        sizing: const KeyboardSizing.stretched(
          width: 600,
          baseWidth: 400,
          minWidth: 0,
          maxWidth: 2000,
          minScale: 0.5,
          maxScale: 2,
        ),
        feedback: KeyboardFeedback.none,
      ),
      width: 800,
    );
    await tester.pumpAndSettle();
    final shadow = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((box) => box.boxShadow?.isNotEmpty ?? false)
        .boxShadow!
        .single;
    // elevation 2 at scale 1.5
    expect(shadow.offset.dy, 3.0);
  });

  testWidgets('and so does the cap of one key', (tester) async {
    final controller = LayeredKeyboardController(
      keymap: _keymap([
        [
          const KeyBinding(
            action: KeyboardAction.character('a'),
            style: KeyStyle(keycap: FlatKeycap(elevation: 2)),
          ),
        ],
      ]),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        sizing: const KeyboardSizing.stretched(
          width: 600,
          baseWidth: 400,
          minWidth: 0,
          maxWidth: 2000,
          minScale: 0.5,
          maxScale: 2,
        ),
        feedback: KeyboardFeedback.none,
      ),
      width: 800,
    );
    await tester.pumpAndSettle();
    final shadow = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((box) => box.boxShadow?.isNotEmpty ?? false)
        .boxShadow!
        .single;
    // elevation 2 at scale 1.5
    expect(shadow.offset.dy, 3.0);
  });

  testWidgets('a custom keycap can scale its own lengths', (tester) async {
    final controller = LayeredKeyboardController(
      keymap: _keymap([
        [KeyBinding.character('a')],
      ]),
    );
    addTearDown(controller.dispose);
    final edges = <double>{};
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight.copyWith(keycap: _EdgeCap(2, edges)),
        sizing: const KeyboardSizing.stretched(
          width: 600,
          baseWidth: 400,
          minWidth: 0,
          maxWidth: 2000,
          minScale: 0.5,
          maxScale: 2,
        ),
        feedback: KeyboardFeedback.none,
      ),
      width: 800,
    );
    await tester.pumpAndSettle();
    expect(edges, {3.0});
  });
}
