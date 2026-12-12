import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/main.dart';

void main() {
  testWidgets('boots to the cartridge menu with a full deck', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    expect(find.text('LAYERBOY'), findsWidgets);

    // The boot logo gives way to the cartridge menu.
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
    expect(find.text('SNAKE'), findsOneWidget);
    expect(find.text('BREAKOUT'), findsOneWidget);
    expect(find.text('TETRIS'), findsOneWidget);
    expect(find.text('2048'), findsOneWidget);

    // Two empty slots follow the written cartridges.
    expect(find.text('EMPTY SLOT'), findsNWidgets(2));
    expect(find.text('NO PAK'), findsNWidgets(2));

    // The deck: face buttons and system keys are all on the shell.
    for (final label in ['X', 'Y', 'A', 'B', 'FN', 'SEL', 'START']) {
      expect(find.text(label), findsOneWidget, reason: 'missing key $label');
    }
  });

  testWidgets('menu rows shrink so all slots fit a short screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    expect(find.text('EMPTY SLOT'), findsNWidgets(2));

    // The bezel ends at y=422 on a 360x640 screen (36 strip + deck +
    // 24 model line below it); with six rows the footer would land
    // past it, so the rows must have shrunk to keep it inside.
    final footerBottom = tester
        .getBottomLeft(find.text('A - START    SEL - SHELL'))
        .dy;
    expect(footerBottom, lessThan(422));
  });
}
