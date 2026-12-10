import 'package:flutter_layered_keyboard_example/radial_menu_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final place in RadialMenuPlace.values) {
    testWidgets('the menu clears the text from "${place.label}"', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RadialMenuExample())),
      );
      await tester.tap(find.text(place.label));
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
    });
  }
}
