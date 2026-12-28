## 0.2.0-dev.1

Targets `flutter_layered_keyboard` `^0.8.0-dev.1`.

## 0.1.0-dev.3

Targets `flutter_layered_keyboard` `^0.7.0-dev.1`. No API or behavior changes
of its own.

## 0.1.0-dev.2

Targets `flutter_layered_keyboard` `^0.6.0-dev.1`.

- Breaking Dart API: aggregate methods and asymmetry now use `ErgoAggregateMethod` and `ErgoAsymmetry` enums. YAML strings and aliases remain supported.
- Reject non-positive or non-finite `units.u` during resolution and layout conversion.
- Typed Ergogen model (`ErgoKey`, `ErgoAnchor`, `ErgoZone`, `ErgoColumn`) and YAML export.

- `ErgoResult.toLayout(physicalKeys:)` attaches the physical key of each
  slot by point name (`{'matrix_pinky_home': ...}`); the host supplies
  it and nothing is inferred. A name that is not a resolved point throws
  an `ArgumentError`.

- `ErgoKey` numeric fields are `double`, and `origin` and `shift`
  are `(double, double)` records: `origin: (-12, -19)`.
  - Migration: `origin: [1, 2]` → `origin: (1, 2)`, and
    `stagger: '2u'` → `stagger: 38` (or `ErgoUnits.u * 2`).
- `orient` and `rotate` are `ErgoAngle`s, on keys and anchors:
  `ErgoAngle.degrees(5)` or `ErgoAngle.toward('east_c_r')`.
  - Migration: `orient: 'east_c_r'` → `orient: ErgoAngle.toward('east_c_r')`,
    `rotate: 90` → `rotate: ErgoAngle.degrees(90)`.
- The `$unset` markers left the model: `ErgoKey.unset`, `isUnset`,
  `unsetFields` and `ErgoAnchor.unset` are gone.
  - Migration: `ErgoKey.unset` → `ErgoKey(reset: ErgoKeyField.values.toSet())`;
    `ErgoKey(stagger: r'$unset')` → `ErgoKey(reset: {ErgoKeyField.stagger})`.
- `ErgoZone.rows` and `ErgoColumn.rows` are ordered `List<ErgoRow>`
  instead of maps, matching `columns`.
  - Migration: `rows: {'home': ErgoKey()}` →
    `rows: [ErgoRow('home')]`; a `$unset` row becomes
    `ErgoRow.removed('home')`.
- `ErgoConfig.units` is `Map<String, double>`: `parseYaml` evaluates
  every unit and variable expression, and every key field expression,
  at parse time. Expression strings no longer reach the model.
- `ErgoAnchor.shift` is a `(double, double)` record, `orient` and
  `rotate` are `ErgoAngle`s, and `ErgoAggregate.parts` are typed the
  same way as before (point names, anchors or chains).
- `ErgoMirror({ref, anchor, x, distance})` keeps `ref` as a name and
  adds `anchor` for a full typed anchor.
- `ErgoConfig.toYaml()` writes the config back as Ergogen YAML for
  the subset Ergogen can express; a config with an `ErgoPathZone`
  throws `ErgoUnsupportedException`.
- `ErgoConfig.toYaml()` also throws `ErgoUnsupportedException` for a
  literal dotted key in `data`, at any depth, and for dotted zone,
  column, row or unit names: YAML import reads the dot as a nested path,
  so those would not round-trip.
- Parsed warnings no longer count towards `ErgoConfig` equality.
- Duplicate zone, column and row names in a Dart-built config are
  now `ErgoFormatException`s at resolve and export time.

## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.6.0-dev.1.

- Fix: duplicate point names are now errors wherever they arise —
  within a grid zone, when a `_default` name shortens onto an
  existing one, within a path zone, and in global (and zone)
  mirroring — instead of silently overwriting the earlier point.
  `ErgoColumn`/`ErgoZone` rows and `ErgoConfig` units now use
  ordered equality, so reordering them is no longer equal, matching
  their effect on placement and evaluation.

- Initial release: Ergogen-style placement in millimetres —
  `ErgoConfig` in Dart or parsed from the `points` section of an
  Ergogen YAML config (dotted keys, deep extension with `$unset`,
  `$extends`, units and variables), resolved with Ergogen's
  column stagger, spread, splay, anchors, mirroring and `asym`
  rules, plus `ErgoPathZone` for keys along a curved path.
  `ErgoResult.toLayout` converts the points to a fitted canvas
  layout.
