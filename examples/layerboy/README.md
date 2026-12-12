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

- **Cartridge = keymap layer.** The menu and the Snake cartridge are two
  layers (`menu`, `snake`) of one keymap sharing a single deck layout;
  inserting a cartridge is `controller.switchLayer('snake')`.
- **Hardware stays, bindings change.** The same D-pad and sticks navigate
  the menu and steer the snake, because each layer carries its own
  `sensorBindings` — both sticks steer, so either thumb can play.
- **FN is a layer.** Holding FN raises the `fn` layer
  (`KeyboardAction.layerMomentary`), remapping A to slow motion for as
  long as it is held. Boost is A held on its own.
- **Shell skin = theme.** Select on the menu cycles shell colors; the
  deck theme is rebuilt over the new shell color while the screen stays
  dot-matrix green.

Controls: D-pad or either stick steers, A confirms / boosts while held,
Start pauses, Select ejects the cartridge (and changes the shell from
the menu), B goes back.

## Layout of the code

- `lib/layerboy_shell.dart` — device chrome, tick scheduling, input routing
- `lib/layerboy_screen.dart` — boot logo, cartridge menu, LCD overlays
- `lib/layerboy_layout.dart` — deck canvas, sensors, layers, deck theme
- `lib/snake_engine.dart` — the game rules, pure Dart, unit-tested
- `lib/snake_painter.dart` — the play field as LCD squares

Breakout and Tetris are listed on the menu as empty slots; each would
arrive as another layer with its own sensor bindings over this deck.
