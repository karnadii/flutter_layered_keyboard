# LayerBoy

A modern Game Boy-style handheld, as an app: a dot-matrix screen on top,
and the bottom half of the device is a `flutter_layered_keyboard` deck —
four-way D-pad, colored ABXY diamond, and FN / Select / Start in the
center column, following classic vertical handhelds. There are no
sticks: every cartridge here is four-way digital, so the deck stays
short and the screen gets the height.

**Play it in the browser:**
[karnadii.github.io/flutter_layered_keyboard/layerboy/](https://karnadii.github.io/flutter_layered_keyboard/layerboy/)
— the WASM build of this app, no install needed.

## Run

```bash
cd examples/layerboy
flutter pub get
flutter run          # phone, emulator or desktop
flutter run -d chrome
```

## How it maps to the package

- **Cartridge = keymap layer.** The menu and the four cartridges
  (Snake, Breakout, Tetris, 2048) are layers (`menu`, `snake`,
  `breakout`, `tetris`, `2048`) of one keymap sharing a single deck
  layout; inserting a cartridge is `controller.switchLayer(...)`.
  The menu lists two more empty slots (`EMPTY SLOT`, `NO PAK`)
  reserved for future cartridges; selecting one just buzzes with
  `NO CARTRIDGE INSERTED`.
- **Hardware stays, bindings change.** The same D-pad navigates the
  menus and steers the games, because each layer carries its own
  `sensorBindings`. Breakout binds the D-pad to the emulated gamepad
  as a hat instead, and the shell reads the hat for paddle velocity.
- **FN is a layer with no sensor bindings,** so while it is held the
  D-pad falls through to the cartridge below: FN+A is slow motion in
  every game, Breakout included, without losing its gamepad hat.
- **Button captions are per cartridge.** Each layer prints what its
  buttons do under their letters (BOOST, LAUNCH, HOLD, DROP, EJECT…),
  so the deck teaches itself.
- **Shell skin = theme.** Select on the menu cycles shell colors
  (eight shells from Modern White and DMG Grey through Berry Red,
  Pikachu Yellow, Glacier Blue, Sakura Pink to Ink Black). The frame and buttons stay
  colorful — only the screen is monochrome. **FN+Select cycles the
  screen's shade set** — Paper (black on paper), Dark (pale ink on a
  near-black panel) and Invert (white on black) — through one shared
  palette the painters already receive. The framed LCD takes all the
  height the deck leaves, and every game borders the same play frame
  inside it.
- **High scores persist** per cartridge in SharedPreferences
  (`hi_snake`, `hi_breakout`, `hi_tetris`, `hi_2048`), updated the
  moment a run beats them and shown in the HUD. Your settings persist
  too (`setting_shell`, `setting_screen`, `setting_difficulty`),
  saved the moment they change.
- **Portrait only.** The device is held upright, screen over deck,
  exactly like the handheld it imitates; the app locks to portrait.

## Controls and difficulty

Pick a cartridge, then a difficulty — **Easy / Normal / Hard** — with
the D-pad; A confirms, B goes back. Difficulty persists between
launches and is applied per cartridge:

| | Easy | Normal | Hard |
|---|---|---|---|
| Snake | roomy 14×21 board, short snake, slow | 17×25 | tight 20×29, long snake, fast |
| Breakout | 5 lives, wide paddle, slow ball | 3 lives | 2 lives, narrow paddle, fast ball |
| Tetris | gentle gravity, long lock delay | standard | fast guideline-style gravity |
| 2048 | fewer 4s spawn | standard | more 4s, crowded opening |

In game: the D-pad steers, A confirms / boosts while held,
Start pauses (Resume / Restart / End Game), Select ejects, B goes back.
Snake waits for the first steering input before it moves. In Breakout
hold the D-pad left or right to slide the paddle, A or B launches. In Tetris: A/B
rotate, X hold, Y hard drop, Down soft drop. In 2048 the directions
slide and merge tiles; B pauses.

Backgrounding the app pauses a live game, and Android Back walks
backwards: pause, then menu, then exit.

## Look and references

The screen is decided as a **160-column virtual LCD** (the DMG's
width; height follows the panel): every game painter draws on that
pixel grid with antialiasing off, so motion steps in whole pixels —
no smooth gliding, and no ghost trails. Pieces are drawn as bevelled
pixel sprites (pixel-rounded squares for Snake, lit-centre bevelled
blocks for Tetris, corner-cut bricks for Breakout, numbered tiles
for 2048) rather than plain squares. The screen
is set in the bundled **Press Start 2P** pixel font (sil OFL, see
`assets/fonts/OFL.txt`), with stepped — never gliding — decoration
motion, a pixel grid under the ink, stair-cornered panels and menu
rows from the `pixel_ui` package, and a hard rule under the score
line. Snake's eyes look the way it travels, and Tetris pieces flash
as their lock delay expires.

## Ported code and licenses

- **Tetris** runs on the `tetris_engine` package (MIT, © 2026 Rojan
  Parajuli), adapted behind `lib/tetris_engine.dart` so the shell,
  ticker and painter keep their interfaces. Guideline gravity bands
  per difficulty come from the Tetris Guideline gravity curve (as in
  `elm-tetris`).
- **Panel and menu-row chrome** uses `pixel_ui` 0.5.1 (MIT, © 2026
  Byeongho Park; its bundled Mulmaru font is *not* used — the LCD
  stays in Press Start 2P, OFL, `assets/fonts/OFL.txt`).
- **Snake and Breakout are original implementations** of rules that
  are not themselves copyrightable. The open-source ports surveyed
  were not legally portable here: the Flame Breakout sample carries
  no license, and Snaake is GPL-3.0, which would copyleft the app.
  (Game Boy *emulators* such as Gearboy/SameBoy/`dartboy` are
  GPL/large native codebases and were consulted for LCD treatment
  only — no code was taken.)
- `0xsreejith/tetris-mobile`'s lifecycle-aware pause is mirrored here;
  its code was not copied.

## Layout of the code

- `lib/layerboy_shell.dart` — device chrome, frame loop, input routing, difficulty
- `lib/layerboy_screen.dart` — boot logo, cartridge + difficulty menus, LCD overlays
- `lib/layerboy_layout.dart` — deck canvas, sensors, layers and captions, deck theme
- `lib/play_frame.dart` — the shared play frame and the 160-column pixel grid
- `lib/snake_engine.dart` / `lib/snake_painter.dart` — Snake rules and LCD squares
- `lib/breakout_engine.dart` / `lib/breakout_painter.dart` — Breakout physics and field
- `lib/tetris_engine.dart` / `lib/tetris_painter.dart` — Tetris adapter over `tetris_engine`, and its well
- `lib/game2048_engine.dart` / `lib/game2048_painter.dart` — 2048 rules and numbered tiles
