import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/free_form_geometry_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the hexagons geometry mode types on its hexagons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: FreeFormGeometryExample())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hexagons'));
    await tester.pumpAndSettle();

    Rect cellOf(String label) => tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is LayeredKeyboardKey && widget.binding.label == label,
      ),
    );
    TextEditingController field() => tester
        .widget<TextField>(find.byKey(const Key('free-form-field')))
        .controller!;

    await tester.tapAt(cellOf('Q').center);
    await tester.pump();
    await tester.tapAt(cellOf('W').center);
    await tester.pump();

    expect(field().text, 'qw');
    // The hexagon layout resolves with every key its whole cell.
    expect(hexagonKeymap.layout('hexagons'), isNotNull);
    await tester.pump(const Duration(milliseconds: 100));
  });
}
