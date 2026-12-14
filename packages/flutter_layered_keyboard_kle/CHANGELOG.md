## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.6.0-dev.1.

- Fix: `KleLayout.toLayer` now binds a key with no legend and
  narrower than 4u to `KeyBinding.noop()` — a visible blank keycap —
  instead of leaving the slot empty. Empty keys at least 4u wide stay
  spacebars, and decal keys stay excluded. A host `bind` returning
  null still leaves the slot empty, which is how a host leaves a
  hole on purpose.

- Fix: `KleLayout.parse` now reads KLE's bracketless raw-data form
  (a single row, rows separated by commas, and a trailing comma after
  the last row) by deciding from the parsed structure, not the first
  character. Error offsets stay relative to the source as given.

- Initial release: KLE import — `KleLayout.parse` accepts standard
  JSON and KLE's lenient form with unquoted keys, follows KLE's
  cursor, rotation and legend-alignment semantics, and drops decal
  keys. `KleLayout.toLayout` builds a fitted canvas layout with
  rotated keys and stepped keys shaped by their rectangle union, and
  `KleLayout.toLayer` binds keys with sensible defaults a host can
  override key by key.
