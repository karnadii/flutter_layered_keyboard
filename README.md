# flutter_layered_keyboard

[![pub package](https://img.shields.io/pub/v/flutter_layered_keyboard.svg?include_prereleases)](https://pub.dev/packages/flutter_layered_keyboard)
[![CI](https://github.com/karnadii/flutter_layered_keyboard/actions/workflows/ci.yml/badge.svg)](https://github.com/karnadii/flutter_layered_keyboard/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Web demo](https://karnadii.github.io/flutter_layered_keyboard/) ·
[LayerBoy demo](https://karnadii.github.io/flutter_layered_keyboard/layerboy/)

An on-screen keyboard widget for Flutter. A layout is a set of layers, in the
way [ZMK](https://zmk.dev) keyboard firmware describes them.

> **Pre-1.0 — expect breaking changes.** This package began as a virtual
> keyboard for a math editor and a code editor, designed to make layouts
> easy to build following keyboard-firmware principles (ZMK, QMK and the
> like): layers, hold-tap keys, macros and so on. But the ideas kept
> pouring in — panels, suggestions, and emulated keyboards, mice,
> gamepads and touchpads driven by sensors — and the goal has stretched
> well beyond that. Until it reaches 1.0, expect APIs to change in
> breaking ways between releases. Pin an exact version if stability
> matters to you.

This repository is a Dart pub workspace. The packages:

| Package | What it is |
| ------- | ---------- |
| [`flutter_layered_keyboard`](packages/flutter_layered_keyboard) | The core keyboard engine: layers, layouts, behaviors, sensors, text input, themes, popups and widgets. [Documentation](packages/flutter_layered_keyboard/README.md). |
| [`flutter_layered_keyboard_panels`](packages/flutter_layered_keyboard_panels) | Built-in panels: emoji (with search), clipboard history, text editing, menu, language picker and appearance. |
| [`flutter_layered_keyboard_languages`](packages/flutter_layered_keyboard_languages) | 37-language catalog: letter and field keymaps, translated keyboard words and five script composers (Hangul, dead keys, Telex, romaji, pinyin). |
| [`flutter_layered_keyboard_devices`](packages/flutter_layered_keyboard_devices) | Stateful emulated HID devices (keyboard, mouse, gamepad, touchpad) driven by keys and sensors. |
| [`flutter_layered_keyboard_haptics`](packages/flutter_layered_keyboard_haptics) | Haptic pulses with a mode and strength of their own, on Android and iOS. |
| [`flutter_layered_keyboard_kle`](packages/flutter_layered_keyboard_kle) | KLE import/export: layouts drawn at keyboard-layout-editor.com as layouts and layers, rotations and stepped keys included. |
| [`flutter_layered_keyboard_ergo`](packages/flutter_layered_keyboard_ergo) | Ergogen-style placement: column-staggered, splayed and mirrored keyboards authored in millimetres, in Dart or Ergogen YAML. |
| [`example/`](example) | The example app: fields, typing, layers, a math keyboard, devices and sensors. |
| [`examples/layerboy/`](examples/layerboy) | LayerBoy: a Game Boy-style handheld whose cartridges (Snake, Breakout, Tetris, 2048) are keymap layers over one deck. |

The core package is the keyboard engine — widgets, models and seams — not a
finished keyboard app: the host app wires the text, data and platform
services behind its interfaces. See
[What you wire yourself](packages/flutter_layered_keyboard/README.md#what-you-wire-yourself).

## Screenshots

Everything below is built with this package, from the example app.
Build something like this — or better: your own layout, your own
sensors, your own panels.

|                                                                                              |                                                                               |
| -------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| ![Pointing stick between the letters](packages/flutter_layered_keyboard/screenshots/pointing-stick-keyboard.jpg)<br>**Pointing stick** — push it to move the pointer, hold Fn for numbers and symbols, with the three mouse buttons under the spacebar. | ![Pointing stick pushed](packages/flutter_layered_keyboard/screenshots/pointing-stick-open.jpg)<br>**Stick pushed** — the arrow pad opens around the nub. |
| ![Knob and slider scene](packages/flutter_layered_keyboard/screenshots/knob-and-slider.jpg)<br>**Knob and slider** — knobs, sliders and a rotary encoder lighting a firefly swarm. | ![Typing keyboard with stick and edit menu](packages/flutter_layered_keyboard/screenshots/typing-keyboard.jpg)<br>**Typing keyboard** — a pointing stick on G H V B and a radial edit menu on F G C V. |
| ![Radial menu button](packages/flutter_layered_keyboard/screenshots/radial-menu-keyboard.jpg)<br>**Radial menu** — the three-dot button between G and V opens the actions. | ![Radial edit menu open](packages/flutter_layered_keyboard/screenshots/typing-keyboard-radial-open.jpg)<br>**Radial open** — drag from the button to an action. |
| ![ThinkPad-style touchpad](packages/flutter_layered_keyboard/screenshots/touchpad_thinkpad.png)<br>**Touchpad** — the ThinkPad-style pad: three trapezoid buttons over a matte pad, driving a real map. | ![Gamepad with symmetric sticks](packages/flutter_layered_keyboard/screenshots/gamepad-symmetric-sticks.jpg)<br>**Gamepad** — symmetric sticks: two thumbs at once, sticks, triggers and buttons together. |

## Another example: LayerBoy

[![LayerBoy cartridge menu](examples/layerboy/screenshots/layerboy-menu.jpg)](https://karnadii.github.io/flutter_layered_keyboard/layerboy/)

LayerBoy is a second, self-contained example: a modern Game Boy-style
handheld built entirely on this package's deck. Each cartridge —
Snake, Breakout, Tetris and 2048, with two empty slots in the menu —
is a keymap layer over the one shared layout, so inserting a cartridge
is `controller.switchLayer(...)`, the same D-pad navigates the menus
and steers in game, and Breakout binds the D-pad to the emulated
gamepad as a hat. It runs full-screen on a phone and
[in the browser](https://karnadii.github.io/flutter_layered_keyboard/layerboy/);
see [`examples/layerboy/`](examples/layerboy) for the controls and how
each piece maps to the package.

## Development

The full documentation lives in the core package’s
[README](packages/flutter_layered_keyboard/README.md):
quick start and recipes by setup (every field, one field, PIN, kiosk,
TV, PC remote), then layers, keymaps, panels, themes, emulated devices
and sensors. [ROADMAP.md](ROADMAP.md) lists what shipped and what is planned.
Contributor and agent guidance is in [AGENTS.md](AGENTS.md).

```sh
flutter pub get            # once, at the workspace root
cd packages/flutter_layered_keyboard
flutter test
```

## License

[MIT](LICENSE)
