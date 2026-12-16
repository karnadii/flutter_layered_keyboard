# flutter_layered_keyboard example

```sh
flutter run
```

| Tab            | Shows                                                               |
| -------------- | ------------------------------------------------------------------- |
| Fields         | Ordinary text fields using `LayeredKeyboardInput`                   |
| Typing         | A text field driven by `attachTarget`, themes, options, toolbar |
| Layers         | A teaching keymap: four stacked layers with the live stack on screen |
| Phone keypad   | `KeypadTextKeymap`: a Nokia-style multi-tap keypad                  |
| Math           | A custom keymap with typeset keys, drawn with `katex`               |
| Gamepad        | Gamepad layouts with sticks, a D-pad, triggers and rumble — drive the dot to the ring |
| D-pad          | Focus navigation as on a TV                                         |
| Devices        | Device keys with the state and event log of the emulated devices    |
| Touchpad       | Touchpad gestures, presets and modes                                |
| Pointing stick | A pointing stick that moves the emulated mouse                      |
| Virtual keyboard | A real on-screen keyboard typing into a field, from a KLE layout or an Ergogen placement, with its own lock lights |
| Knob and Slider | A rotary encoder, knobs and sliders over an animated swarm         |
| Radial menu    | Editing actions in a menu between the letters or as a key           |
| Tester         | A hardware keyboard tester: a full-size ANSI/ISO board in a case, key codes, event log with hold times, rollover and chatter detection |
| Editor         | A VIA-style keymap editor: layers, a keycode palette, undo, and QMK/ZMK/JSON export from the example's own keycode wiring |
| Import KLE     | Paste keyboard-layout-editor.com JSON or raw data, import it, inspect its keys and read the source back; a preset also shows the Dart that builds it |
| Import Ergogen | Paste an Ergogen config or use the typed-model preset, import its points and read the YAML back; a preset also shows the Dart that builds it |
| PC typing      | Text typed in the app, on a simulated PC or on both                 |
| Free-form geometry | A split keyboard tilted by `CanvasChild` rotation and pivot, shaped keys (`polygon`, `regularPolygon`, custom outline) and triangle/rhombus tessellations |
| Key groups     | Roll vs chord `KeyGroupNode` pads with a live event log and a select-mode `KeymapView` |
| Tap dance and mod-morph | `TapDanceBehavior` (tap/double-tap/hold) and `ModMorphBehavior` (Shift-morphed `/` → `?`) |
| Panels and persistence | Emoji and clipboard panels over a host `ClipboardHistory` and a visible `KeyboardDataStore` |
