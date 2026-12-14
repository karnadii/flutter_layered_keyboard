import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/tap_dance_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpPage(WidgetTester tester) async {
  _tallView(tester);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: TapDanceExample())),
  );
  await tester.pumpAndSettle();
}

String _typed(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('tap-dance-field')))
    .controller!
    .text;

Finder _behaviorKey<T extends KeyBehavior>() => find.byWidgetPredicate(
  (Widget widget) =>
      widget is LayeredKeyboardKey &&
      widget.binding.action is BehaviorAction &&
      (widget.binding.action as BehaviorAction).behavior is T,
);

Future<void> _tapCenter(WidgetTester tester, Finder finder) async {
  await tester.tapAt(tester.getCenter(finder));
  await tester.pump();
}

void main() {
  testWidgets('a single tap types a after the tapping term', (tester) async {
    await _pumpPage(tester);

    await _tapCenter(tester, _behaviorKey<TapDanceBehavior>());
    expect(_typed(tester), '', reason: 'still dancing');
    await tester.pump(const Duration(milliseconds: 250));
    expect(_typed(tester), 'a');
  });

  testWidgets('a double tap types b, and Shift morphs the slash key to a '
      'question mark', (tester) async {
    await _pumpPage(tester);

    final Finder dance = _behaviorKey<TapDanceBehavior>();
    await _tapCenter(tester, dance);
    await _tapCenter(tester, dance);
    await tester.pump(const Duration(milliseconds: 250));
    expect(_typed(tester), 'b');

    await _tapCenter(
      tester,
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is LayeredKeyboardKey &&
            widget.binding.action is ShiftAction,
      ),
    );
    await _tapCenter(tester, _behaviorKey<ModMorphBehavior>());
    await tester.pump(const Duration(milliseconds: 100));
    expect(_typed(tester), 'b?');
    expect(tester.takeException(), isNull);
  });
}
