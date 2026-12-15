import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What KLE's font sizes and colours do once a board is drawn.
void main() {
  /// Pumps a `!\n1` key at KLE font size [size], and returns the drawn
  /// styles of its main and shifted legends.
  Future<(TextStyle, TextStyle)> pumpLegend(
    WidgetTester tester,
    int size,
  ) async {
    tester.view.physicalSize = const Size(300, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final kle = KleLayout.parse('[[{"a":4,"f":$size,"t":"#ff0000"},"!\\n1"]]');
    final keymap = Keymap(
      name: 'kle-legend',
      layers: [kle.toLayer('base', layoutId: 'kle', importColors: true)],
      layouts: [kle.toLayout()],
    );
    keymap.validate();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KeymapView(
            keymap: keymap,
            theme: KeyboardTheme.physical(),
            sizing: const KeyboardSizing.units(unitSize: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (
      tester.widget<Text>(find.text('1')).style!,
      tester.widget<Text>(find.text('!')).style!,
    );
  }

  testWidgets('f:9 scales the main and shifted legends together', (
    tester,
  ) async {
    final (main3, shifted3) = await pumpLegend(tester, 3);
    final (main9, shifted9) = await pumpLegend(tester, 9);

    expect(main9.color, const Color(0xFFFF0000));
    expect(main9.fontSize! / main3.fontSize!, closeTo(3, 0.001));
    expect(shifted9.fontSize! / shifted3.fontSize!, closeTo(3, 0.001));
  });
}
