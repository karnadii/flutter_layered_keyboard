import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/main.dart';

void main() {
  testWidgets('menu navigation: D-pad down starts Breakout', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Tap the D-pad down arm, then A: Breakout starts, ball on paddle.
    await tester.tapAt(const Offset(70, 648));
    await tester.pump();
    await tester.tapAt(const Offset(357, 619));
    await tester.pump();

    expect(find.text('LIVES 3'), findsOneWidget);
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

  testWidgets('tetris: navigate to Tetris and hard-drop with Y', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Down, down to Tetris, then A to insert it.
    await tester.tapAt(const Offset(70, 648));
    await tester.pump();
    await tester.tapAt(const Offset(70, 648));
    await tester.pump();
    await tester.tapAt(const Offset(357, 619));
    await tester.pump();
    expect(find.textContaining('LV1 NEXT'), findsOneWidget);

    // Y is hard drop: the piece locks and scores by distance fallen.
    await tester.tapAt(const Offset(315, 578));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('SCORE 000'), findsNothing);

    // START pauses Tetris too (pause menu over the game actions).
    await tester.tapAt(const Offset(228, 710));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);
  });

  testWidgets('holding D-pad down in the menu moves one step', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Hold the down arm for a second: key repeats must not cycle the
    // selection past Breakout.
    final gesture = await tester.startGesture(const Offset(70, 648));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pump();

    await tester.tapAt(const Offset(357, 619));
    await tester.pump();
    expect(find.text('LIVES 3'), findsOneWidget);
  });

  testWidgets('pause menu: End Game returns to the cartridge menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Start Snake, then open the pause menu with START.
    await tester.tapAt(const Offset(357, 619));
    await tester.pump();
    await tester.tapAt(const Offset(228, 710));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);

    // D-pad down twice highlights END GAME; A confirms it.
    await tester.tapAt(const Offset(70, 648));
    await tester.pump();
    await tester.tapAt(const Offset(70, 648));
    await tester.pump();
    expect(find.text('> END GAME'), findsOneWidget);

    await tester.tapAt(const Offset(357, 619));
    await tester.pump();
    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
  });
}
