import 'package:flutter_layered_keyboard_example/radial_menu_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _chip(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

/// The placement segment named [label] (the status chip shows the same
/// text, so a bare text finder would match twice).
Finder _segment(String label) => find.descendant(
  of: find.byType(SegmentedButton<RadialMenuPlace>),
  matching: find.text(label),
);

void main() {
  testWidgets('the page shows its placement and no action yet', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RadialMenuExample())),
    );
    await tester.pumpAndSettle();

    expect(_chip(tester, const Key('radial-menu-place')), 'G V');
    expect(_chip(tester, const Key('radial-menu-action')), 'none yet');

    await tester.ensureVisible(_segment('Own key'));
    await tester.tap(_segment('Own key'));
    await tester.pumpAndSettle();
    expect(_chip(tester, const Key('radial-menu-place')), 'Own key');
  });

  testWidgets('the size slider resizes a floating menu only', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RadialMenuExample())),
    );
    await tester.pumpAndSettle();
    final region = find.byKey(const ValueKey('region:edit'));
    final before = tester.getSize(region).width;
    double sliderValue() => tester.widget<Slider>(find.byType(Slider)).value;
    expect(sliderValue(), 0.8);

    await tester.ensureVisible(find.byType(Slider));
    await tester.tapAt(
      tester.getRect(find.byType(Slider)).centerRight - const Offset(30, 0),
    );
    await tester.pumpAndSettle();
    expect(sliderValue(), greaterThan(0.8));
    expect(tester.getSize(region).width, greaterThan(before));
    expect(tester.takeException(), isNull);

    // Its own key is full-sized, so the slider goes away there.
    await tester.ensureVisible(_segment('Own key'));
    await tester.tap(_segment('Own key'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
  });

  for (final place in RadialMenuPlace.values) {
    testWidgets('the menu clears the text from "${place.label}"', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RadialMenuExample())),
      );
      await tester.ensureVisible(_segment(place.label));
      await tester.tap(_segment(place.label));
      await tester.pumpAndSettle();
      final text = tester
          .widget<TextField>(find.byKey(const Key('radial-menu-text')))
          .controller!;
      expect(text.text, isNotEmpty);

      // The last item is at the right end of the arc.
      await tester.drag(
        find.byKey(const ValueKey('region:edit')),
        const Offset(80, -10),
      );
      await tester.pumpAndSettle();

      expect(text.text, isEmpty);
      expect(_chip(tester, const Key('radial-menu-action')), 'clear');
    });
  }
}
