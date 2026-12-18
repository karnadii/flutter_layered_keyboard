# flutter_layered_keyboard example

```sh
flutter run
```

## Pages

### Typing

| Page | Shows |
| --- | --- |
| Fields | Ordinary text fields using `LayeredKeyboardInput` |
| Typing | A text field driven by `attachTarget`, themes, options, toolbar and panels |
| PC typing | Text typed in the app, on a simulated PC or on both |
| Layers | A teaching keymap: four stacked layers with the live stack on screen |
| Phone keypad | `KeypadTextKeymap`: a Nokia-style multi-tap keypad |
| Panels and persistence | Emoji, clipboard, text-editing, menu, language and appearance panels over a host `ClipboardHistory` and a visible `KeyboardDataStore` |

### Layouts

| Page | Shows |
| --- | --- |
| Virtual keyboards | Real on-screen keyboards typing into a field — KLE layouts and Ergogen placements with their lock lights — plus the HHKB Studio board with its pointing stick and mouse buttons |
| Free-form geometry | A split keyboard tilted by `CanvasChild` rotation and pivot, shaped keys (`polygon`, `regularPolygon`, custom outline) and triangle, rhombus and hexagon tessellations |
| Key groups | Roll vs chord `KeyGroupNode` pads with a live event log and a select-mode `KeymapView` |
| Radial menu | Editing actions in a menu between the letters or as a key |
| Math | A custom keymap with typeset keys, drawn with `katex` |

### Input devices

| Page | Shows |
| --- | --- |
| Gamepad | Gamepad layouts with sticks, a D-pad, triggers and rumble — drive the dot to the ring |
| D-pad | Focus navigation as on a TV |
| Devices | Device keys with the state and event log of the emulated devices |
| Touchpad | Touchpad gestures, presets and modes |
| Pointing stick | A pointing stick that moves the emulated mouse |
| Knob, slider, XY pad | A rotary encoder, knobs and sliders over an animated swarm, and a host-made XY pad |

### Extensions & tools

| Page | Shows |
| --- | --- |
| Behaviours | Built-in `TapDanceBehavior` (tap/double-tap/hold) and `ModMorphBehavior` (Shift-morphed `/` → `?`) keys, plus a host-made caps behaviour |
| Import | Paste a KLE layout or an Ergogen config, inspect the imported keys and read the source back; presets also show the Dart that builds them |
| Tester | A hardware keyboard tester: a full-size ANSI/ISO board in a case, key codes, event log with hold times, rollover and chatter detection |
| Editor | A VIA-style keymap editor: layers, a keycode palette, undo, and QMK/ZMK/JSON export from the example's own keycode wiring |
