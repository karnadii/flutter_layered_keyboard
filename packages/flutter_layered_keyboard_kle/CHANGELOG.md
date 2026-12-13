## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.6.0-dev.1.

- Initial release: KLE import — `KleLayout.parse` accepts standard
  JSON and KLE's lenient form with unquoted keys, follows KLE's
  cursor, rotation and legend-alignment semantics, and drops decal
  keys. `KleLayout.toLayout` builds a fitted canvas layout with
  rotated keys and stepped keys shaped by their rectangle union, and
  `KleLayout.toLayer` binds keys with sensible defaults a host can
  override key by key.
