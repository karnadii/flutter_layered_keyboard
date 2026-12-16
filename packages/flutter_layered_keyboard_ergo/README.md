# flutter_layered_keyboard_ergo

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Ergogen-style key placement for
[`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard):
describe a keyboard the way Ergogen does — zones of columns and
rows in millimetres, with column stagger, spread, splay, anchors,
mirroring and asymmetry — and get two things back: resolved points
in millimetres (`x`, `y`, `r`, counter-clockwise, y up) with their
metadata, and a core `KeyboardLayout` on a fitted canvas, ready to
pair with a layer you bind yourself.

The typed Dart model is primary; YAML parses into it, and it writes
back out as YAML.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_ergo:^0.1.0-dev.2
```

## Use

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';

final result = ErgoConfig.parseYaml(ergogenYaml).resolve();
final layout = result.toLayout();

// Bind the point names yourself, as with any layout:
final bindings = {
  for (final point in result.points.values)
    point.meta.name: KeyBinding.character(point.meta.row[0].toUpperCase()),
};
final keymap = Keymap(
  name: 'split',
  layers: [KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings)],
  layouts: [layout],
);
keymap.validate();

KeymapView(keymap: keymap);
```

`toLayout` converts millimetres to canvas units (`x / u`, `-y / u`,
rotation `-r` normalized to (−180, 180], key size `width / u` by
`height / u`, where `u` is the resolved `u` unit — 19 mm unless you
override it). Each point becomes a `KeySlot` named after the point,
centred on its converted position.

## Physical keys

`toLayout` takes the physical key of each slot by point name when the
host knows the board:

```dart
final layout = result.toLayout(physicalKeys: {
  'matrix_pinky_home': PhysicalKeyboardKey.shiftLeft,
  'matrix_ring_home': PhysicalKeyboardKey.keyA,
});
```

Nothing is inferred: a point's name says where it is on the board, not
which switch it is, so the host supplies the map. A name that is not a
resolved point is an `ArgumentError`. With the map on the layout,
`Keymap.keyIdForPhysical` finds the slot from the physical key - the
layout's map first, then its guesses from the bindings - and a tester can
pass `PhysicalKeyLookup.layoutOnly` to trust only the map.

## Write it in Dart

The typed model is the primary API: every field is a real Dart type,
so mistakes are compile errors instead of failing later in resolution.

```dart
const config = ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: ErgoAnchor(rotate: ErgoAngle.degrees(5)),
      columns: [
        ErgoColumn('pinky'),
        ErgoColumn(
          'ring',
          key: ErgoKey(splay: -5, origin: (-12, -19), stagger: 12),
        ),
        ErgoColumn('middle', key: ErgoKey(stagger: 5)),
        ErgoColumn('index', key: ErgoKey(stagger: -6)),
        ErgoColumn('inner', key: ErgoKey(stagger: -2)),
      ],
      rows: [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumbfan',
      anchor: ErgoAnchor(ref: 'matrix_inner_bottom', shift: (-7, -19)),
      columns: [
        ErgoColumn('near'),
        ErgoColumn(
          'home',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-11.75, -9)),
        ),
        ErgoColumn(
          'far',
          key: ErgoKey(spread: 21.25, splay: -28, origin: (-9.5, -9)),
        ),
      ],
      rows: [ErgoRow('thumb')],
    ),
  ],
  rotate: -20,
  mirror: ErgoMirror(ref: 'matrix_pinky_home', distance: 223.7529778),
);

final points = config.resolve().points; // 36 points, split and mirrored
```

`units` values are plain numbers, and `ErgoUnits` has Ergogen's
built-in constants for arithmetic in Dart:
`ErgoKey(stagger: ErgoUnits.cy - 2)`. Overriding `u` in a config's
`units` still moves the defaults derived from it (`$default_spread`,
`$default_width`, `$default_padding` and the rest) at resolve time.

Any config writes back to YAML with `toYaml`:

```dart
final yaml = config.toYaml();
final again = ErgoConfig.parseYaml(yaml);
```

`toYaml` is defined for the subset Ergogen can express: a config
containing an `ErgoPathZone` has no YAML form and throws an
`ErgoUnsupportedException`. So does a config with a literal dotted key
in `data` (such as `{'firmware.code': 'KC_A'}`), or a dotted zone,
column, row or unit name: YAML import reads the dot as a nested path, so
the shape would not round-trip. The output is *equivalent* to the config,
not a copy of any source it came from: evaluated expressions come out
as numbers, `$extends` is already resolved, and a cleared field comes
out as `$unset`. The guarantee is that
`ErgoConfig.parseYaml(config.toYaml()).resolve()` gives the same
points as `config.resolve()`: positions, rotations, names, sizes and
metadata.

## The typed model

- `ErgoConfig({units, zones, key, rotate, mirror, warnings})` — the
  whole board's settings. `units` maps names to `double`s.
  `warnings` carries what parsing ignored; it does not count towards
  equality.
- `ErgoZone(name, {anchor, columns, rows, key, rotate, mirror})`,
  `ErgoColumn(name, {key, rows})` and `ErgoRow(name, {key})`. Rows are
  ordered lists, so their order is part of equality, and
  `ErgoRow.removed(name)` is the marker that drops a row for one
  column.
- `ErgoKey` — every field optional and unset by default. Placement:
  `stagger`, `spread`, `splay`, `origin`, `orient`, `shift`,
  `rotate`, `adjust` (an `ErgoAnchor`), `padding`. Size: `width`,
  `height`. Inclusion: `skip`, `asym`, `mirror` (an `ErgoKey` of
  overrides for the mirrored copy). Naming and data: `name`,
  `colrow`, `tags`, `data`. Numbers are `double`s and `origin` and
  `shift` are `(double, double)` records, so integer literals read
  naturally: `origin: (-12, -19)`. `orient` and `rotate` are
  `ErgoAngle`s.
- `ErgoAngle.degrees(x)` adds `x` degrees; `ErgoAngle.toward(name)`
  aims local +y at an earlier point and resolves late, when that
  point exists.
- `ErgoKey(reset: {ErgoKeyField.padding})` clears fields an earlier
  level set; `extend` merges one key over another with the three
  states inherit, supply and clear.
- `ErgoAnchor({ref, aggregate, orient, shift, rotate, affect,
  resist, refAnchor})`, `ErgoAggregate({parts, method})`,
  `ErgoMirror({ref, anchor, x, distance})`, and
  `ErgoAnchor.chain([...])`.
- `ErgoPathZone(name, {path, keys, spacing, alignToTangent,
  startOffset})` — our own addition: keys along a Flutter `Path`
  given in millimetres, y up, turned to the tangent. It covers
  arcs, splines and curved rows, and later anchors can reference
  its points. It has no YAML form.

Merge order per key is Ergogen's: built-in defaults, then the
config's key, the zone's key, the column's key, the zone's row and
the column's row. Tags merge element by element, `data` maps merge
key by key, scalars are replaced, and a field in `reset` removes a
value.

## YAML

`ErgoConfig.parseYaml` supports the `points` section of an
Ergogen config:

- dotted keys such as `columns.inner.rows.top.skip: true` (unnested),
- deep extension with `$unset`, including whole rows,
- `$extends` with a path (or paths) into the config,
- `units` and `variables` (variables win; a unit may refer only
  to units before it),
- `$skip` blocks, dropped as in Ergogen.

Every numeric expression is evaluated at parse time, with the
config's units and variables, so the model holds numbers and never
expression strings. `$unset` maps onto `ErgoKey.reset` (or
`ErgoRow.removed` for a row), and `$extends` is resolved while
parsing.

`$params`/`$args` and `$concat` throw `ErgoUnsupportedException`.
Everything outside `points` other than `meta`, `units` and
`variables` is ignored with a warning in `ErgoResult.warnings`.
Unknown structural keys in `points`, a zone, a column or an anchor
are errors, as in Ergogen; unknown key-level fields land in the
point's `data`.

## Placement semantics

Resolution follows Ergogen exactly, in millimetres, y up,
counter-clockwise positive:

- Defaults: `U=19.05`, `u=19`, `cx=18`, `cy=17`,
  `$default_stagger=0`, `$default_spread=u`, `$default_splay=0`,
  `$default_width=u-1`, `$default_height=u-1`,
  `$default_padding=u`.
- Expressions in YAML support `+ − * / ^`, parentheses, unary
  minus, implicit multiplication (`2u`), `sin`, `cos`, `tan`,
  `asin`, `acos`, `atan`, `sqrt`, `abs`, `min`, `max` (radians),
  the `deg` suffix, `pi`, `triangle_sss` and `triangle_asa`.
- A zone starts at its anchor; the anchor's rotation is the first
  cumulative rotation. Each column's `spread` (except the first
  column), `stagger`, `splay` and `origin` come from its first row
  only: spread and stagger move the unrotated zone anchor, and a
  non-zero splay turns the column about its origin, carried
  through earlier rotations. Down a column, `orient`, the local
  `shift` and `rotate` accumulate; `adjust` applies to a copy, and
  the running anchor then advances `padding` along local +y.
  (As in Ergogen, an `adjust` anchor cannot reference points — it
  shifts and turns the running point only.)
- Anchors apply base, `orient`, `shift`, `rotate`, then `affect`.
  `ref` reads only points resolved earlier (skipped points
  included, so a hidden point can anchor a thumb cluster).
  `aggregate` is `average` or `intersect` (the intersection of the
  parts' local +y axes). A non-number `orient`/`rotate` aims local
  +y at its target. `resist` keeps a mirrored point's shift and
  rotation from being negated.
- A zone's `rotate` turns its points about (0, 0); its mirror then
  copies them across the axis with `mirror_` names, and each
  point's `asym` (`both`, `source`, `clone` — aliases accepted)
  decides which copies survive. After all zones: the global
  `rotate`, then the global mirror for points not mirrored yet.
- Duplicate zone, column and row names are rejected, as are
  duplicate point names.

Out of scope, as in the spec: outlines, cases, PCBs, footprints,
`bind`/`autobind` and `tags` filtering. `bind` and `autobind`
fields are carried as point data but do nothing.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard_ergo/example)
builds a small split with the typed `ErgoConfig` model, shows it in a
`KeymapView` with printed legends, sculpted keycaps and a case, attaches
the switches its bindings sit on, and writes the config back with
`toYaml`.

### Dart API migration

Use `ErgoAggregateMethod.average` or `.intersect` for `ErgoAggregate.method`, and `ErgoAsymmetry.both`, `.source`, or `.clone` for `ErgoKey.asym` and resolved metadata. These fields previously accepted strings. YAML continues to accept its existing strings and aliases.
