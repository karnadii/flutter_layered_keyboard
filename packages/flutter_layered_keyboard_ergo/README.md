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

The typed Dart model is primary; YAML parses into it.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_ergo:^0.1.0-dev.1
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

## The typed model

- `ErgoConfig({units, zones, key, rotate, mirror, warnings})` — the
  whole board's settings. `units` maps names to numbers or
  expression strings.
- `ErgoZone(name, {anchor, columns, rows, key, rotate, mirror})` and
  `ErgoColumn(name, {key, rows})`.
- `ErgoKey` — every field optional and unset by default. Placement:
  `stagger`, `spread`, `splay`, `origin`, `orient`, `shift`,
  `rotate`, `adjust` (an `ErgoAnchor`), `padding`. Size: `width`,
  `height`. Inclusion: `skip`, `asym`, `mirror` (an `ErgoKey` of
  overrides for the mirrored copy). Naming and data: `name`,
  `colrow`, `tags`, `data`. Numeric fields are a `num` or an
  expression string. `ErgoKey.unset` is the `$unset` marker, and
  `extend` merges one key over another.
- `ErgoAnchor({ref, aggregate, orient, shift, rotate, affect,
  resist})`, `ErgoAggregate({parts, method})`, `ErgoMirror({ref, x,
  distance})`, and `ErgoAnchor.chain([...])`.
- `ErgoPathZone(name, {path, keys, spacing, alignToTangent,
  startOffset})` — our own addition: keys along a Flutter `Path`
  given in millimetres, y up, turned to the tangent. It covers
  arcs, splines and curved rows, and later anchors can reference
  its points.

Merge order per key is Ergogen's: built-in defaults, then the
config's key, the zone's key, the column's key, the zone's row and
the column's row. Objects merge key by key, arrays element by
element, scalars are replaced, and `$unset` removes a value.

## YAML

`ErgoConfig.parseYaml` supports the `points` section of an
Ergogen config:

- dotted keys such as `columns.inner.rows.top.skip: true` (unnested),
- deep extension with `$unset`, including whole rows,
- `$extends` with a path (or paths) into the config,
- `units` and `variables` (variables win; a unit may refer only
  to units before it),
- `$skip` blocks, dropped as in Ergogen.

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
  `$default_width=u-1`, `$default_height=u-1`, `$default_padding=u`.
- Expressions support `+ − * / ^`, parentheses, unary minus,
  implicit multiplication (`2u`), `sin`, `cos`, `tan`, `asin`,
  `acos`, `atan`, `sqrt`, `abs`, `min`, `max` (radians), the `deg`
  suffix, `pi`, `triangle_sss` and `triangle_asa`.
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

Out of scope, as in the spec: outlines, cases, PCBs, footprints,
`bind`/`autobind` and `tags` filtering. `bind` and `autobind`
fields are carried as point data but do nothing.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/dev/packages/flutter_layered_keyboard_ergo/example)
imports a 36-key split from an Ergogen config, binds it as a QWERTY
split and shows it in a `KeymapView`. The gallery app's "Import
Ergogen" page adds pasting your own config and inspecting its keys.
