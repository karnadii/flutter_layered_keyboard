import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('menu navigation: D-pad down starts Breakout', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Tap the D-pad down arm, then A twice (cartridge, then the
    // difficulty confirm): Breakout starts, ball on paddle.
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();

    expect(find.text('LIVES 3'), findsOneWidget);
  });

  testWidgets('empty slots deny entry and stay in the menu', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    expect(find.text('EMPTY SLOT'), findsNWidgets(2));
    expect(find.text('NO PAK'), findsNWidgets(2));

    // Down four times from Snake reaches the first empty slot
    // (Breakout, Tetris, 2048, then empty)...
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(const Offset(88, 730));
      await tester.pump();
    }
    // ...and A answers with a denial, staying in the menu.
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
    expect(find.text('NO CARTRIDGE INSERTED'), findsOneWidget);

    // One more down reaches the second empty slot, with the same answer.
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
    expect(find.text('NO CARTRIDGE INSERTED'), findsOneWidget);
  });

  testWidgets('steering up turns the snake', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Tap A to insert Snake, and A again to confirm the difficulty.
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('GAME OVER'), findsNothing);

    // Tap the D-pad up arm immediately after starting, before the
    // first step turns the snake right any further.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(88, 646));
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
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.textContaining('LV1 NEXT'), findsOneWidget);

    // Y is hard drop: the piece locks and scores by distance fallen.
    await tester.tapAt(const Offset(318, 630));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('SCORE 000'), findsNothing);

    // START pauses Tetris too (pause menu over the game actions).
    await tester.tapAt(const Offset(228, 743));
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
    final gesture = await tester.startGesture(const Offset(88, 730));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pump();

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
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
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(228, 743));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);

    // D-pad down twice highlights END GAME; A confirms it.
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    expect(find.text('> END GAME'), findsOneWidget);

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
  });

  testWidgets('difficulty: B on the select screen returns to the menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('SELECT DIFFICULTY'), findsOneWidget);
    expect(find.text('EASY'), findsOneWidget);
    expect(find.text('HARD'), findsOneWidget);

    // B is the bottom diamond button.
    await tester.tapAt(const Offset(318, 726));
    await tester.pump();
    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
  });

  testWidgets('snake waits for a direction, then starts', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('PRESS A DIRECTION'), findsOneWidget);

    // Two seconds pass with no steering: still waiting, still alive.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('PRESS A DIRECTION'), findsOneWidget);
    expect(find.text('GAME OVER'), findsNothing);

    // The right arm of the D-pad starts the run.
    await tester.tapAt(const Offset(130, 688));
    await tester.pump();
    expect(find.textContaining('LENGTH'), findsOneWidget);
  });

  testWidgets('tapping during boot skips to the menu', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();

    expect(find.text('SELECT CARTRIDGE'), findsOneWidget);
  });

  testWidgets('pause menu clamps at RESUME instead of wrapping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(228, 743));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);

    // Up from RESUME stays on RESUME; it must not wrap to END GAME.
    await tester.tapAt(const Offset(88, 646));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);
    expect(find.text('> END GAME'), findsNothing);
  });

  testWidgets('backgrounding the app pauses a live game', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(130, 688));
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(find.text('> RESUME'), findsOneWidget);
  });

  testWidgets('pause menu cycles in Breakout via the gamepad hat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Breakout reports the D-pad as a gamepad hat, not up/down keys:
    // the pause menu must still cycle on fresh hat presses.
    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('LIVES 3'), findsOneWidget);

    await tester.tapAt(const Offset(228, 743));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);

    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    expect(find.text('> RESTART'), findsOneWidget);

    await tester.tapAt(const Offset(88, 730));
    await tester.pump();
    expect(find.text('> END GAME'), findsOneWidget);

    await tester.tapAt(const Offset(88, 646));
    await tester.pump();
    expect(find.text('> RESTART'), findsOneWidget);
  });

  testWidgets('2048: navigate, start, slide and pause with B', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Down three times to the 2048 cartridge, then confirm twice.
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(const Offset(88, 730));
      await tester.pump();
    }
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    expect(find.text('2048'), findsOneWidget);
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();

    expect(find.text('SCORE 000'), findsOneWidget);
    expect(find.text('HI 000'), findsOneWidget);

    // Slide right; the game stays live either way.
    await tester.tapAt(const Offset(130, 688));
    await tester.pump();
    expect(find.text('GAME OVER'), findsNothing);

    // B pauses 2048, like Snake.
    await tester.tapAt(const Offset(318, 726));
    await tester.pump();
    expect(find.text('> RESUME'), findsOneWidget);
  });

  testWidgets('FN+SEL cycles the screen theme in the menu', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // Hold FN (center of the FN button), tap SEL with a second
    // finger: the screen theme cycles Paper -> Dark.
    final fnGesture = await tester.startGesture(
      const Offset(200, 669),
      pointer: 1,
    );
    await tester.pump();
    await tester.tapAt(const Offset(172, 743), pointer: 2);
    await tester.pump();

    expect(find.text('SCREEN - DARK'), findsOneWidget);

    await fnGesture.up();
    await tester.pump();
  });

  testWidgets('a saved hi-score loads into the HUD', (tester) async {
    SharedPreferences.setMockInitialValues({'hi_snake': 120});
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    await tester.tapAt(const Offset(366, 678));
    await tester.pump();
    await tester.tapAt(const Offset(366, 678));
    await tester.pump();

    expect(find.text('HI 120'), findsOneWidget);
  });

  testWidgets('SEL cycles through the shell colors', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // White -> DMG Grey -> Atomic Purple -> Berry Red.
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(const Offset(172, 743));
      await tester.pump();
    }
    expect(find.text('SHELL - BERRY RED'), findsOneWidget);

    // Five more taps reach the last shell, Ink Black.
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(const Offset(172, 743));
      await tester.pump();
    }
    expect(find.text('SHELL - INK BLACK'), findsOneWidget);
  });

  testWidgets('saved settings load on launch and save on change', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'setting_difficulty': 2});
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LayerBoyApp());
    await tester.pump(const Duration(seconds: 1)); // Boot -> menu.

    // The saved difficulty (Hard) is what the menu prints.
    expect(find.text('DIFFICULTY - HARD'), findsOneWidget);

    // Cycling the shell persists the new choice.
    await tester.tapAt(const Offset(172, 743));
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('setting_shell'), 1);
  });
}
