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

    // The deck: face buttons and system keys are all on the shell.
    for (final label in ['X', 'Y', 'A', 'B', 'FN', 'SEL', 'START']) {
      expect(find.text(label), findsOneWidget, reason: 'missing key $label');
    }
  });

  testWidgets('landscape puts the deck beside the screen', (tester) async {
    tester.view.physicalSize = const Size(873, 393);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
    for (final label in ['X', 'Y', 'A', 'B', 'FN', 'SEL', 'START']) {
      expect(find.text(label), findsOneWidget, reason: 'missing key $label');
    }

    // The split grips drive the same shell: D-pad (left grip) down
    // selects Breakout, then A (right grip) opens its difficulty
    // screen.
    await tester.tapAt(const Offset(86, 301));
    await tester.pump();
    await tester.tapAt(const Offset(825, 133));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('SELECT DIFFICULTY'), findsOneWidget);
    // The menu row (switching out) and the difficulty title.
    expect(find.text('BREAKOUT'), findsWidgets);
  });
}
