import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// Slow and sliding presses with the package's own keymaps, in a real field
/// under LayeredKeyboardInput with default settings.
void main() {
  Future<(TextEditingController, List<String>)> pump(
    WidgetTester tester,
    TextInputType type, {
    TextInputAction? action,
    bool obscure = false,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final text = TextEditingController();
    final submitted = <String>[];
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (c, _, _) => builder(c),
        ),
        builder: (context, child) => LayeredKeyboardInput(child: child!),
        home: Align(
          alignment: Alignment.topCenter,
          child: EditableText(
            controller: text,
            focusNode: focus,
            keyboardType: type,
            textInputAction: action,
            obscureText: obscure,
            onSubmitted: submitted.add,
            style: const TextStyle(fontSize: 16),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF000000),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    return (text, submitted);
  }

  Future<void> hold(
    WidgetTester tester,
    Finder key,
    int ms, {
    Offset drift = Offset.zero,
  }) async {
    final g = await tester.startGesture(tester.getCenter(key));
    await tester.pump(const Duration(milliseconds: 20));
    if (drift != Offset.zero) await g.moveBy(drift);
    await tester.pump(Duration(milliseconds: ms - 20));
    await g.up();
    await tester.pumpAndSettle();
  }

  Finder key(String label) => find.byWidgetPredicate(
    (w) => w is LayeredKeyboardKey && w.binding.label == label,
  );
  Finder act<T>() => find.byWidgetPredicate(
    (w) => w is LayeredKeyboardKey && w.binding.action is T,
  );

  Future<void> clear(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('a digit held 350 ms types the digit', (tester) async {
    final (text, _) = await pump(
      tester,
      TextInputType.number,
      action: TextInputAction.done,
    );
    await hold(tester, key('5').first, 350);
    expect(text.text, '5');
    await clear(tester);
  });

  testWidgets('Enter held 350 ms submits', (tester) async {
    final (_, submitted) = await pump(
      tester,
      TextInputType.text,
      action: TextInputAction.done,
    );
    await hold(tester, act<EnterAction>().first, 350);
    expect(submitted, hasLength(1));
    await clear(tester);
  });

  testWidgets('123 held 350 ms opens the numbers page', (tester) async {
    await pump(tester, TextInputType.text);
    await hold(tester, act<LayerToAction>().first, 350);
    expect(key('q'), findsNothing);
    await clear(tester);
  });

  testWidgets('Shift held 350 ms gives one capital', (tester) async {
    final (text, _) = await pump(tester, TextInputType.text);
    await hold(tester, act<ShiftAction>().first, 350);
    await hold(tester, key('q').first, 60);
    expect(text.text, 'Q');
    await clear(tester);
  });

  testWidgets('a quick tap that slides 25 px on Space or a digit types it', (
    tester,
  ) async {
    final (text, _) = await pump(
      tester,
      TextInputType.number,
      action: TextInputAction.done,
    );
    await hold(tester, key('5').first, 80, drift: const Offset(25, 0));
    expect(text.text, '5');
    await clear(tester);
  });

  testWidgets('letters typed while a thumb holds Shift are capitals', (
    tester,
  ) async {
    final (text, _) = await pump(tester, TextInputType.text);
    final shift = await tester.startGesture(
      tester.getCenter(act<ShiftAction>().first),
      pointer: 90,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await hold(tester, key('q').first, 60);
    await hold(tester, key('w').first, 60);
    await shift.up();
    await tester.pumpAndSettle();
    expect(text.text, 'QW');
    await clear(tester);
  });
}
