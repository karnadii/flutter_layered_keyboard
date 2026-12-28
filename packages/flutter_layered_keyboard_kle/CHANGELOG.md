## 0.2.0-dev.1

Targets `flutter_layered_keyboard` `^0.8.0-dev.1`.

## 0.1.0-dev.3

Targets `flutter_layered_keyboard` `^0.7.0-dev.1`. No API or behavior changes
of its own.

## 0.1.0-dev.2

Targets `flutter_layered_keyboard` `^0.6.0-dev.1`.

- Reject duplicate emitted slot IDs and clarify that custom Dart IDs are not serialized to KLE source.
- Adds a Dart authoring API, KLE export, and full legend import.

### Added

- `KleLayout.inferPhysicalKeys`: the physical key of each key, worked
  out from its legends and place. It returns a `KlePhysicalKeyMapping`
  with the map and the unmapped, ambiguous and conflicting keys, and an
  `overrides` callback can force or clear a key. The heuristic knows ANSI
  and ISO boards: named keys, left and right modifiers by the spacebar's
  centre, the ISO-only `intlBackslash` and `backslash`, and the number pad
  by its cluster. `KleLayout.toLayout(physicalKeys:)` attaches the map.
- `KleDocument`: the authored KLE layout, a metadata object and rows
  of `KleItem`s. `KleDocument.parse` reads KLE source, `KleDocument.rows`
  builds the same document in Dart, and `resolve()` interprets both with
  one interpreter into `KleLayout`.
- `Kle.key` and `Kle.props` builders with KLE's own property names
  (`x y w h x2 y2 w2 h2 r rx ry a c t f f2 fa p d g l n`), and
  `KleProperties` as their value type.
- `KleDocument.toSource()` writes full KLE JSON and
  `toSource(raw: true)` the bracketless raw-data form. Properties are
  written only where they change. `KleLayout.toSource` exports a resolved
  layout at absolute positions.
- `KleDocument.fromLayout`, to write a resolved layout back.
- `KleKey.labelColors` and `KleKey.labelSizes`: KLE's `t`, `f`, `f2`
  and `fa`, resolved per legend slot.
- `KleKey.id` keeps an `id` given to `Kle.key`; without one it stays
  `kle:<index>`.

### Changed

- `toLayer` binds Enter and Return with `KeyRole.action`, so an
  imported board's Enter looks like its other command keys instead of
  the accented, pill-shaped Enter of a phone keyboard.
- `toLayer` maps all twelve KLE legend slots to `KeyBinding.legends` at
  their positions. Front legends (slots 9-11) used to be folded into one
  bottom-centre caption; they now stay at their front positions.
- The primary legend and the inferred action now follow a documented
  heuristic over KLE's alignment: `!\n1` at `a: 4` makes `1` primary at
  the bottom left and types `1` with `!` shifted, `7\nHome` is a pad 7,
  and `Q` types `q`. `bind` still overrides the guess.
- Legend text colors are imported with `importColors: true`; font
  sizes are always imported.
- `toLayer` marks homing keys (`n`) with `KeyStyle.isHoming`, so their
  bump draws on any keycap style. It merges with imported colors and
  ghost dimming, and a host style that sets `isHoming` wins.

### Fixed

- `KleDocument.toSource` keeps every property that still changes the
  interpreter's state: `rx`/`ry` that reset the cursor, `f` that resets
  the per-line font sizes, and a repeated `t` after the alignment
  changed. Exported documents now resolve to the same keys.
- `KleDocument.fromLayout` writes rows that resolve back to the same
  keys: rotation origins only when they change, `g: false` after a ghost
  key, and the label font sizes in `fa`. `KleLayout.toSource` escapes
  legend text that looks like markup, so `<Fn>` and an entity-like
  `&lt;` round-trip. KLE cannot clear a keycap or legend text color
  once set, which is documented on `KleLayout.toSource`.
- An empty first line of `t` keeps the previous default text color, and
  an empty entry uses that default, as KLE's reference parser does.
- Front-face legends no longer win physical-key inference over the
  printed legends; they decide only when the printed ones match
  nothing.
- Non-Latin letters type in lower case, like Latin ones.
- `KleKeyItem` throws the documented `ArgumentError` when given both a
  legend string and a legends map.

### Migration

- To keep the old single caption, build it yourself from
  `binding.legends[KeyLegendPosition.frontLeft]` and its neighbours, or
  keep front legends where they are and use a theme that draws them.
- If a host relied on `toLayer` typing the first non-empty legend, pass
  `bind` to choose the action yourself: `KleKey.primaryLabel` still
  reports that first non-empty slot.
- Showing an imported board with `KeyLegendLayout.stacked()` keeps KLE's
  printed legends in place.

## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.6.0-dev.1.

- Fix: `KleLayout.toLayer` now binds a key with no legend and
  narrower than 4u to `KeyBinding.noop()` - a visible blank keycap -
  instead of leaving the slot empty. Empty keys at least 4u wide stay
  spacebars, and decal keys stay excluded. A host `bind` returning
  null still leaves the slot empty, which is how a host leaves a
  hole on purpose.

- Fix: `KleLayout.parse` now reads KLE's bracketless raw-data form
  (a single row, rows separated by commas, and a trailing comma after
  the last row) by deciding from the parsed structure, not the first
  character. Error offsets stay relative to the source as given.

- Initial release: KLE import - `KleLayout.parse` accepts standard
  JSON and KLE's lenient form with unquoted keys, follows KLE's
  cursor, rotation and legend-alignment semantics, and drops decal
  keys. `KleLayout.toLayout` builds a fitted canvas layout with
  rotated keys and stepped keys shaped by their rectangle union, and
  `KleLayout.toLayer` binds keys with sensible defaults a host can
  override key by key.
