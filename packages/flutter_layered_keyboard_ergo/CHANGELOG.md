## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.6.0-dev.1.

- Initial release: Ergogen-style placement in millimetres —
  `ErgoConfig` in Dart or parsed from the `points` section of an
  Ergogen YAML config (dotted keys, deep extension with `$unset`,
  `$extends`, units and variables), resolved with Ergogen's
  column stagger, spread, splay, anchors, mirroring and `asym`
  rules, plus `ErgoPathZone` for keys along a curved path.
  `ErgoResult.toLayout` converts the points to a fitted canvas
  layout.
