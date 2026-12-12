import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/main.dart';

void main() {
  testWidgets('menu navigation: D-pad down selects the next cartridge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Tap the D-pad down arm, then A: Breakout has no cartridge yet.
    await tester.tapAt(const Offset(70, 648));
    await tester.pump();
    await tester.tapAt(const Offset(357, 619));
    await tester.pump();

    expect(find.text('NO CARTRIDGE INSERTED'), findsOneWidget);
  });

  testWidgets('steering up turns the snake', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Tap A to insert Snake.
    await tester.tapAt(const Offset(357, 619));
    await tester.pump();
    expect(find.text('GAME OVER'), findsNothing);

    // Tap the D-pad up arm immediately after starting, before the
    // first step turns the snake right any further.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(70, 584));
    await tester.pump();

    // On the portrait board the head starts at (6, 12): heading right
    // it dies at the right wall after 11 steps (~1.9s); turned up it
    // is still alive near the top row at 2.0s and dies there at ~2.2s.
    await tester.pump(const Duration(milliseconds: 2000));
    expect(
      find.text('GAME OVER'),
      findsNothing,
      reason: 'up tap did not turn the snake (died at the right wall)',
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('GAME OVER'), findsOneWidget);
  });
}
