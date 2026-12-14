# flutter_layered_keyboard_kle

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Import layouts drawn in
[keyboard-layout-editor.com](https://keyboard-layout-editor.com) (KLE)
into [`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard).
`KleLayout.parse` reads a KLE layout — standard JSON, downloaded from
KLE, or the lenient form with unquoted keys from its raw-data tab —
following KLE's own cursor, rotation and legend rules, and gives back
the keys with their rectangles, rotations, twelve normalized legend
slots (HTML stripped, entities decoded), colors and metadata.
`toLayout` turns them into a core `KeyboardLayout` on a fitted canvas:
rotated clusters turn about their KLE pivot, and stepped keys such as
an ISO Enter take the polygon outline of their two rectangles.
`toLayer` turns them into a `KeyboardLayer` with bindings a host can
override key by key.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_kle:^0.1.0-dev.1
```

## Use

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';

final kle = KleLayout.parse(pastedOrDownloadedKleJson);

final keymap = Keymap(
  name: kle.metadata.name ?? 'imported',
  layers: [kle.toLayer('base', layoutId: 'kle')],
  layouts: [kle.toLayout()],
);
keymap.validate();

KeymapView(keymap: keymap);
```

The layer and the layout are two halves of one import, as in the
core: pass both to the `Keymap`. Shown through a `KeymapView` with
`KeyboardSizing.units()` (its default), an imported full-size layout
keeps its true proportions — 1u keys stay square and a 6.25u spacebar
is exactly six and a quarter times as wide.

### Parsing

`KleLayout.parse` accepts the JSON KLE downloads and its lenient
raw-data form (unquoted keys, single-quoted strings, trailing commas,
comments, and no outer brackets). Bad input throws a
`KleFormatException` carrying the zero-based row, the key element
within it, and the reason: a metadata object anywhere but first, an
`r`, `rx` or `ry` outside a row's first property bag, a property of
the wrong type, a non-positive size, an unknown alignment, a bad
color, or text that is not a value at all.

Semantics match KLE's editor: positions are relative to a cursor
that advances by each key's primary width and resets per key for
everything except `r`, `rx`, `ry`, `a`, `c` and `g`; a bag applies in
KLE's fixed order whatever order its keys are written in; a second
rectangle's zero width or height follows the first rectangle's; and
legend lines land in the twelve slots through KLE's alignment table
for `a` from 0 to 7, with dropped slots ignored. Decal keys walk the
cursor like any other key but are left out of `keys`. Profiles,
switch metadata, fonts and text colors are read past and ignored;
exporting back to KLE is out of scope.

### Bindings

`toLayer`'s default mapping, by primary label (slot 4, else slot 0,
else the first legend):

| Label | Binding |
| --- | --- |
| Enter, Return | `KeyBinding.enter` |
| Backspace, Bksp | `KeyBinding.backspace` |
| Shift | `KeyBinding.shift` with the modifier role |
| Tab | a tab action |
| Space, or an empty key at least 4u wide | `KeyBinding.space` |
| no legend, narrower than 4u | `KeyBinding.noop()` — a blank keycap |
| Caps Lock | a caps-lock action |
| Esc, Escape | a dismiss-keyboard action |
| one character | a character key typing it |
| anything else | `KeyboardAction.custom(label)`, label shown |

Front legends (slots 9–11) become the key's caption. A key with no
legend at all becomes a blank keycap (`KeyBinding.noop()`), so spacer
and blank-mod positions paint like other keys instead of showing as
holes; the caption, ghost and color handling above applies to blank
keys too. (Decal keys are the exception: they are not keys, and are
left out altogether.) Pass `bind` to replace any of this key by key —
a null result leaves the slot empty, which is how a host leaves a
hole on purpose — and the caption, ghost and color handling still
applies to what it returns. Homing keys get no visual change.

Two style switches:

- `importColors: true` makes each key's `c` its `KeyStyle` color.
  Without it, colors are reachable on the parsed keys
  (`kle.keys[i].color`) and themes keep full control.
- Ghost keys (`g`) always get their color at 40% opacity — the
  imported or bound style color when there is one, else the key's own
  `c`, else KLE's default keycap grey.

An editor built on this package typically rebinds through `bind`:
KLE legends are pictures of keycaps, so a key whose top legend is
`!` and whose main legend is `1` types what `primaryLabel` picks
unless the host says otherwise, and firmware keycodes are the host's
own business anyway.

### The parsed keys

Each `KleKey` is a plain value: `id` (`kle:<index>` in file order),
`x`, `y`, `width` and `height`, the second rectangle as `x2`, `y2`,
`width2`, `height2` (null when the source set nothing for that key),
`rotation`, `rotationX` and `rotationY`, the twelve `labels`,
`primaryLabel`, `color`, `isHoming`, `isGhost`, and `isStepped` when
the second rectangle differs from the first. `KleMetadata` carries
`name`, `author`, `notes`, `backgroundColor` (KLE's `backcolor`) and
`extras`, the remaining metadata entries raw.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/dev/packages/flutter_layered_keyboard_kle/example)
parses a bracketless KLE raw-data layout exactly as copied from the
site, and shows it in a `KeymapView`.
