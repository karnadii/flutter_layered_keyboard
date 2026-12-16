# flutter_layered_keyboard_kle

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Import layouts drawn in
[keyboard-layout-editor.com](https://keyboard-layout-editor.com) (KLE)
into [`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard),
write them in Dart, and export them back to KLE.
`KleDocument.parse` reads KLE source into the authored document:
property bags, decal keys and legend markup stay as written, and
`resolve()` interprets it into absolute keys with KLE's own cursor,
rotation and legend rules. `KleLayout.parse` is the shorthand for
`KleDocument.parse(source).resolve()`. `toLayout` turns the keys into
a core `KeyboardLayout` on a fitted canvas, `toLayer` turns them into a
`KeyboardLayer`, and `toSource` writes the document back as KLE JSON.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_kle:^0.1.0-dev.3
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

## Write it in Dart

`KleDocument.rows` builds the same document the parser builds, and one
interpreter runs KLE's cursor for both. Keys and property bags use
KLE's own property names:

```dart
final document = KleDocument.rows([
  [Kle.key('Esc'), Kle.key('F1', x: 1), Kle.key('F2')],
  [Kle.key('~\n`'), Kle.key('!\n1'), Kle.key('Backspace', w: 2)],
  [
    Kle.key('Tab', w: 1.5, id: 'tab'),
    Kle.key('Q'),
    // A map by position is a shorthand for the legend string.
    Kle.key(null, legends: {
      KeyLegendPosition.topLeft: '@',
      KeyLegendPosition.bottomLeft: '2',
    }),
  ],
], metadata: const KleMetadata(name: 'Demo'));

final layout = document.resolve();
```

`Kle.props` is a bag on its own, applied to the keys after it, and it
carries over exactly as in KLE:

```dart
[Kle.props(c: Color(0xFF444444), a: 7), Kle.key('Enter', w: 2)]
```

Every `Kle.key` may take an `id`. Without one, slot ids are `kle:<index>`
in file order, and they move when a key is inserted; an editor that
keeps a selection should pass an id.

A key takes a legend string with `\n` between its lines, or a
`legends` map, never both. The map is written out through
KLE's alignment table on export, so each position must be reachable at
the alignment in effect (`a`, default 4); `a: 0` reaches all twelve.

## Parsing

`KleDocument.parse` accepts the JSON KLE downloads and its lenient
raw-data form (unquoted keys, single-quoted strings, trailing commas,
comments, and no outer brackets). Bad input throws a
`KleFormatException` carrying the zero-based row, the key element
within it, and the reason: a metadata object anywhere but first, an
`r`, `rx` or `ry` outside a row's first property bag, a property of
the wrong type, a non-positive size, an unknown alignment, a bad
color, or text that is not a value at all. The same errors come out of
resolving a document built in Dart.

Semantics match KLE's editor: positions are relative to a cursor
that advances by each key's primary width and resets per key for
everything except `r`, `rx`, `ry`, `a`, `c`, `t`, `f`, `f2`, `fa`, `p`
and `g`; a bag applies in KLE's fixed order whatever order its keys
are written in; a second rectangle's zero width or height follows the
first rectangle's; and legend lines land in the twelve slots through
KLE's alignment table for `a` from 0 to 7, with dropped slots ignored.
Decal keys walk the cursor like any other key but are left out of the
resolved keys.

## Exporting

```dart
document.toSource();          // full KLE JSON
document.toSource(raw: true); // the bracketless raw-data form
```

Export is valid first and short second: every fixture parses back to
the same resolved layout, and a property is written only where it
changes what is in effect. Positions stay the relative offsets they
were authored as.

A `KleLayout` keeps only absolute keys, so `KleLayout.toSource` (or
`KleDocument.fromLayout`) writes each key as its own row at its
absolute position. Source markup, decal keys, property bags and legend
colors cannot be recovered from a resolved layout; its geometry,
printed legend text and label font sizes can. KLE has no way to clear a
keycap color or a legend text color once set, so a key without one after
a key that set one keeps the earlier color. Round-trip the
`KleDocument` to keep the authored form.

## Bindings

`toLayer`'s default mapping, by the imported primary legend:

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
| one digit with a shifted legend above it | `KeyBinding.character(digit, shifted: shifted)` |
| one letter | `KeyBinding.character(lower case)` |
| one other character | `KeyBinding.character(it)` |
| anything else | `KeyboardAction.custom(label)`, label shown |

The primary legend is a documented guess:

- the centred legend when there is one;
- else a vertical pair that is a shifted character over its unshifted
  form on the US layout (`!` over `1`) makes the lower one primary,
  with the upper one as its shifted form;
- else, of a column's top and bottom legends, a single character beats
  a named legend, so `7\nHome` is a pad 7 and not a shifted Home;
- else the first printed legend in KLE's reading order.

`!\n1` at `a: 4` therefore has primary `1` at the bottom left, `!` at
the top left, and types `1`, `!` with Shift.

Pass `bind` to replace the guess key by key. Its binding's own primary
and legends win, and the imported legends still print around them; a
null result leaves the slot empty, which is how a host leaves a hole
on purpose.

## Physical keys

A layout can say which physical key each slot is, independent of what a
layer binds there. `inferPhysicalKeys` works it out from the KLE legends
and positions:

```dart
final kle = KleLayout.parse(source);
final mapping = kle.inferPhysicalKeys();
final layout = kle.toLayout(physicalKeys: mapping.keys);
final keymap = Keymap(
  name: 'imported',
  layers: [kle.toLayer('base', layoutId: 'kle')],
  layouts: [layout],
);
```

It is a heuristic for ANSI and ISO boards:

- Clusters are found first from the resolved positions.
- Named keys come from their legends: letters, digits, punctuation, F1 to
  F24, Esc, Tab, Caps Lock, Enter, Backspace, Space, Ins, Del, Home, End,
  PgUp, PgDn, the arrows, Print Screen, Scroll Lock, Pause and Menu.
- Shift, Ctrl, Alt, Win, Cmd and Option are left or right by which side
  of the spacebar's centre they sit on.
- On ISO boards the key left of `Z` with `|` and `\` is `intlBackslash`,
  and the `#`/`~` key beside `Enter` is `backslash`.
- The number pad is the cluster a `Num Lock` starts: its digits,
  operators, `Enter` and `.` map to the pad's keys, so `7\nHome` there is
  `numpad7`, not `home`.

`KlePhysicalKeyMapping` also lists what it could not decide:
`unmapped` keys, `ambiguous` ones whose legends named more than one key,
and `conflicting` ones that lost a physical key to an earlier key. Pass
`overrides` to settle one; return null to leave a key without a physical
key on purpose:

```dart
final mapping = kle.inferPhysicalKeys(
  overrides: (key, inferred) =>
      key.primaryLabel == 'Menu' ? PhysicalKeyboardKey.contextMenu : inferred,
);
```

Split boards, left-hand pads without a `Num Lock`, and non-US layouts
other than ISO are outside what the heuristic knows: their keys come out
unmapped or ambiguous rather than wrong. It assumes US legends, so a
board with other ones (UK `"` over `2`, or `@` over `'`) can be
ambiguous too. `KlePhysicalKeyMapping.ambiguous` lists those keys, and a
host that knows its board settles them by passing its own mapping through
`overrides`.

With the map on the layout, `Keymap.keyIdForPhysical` finds the slot from
the physical key - the layout's map first, then its old guesses from the
bindings. A tester that knows the real board passes
`PhysicalKeyLookup.layoutOnly` so it never lights a key on a guess, and
`HardwareKeyMirror.lookup` passes the policy through.

## Legends

All twelve KLE slots become the binding's legends, at their positions:
the primary one through `primaryLegend` and `primaryPosition`, the rest
in `KeyBinding.legends`. Front legends (slots 9–11) stay at the front
positions.

- KLE's text colors (`t`) are imported only with `importColors: true`,
  like the keycap color (`c`).
- Font sizes (`f`, `f2`, `fa`) are always imported, as a scale of KLE's
  default size 3.
- Ghost keys (`g`) always get their color at 40% opacity.
- Homing keys (`n`) get `KeyStyle.isHoming`, which draws the bump on any
  keycap style. A host style that sets `isHoming` wins.

An import never chooses the host's theme. A host showing an imported
board should use `KeyLegendLayout.stacked()`, which prints legends like
a keycap: the shifted form stays above the base character instead of
changing with Shift, and letters print once, in upper case:

```dart
KeymapView(
  keymap: keymap,
  theme: KeyboardTheme.materialLight.copyWith(
    legendLayout: const KeyLegendLayout.stacked(),
  ),
);
```

An editor built on this package typically rebinds through `bind`:
KLE legends are pictures of keycaps, and firmware keycodes are the
host's own business anyway.

## The parsed keys

Each `KleKey` is a plain value: `id` (the source's id or `kle:<index>`
in file order), `x`, `y`, `width` and `height`, the second rectangle as
`x2`, `y2`, `width2`, `height2` (null when the source set nothing for
that key), `rotation`, `rotationX` and `rotationY`, the twelve
`labels`, their `labelColors` and `labelSizes`, `primaryLabel`,
`color`, `isHoming`, `isGhost`, and `isStepped` when the second
rectangle differs from the first. `KleMetadata` carries `name`,
`author`, `notes`, `backgroundColor` (KLE's `backcolor`) and `extras`,
the remaining metadata entries raw.

## Migrating from 0.1.0-dev.1

- Front legends are no longer folded into one bottom-centre caption:
  each KLE slot maps to its own `KeyLegendPosition`.
- `toLayer` now fills in KLE's printed legends and chooses the primary
  from them, instead of using the first non-empty slot's text for every
  action. `KleKey.primaryLabel` is unchanged.
- `KleKey` has `labelColors` and `labelSizes`.
- `KleLayout.parse` still works; `KleDocument.parse` keeps the authored
  form if you need it.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard_kle/example)
writes a KLE layout in Dart with `Kle.key` and `Kle.props`, shows it in
a `KeymapView` with printed legends, sculpted keycaps and a case, works
out each key's physical key, and exports it back with `toSource`.

Dart-authored `Kle.key(..., id: ...)` IDs are retained while resolving the in-memory document, but KLE source does not encode them. After `toSource()` and reimport, keys receive positional `kle:<index>` IDs. Geometry, legends, and supported KLE properties round-trip; custom IDs do not.
