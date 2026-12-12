# LayerBoy

A modern Game Boy-style handheld, as an app: a dot-matrix screen on top,
and the bottom half of the device is a `flutter_layered_keyboard` deck —
four-way D-pad, colored ABXY diamond, twin sticks, and FN / Select /
Start in the center column, following modern vertical retro handhelds.

## Run

```bash
cd examples/layerboy
flutter pub get
flutter run          # phone, emulator or desktop
flutter run -d chrome
```

## How it maps to the package

- **Cartridge = keymap layer.** The menu and the three cartridges
  (Snake, Breakout, Tetris) are layers (`menu`, `snake`, `breakout`,
  `tetris`) of one keymap sharing a single deck layout; inserting a
  cartridge is `controller.switchLayer(...)`.
- **Hardware stays, bindings change.** The same D-pad and sticks navigate
  the menus and steer the games, because each layer carries its own
  `sensorBindings`. Breakout binds the sticks to the emulated gamepad
  instead, so the paddle follows a thumb smoothly.
- **FN is a layer with no sensor bindings,** so while it is held each
  sensor falls through to the cartridge below: FN+A is slow motion in
  every game, Breakout included, without losing its gamepad sticks.
- **Button captions are per cartridge.** Each layer prints what its
  buttons do under their letters (BOOST, LAUNCH, HOLD, DROP, EJECT…),
  so the deck teaches itself.
- **Shell skin = theme.** Select on the menu cycles shell colors
  (modern white, DMG grey, atomic purple). The frame and buttons stay
  colorful — only the screen is monochrome, black ink grays on paper
  like an e-ink panel. The framed LCD takes all the height the deck
  leaves, and every game borders the same play frame inside it.

## Controls and difficulty

Pick a cartridge, then a difficulty — **Easy / Normal / Hard** — with
the D-pad; A confirms, B goes back. Difficulty is remembered for the
rest of the session and applied per cartridge:

| | Easy | Normal | Hard |
|---|---|---|---|
| Snake | roomy 14×21 board, short snake, slow | 17×25 | tight 20×29, long snake, fast |
| Breakout | 5 lives, wide paddle, slow ball | 3 lives | 2 lives, narrow paddle, fast ball |
| Tetris | gentle gravity, long lock delay | standard | fast guideline-style gravity |

In game: D-pad or either stick steers, A confirms / boosts while held,
Start pauses (Resume / Restart / End Game), Select ejects, B goes back.
Snake waits for the first steering input before it moves. In Breakout
lean a stick to slide the paddle, A or B launches. In Tetris: A/B
rotate, X hold, Y hard drop, Down soft drop.

Backgrounding the app pauses a live game, and Android Back walks
backwards: pause, then menu, then exit.

## Look and references

The screen is decided as a **160-column virtual LCD** (the DMG's
width; height follows the panel): every game painter draws on that
pixel grid with antialiasing off and square corners, so motion steps
in whole pixels and drags fading ghost shadows like a laggy LCD
panel. The screen is set in the bundled **Press Start 2P** pixel font
(sil OFL, see `assets/fonts/OFL.txt`), with stepped — never gliding —
decoration motion, a pixel grid under the ink, hard pixel-cut panel
corners, and a hard rule under the score line. Snake's eyes look the
way it travels, Tetris pieces flash as their lock delay expires, and
Breakout's ball trails echoes.

Reference points consulted while building this: the Flutter
`nes_ui` library and the DMG CSS recreations (`gameboy-css`,
`retro-design-system`) for bundling Press Start 2P and hard-shadowed
pixel chrome; Gearboy/SameBoy's dot-matrix grid, ghosting and palette
cycling for the LCD treatment; `tentone/dartboy` for a Flutter
handheld shell; and Tetris Guideline implementations (`tetris_engine`,
the gravity formula in `elm-tetris`) for gravity bands and lock delay.
`0xsreejith/tetris-mobile`'s lifecycle-aware pause is mirrored here.

## Layout of the code

- `lib/layerboy_shell.dart` — device chrome, frame loop, input routing, difficulty
- `lib/layerboy_screen.dart` — boot logo, cartridge + difficulty menus, LCD overlays
- `lib/layerboy_layout.dart` — deck canvas, sensors, layers and captions, deck theme
- `lib/play_frame.dart` — the shared play frame and the 160-column pixel grid
- `lib/snake_engine.dart` / `lib/snake_painter.dart` — Snake rules and LCD squares
- `lib/breakout_engine.dart` / `lib/breakout_painter.dart` — Breakout physics and field
- `lib/tetris_engine.dart` / `lib/tetris_painter.dart` — Tetris rules and well
