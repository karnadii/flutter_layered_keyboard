import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/free_form_geometry_example.dart';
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
    const MaterialApp(home: Scaffold(body: FreeFormGeometryExample())),
  );
  await tester.pumpAndSettle();
}

String _typed(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('free-form-field')))
    .controller!
    .text;

Rect _cellOf(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate(
    (Widget widget) =>
        widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

Future<void> _tapLabel(WidgetTester tester, String label) async {
  await tester.tapAt(_cellOf(tester, label).center);
  await tester.pump();
}

void main() {
  testWidgets('the tilted split halves and shaped keys type where they '
      'lie', (tester) async {
    await _pumpPage(tester);
    expect(_typed(tester), '');

    // Q sits on the rotated left half; its centre is a real hit.
    await _tapLabel(tester, 'Q');
    expect(_typed(tester), 'q');

    // The bottom row: polygon pentagon, regular octagon, custom outline.
    await _tapLabel(tester, '★');
    expect(_typed(tester), 'q★');
    await _tapLabel(tester, '◆');
    expect(_typed(tester), 'q★◆');
    await _tapLabel(tester, '»');
    expect(_typed(tester), 'q★◆»');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the switch shows the triangle and rhombus tessellations, '
      'still typing', (tester) async {
    await _pumpPage(tester);

    await tester.tap(find.text('Triangles'));
    await tester.pumpAndSettle();
    await _tapLabel(tester, 'Q');
    expect(_typed(tester), 'q');

    await tester.tap(find.text('Rhombi'));
    await tester.pumpAndSettle();
    await _tapLabel(tester, 'W');
    expect(_typed(tester), 'qw');
    expect(tester.takeException(), isNull);
  });
}
