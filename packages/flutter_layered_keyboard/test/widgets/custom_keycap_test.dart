// Uses only the public library: a host can write this cap without src/.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A cap that paints a diagonal band across the key and counts its paints.
final class _DiagonalKeycap extends CustomKeycap {
  const _DiagonalKeycap();

  static int paints = 0;

  @override
  Path face(Path outline, KeycapState state) {
    final bounds = outline.getBounds();
    return Path()..addRect(
      Rect.fromLTRB(
        bounds.left + bounds.width * 0.2,
        bounds.top + bounds.height * 0.3,
        bounds.right - bounds.width * 0.2,
        bounds.bottom - bounds.height * 0.1,
      ),
    );
  }

  @override
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  ) {
    paints++;
    canvas.drawPath(outline, Paint()..color = colors.key);
    canvas.drawLine(
      outline.getBounds().topLeft,
      outline.getBounds().bottomRight,
      Paint()
        ..color = colors.rim
        ..strokeWidth = 3,
    );
  }

  KeycapStyle copyWith() => const _DiagonalKeycap();

  @override
  KeycapStyle lerpTo(KeycapStyle other, double t) => t < 0.5 ? this : other;

  @override
  bool operator ==(Object other) => other is _DiagonalKeycap;

  @override
  int get hashCode => (_DiagonalKeycap).hashCode;
}

/// A cap whose face moves sideways and records the presses it is asked for.
final class _SlidingKeycap extends CustomKeycap {
  const _SlidingKeycap();

  /// Every press [pressOffset] was called with since the test cleared it.
  static final List<double> presses = [];

  @override
  Offset pressOffset(Size size, double press) {
    presses.add(press);
    return Offset(40 * press, 0);
  }

  @override
  Path face(Path outline, KeycapState state) => outline;

  @override
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  ) {
    canvas.drawPath(outline, Paint()..color = colors.key);
  }

  KeycapStyle copyWith() => const _SlidingKeycap();

  @override
  KeycapStyle lerpTo(KeycapStyle other, double t) => t < 0.5 ? this : other;

  @override
  bool operator ==(Object other) => other is _SlidingKeycap;

  @override
  int get hashCode => (_SlidingKeycap).hashCode;
}

Keymap _keymap() => Keymap(
  name: 'custom',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [KeyBinding.character('a'), KeyBinding.character('b')],
    ]),
  ],
);

Future<void> _pump(WidgetTester tester, KeyboardTheme theme) async {
  final controller = LayeredKeyboardController(keymap: _keymap());
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: Center(
          child: SizedBox(
            width: 400,
            child: LayeredKeyboard(
              controller: controller,
              theme: theme,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a custom cap paints through the theme', (tester) async {
    _DiagonalKeycap.paints = 0;
    await _pump(
      tester,
      KeyboardTheme.materialLight.copyWith(keycap: const _DiagonalKeycap()),
    );
    expect(_DiagonalKeycap.paints, greaterThan(0));
  });

  testWidgets('a key style cap replaces the theme cap', (tester) async {
    _DiagonalKeycap.paints = 0;
    final keymap = Keymap(
      name: 'custom',
      defaultLayerName: 'base',
      layers: [
        KeyboardLayer.rows('base', [
          [
            const KeyBinding(
              action: KeyboardAction.character('a'),
              style: KeyStyle(keycap: _DiagonalKeycap()),
            ),
            KeyBinding.character('b'),
          ],
        ]),
      ],
    );
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Center(
            child: SizedBox(
              width: 400,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight.copyWith(
                  keycap: const FlatKeycap(),
                ),
                feedback: KeyboardFeedback.none,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_DiagonalKeycap.paints, greaterThan(0));
  });

  testWidgets('the legends follow the face at the current press', (
    tester,
  ) async {
    _SlidingKeycap.presses.clear();
    await _pump(
      tester,
      KeyboardTheme.materialLight.copyWith(keycap: const _SlidingKeycap()),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    _SlidingKeycap.presses.clear();

    await tester.pump(const Duration(milliseconds: 25));
    expect(_SlidingKeycap.presses, isNotEmpty);
    expect(
      _SlidingKeycap.presses.every((press) => press > 0 && press < 1),
      isTrue,
      reason: 'the face is asked for the press it paints, not its end',
    );

    // The whole offset moves the legends, sideways included.
    final shifts = tester
        .widgetList<Transform>(
          find.ancestor(of: find.text('a'), matching: find.byType(Transform)),
        )
        .map((transform) => transform.transform.storage[12])
        .where((dx) => dx != 0);
    expect(shifts, isNotEmpty);

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
