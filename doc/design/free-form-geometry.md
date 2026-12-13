# Free-form geometry

Rotated keys, polygon keys that tessellate edge to edge, and layouts
designed the way Ergogen and keyboard-layout-editor.com (KLE) design them.
Target release: 0.7.0.

This starts after the eight phases of `api-1.0.md` are merged. It relies
on several of their results: `CanvasChild` and the sensor names (phase 5),
string ids and `KeyStyle` (phase 4), `NamedCustomAction` (phase 7), and
`sensor_kit.dart` (phase 6). **The names here are fixed**, as in that
spec. The "Rules for every phase" section of `api-1.0.md` applies to every
phase here, and so does its PR process.

## Background

Today the resolver turns the layout tree into axis-aligned rectangles.
Each `KeyGeometry` has a `hitBounds` cell and a `keycap`, which is the cell
inset by the theme's spacing. A `KeyShape` draws inside the keycap and
decides where the key can be touched. `CanvasNode` places children freely
and lets them overlap, and the body resolves a touch to the topmost shape
that contains it, or else the nearest one.

That leaves three gaps:
- **No rotation.** Painting, hit tests, cutouts, popups, semantics and
  focus all assume upright rectangles.
- **Spacing shrinks the rectangle, not the outline.** A triangle's slanted
  sides get a different gap from its base, so polygon keys can't tile with
  an even gap.
- **No way to author or import** Ergogen or KLE layouts.

The facts about Ergogen and KLE that this spec relies on come from a
source read of both projects. They are restated where they matter.

## Goals

1. **Geometry in the core, authoring outside it.** Rotation, polygons and
   outline spacing are engine features. A placement language and a file
   importer can be replaced wholesale, so they go in companion packages.
2. **One resolved model.** Every key resolves to its centre, size,
   clockwise rotation and an outline in its own frame. Importers bake
   pivots, anchors and mirroring into that model, so the core knows none of
   those concepts.
3. **Physical behaviour.** A rotated key behaves like a key turned on the
   desk: its label and gestures turn with it, while popups stay upright and
   readable.

## Conventions (all phases)

- **Canvas units.** 1 unit is one key width (KLE's "u"). `x` grows to the
  right and `y` grows **downward**.
- **Angles** are in **degrees, positive clockwise on screen**, in the
  public API. That matches KLE's `r` directly; Ergogen's `r` is negated on
  import.
- **Rotation is paint and hit-testing only.** A rotated key never moves or
  resizes another key, and every motion of a key stays paint, as the
  existing invariant says.

---

## Phase G1: rotation in the core

### API

- **`CanvasChild` gains rotation:**
  - `final double rotation`: degrees, clockwise, default 0.
  - `final Offset? pivot`: the point the key turns around, in canvas units.
    Null means the child's centre.
  - `final bool isLabelUpright`: default false.

  The child's `x`, `y`, `width` and `height` describe it *before*
  rotation, so the KLE convention maps directly.
- **`KeyGeometry` gains:**
  - `final double rotation`: radians, clockwise, about `center`.
  - `Offset get center`: the centre of `hitBounds`, after the pivot is
    baked in.
  - `Rect get bounds`: the axis-aligned bounding box of the rotated
    `hitBounds`.
  - `Offset toLocal(Offset bodyPoint)` and `Offset toBody(Offset localPoint)`.
  - `Path get outlinePath`: the keycap outline in body coordinates, after
    rotation.

  `hitBounds`, `keycap` and `anchor` keep their meaning, in the key's
  *unrotated* frame. When `rotation` is 0, every existing value is
  unchanged.
- **The resolver** applies `pivot` by moving the centre:
  `center' = pivot + R(θ)·(center − pivot)`. The key itself still turns
  about its own centre, so a whole cluster can share one pivot, as KLE's
  `rx`/`ry` and Ergogen's splay origin do.
- **`SensorSlot`** inside a `CanvasChild` rotates the same way.
- **New factory `CanvasNode.fitted(List<CanvasChild> children, {double padding = 0, CanvasFit fit})`.**
  It computes `width` and `height` from the rotated bounds of the
  children, then moves them so the smallest x and y equal `padding`. The
  importers in phases G3 and G4 use it.
- **`KeyboardLayout.validate`** checks that each child's rotated bounds lie
  inside the canvas.

### Behaviour

- **Painting:**
  - A rotated key paints its normal upright face, turned by `rotation`
    about its centre, and its press motion turns with it.
  - With `isLabelUpright`, the label and hints are counter-rotated about
    the key's centre so they read upright, while the cap still turns.
- **Hit-testing:**
  - The body maps the touch point into each candidate key's frame with
    `toLocal`, then applies today's rules to the local `hitBounds` and
    shape.
  - "Nearest shape" distances are measured to `outlinePath`.
  - The margin beside a row's outer keys applies only to unrotated
    rectangle keys.
- **Gestures** are measured in the key's own frame:
  - the alternate slide "down"
  - the Backspace word swipe
  - the spacebar cursor drag
  - long-press movement thresholds

  A sensor in a rotated slot gets contact positions in its own frame, so a
  rotated stick's "up" is its own up.
- **Popups:** the press preview and the alternates popup stay upright.
  They anchor to the top centre of the key's `bounds`, then flip and clamp
  as today. Right-to-left handling doesn't change.
- **Cutouts:** a floating sensor's cutout is computed with path operations
  between `outlinePath` and the sensor's outline in body coordinates. It
  is then mapped back into the key's frame for painting. As today, it never
  moves a key or its touch area.
- **Semantics:** a key's semantics rectangle is its `bounds`. Focus and
  semantics order is reading order by the centre of `bounds`, top to bottom
  and then left to right. D-pad moves go to the nearest centre in the
  pressed direction, as today.

### Exit gate

- **Unit tests** for the resolver (pivot baking, `bounds`, `toLocal` and
  `toBody` round trips) and for `CanvasNode.fitted`.
- **Hit-test tests** on a 25° cluster for:
  - corners
  - the gap between neighbours
  - overlap
  - the nearest-shape fallback
- **Gesture tests** for a slide down on a key rotated 90°, and a Backspace
  swipe on a key rotated 30°.
- **Popup tests:** upright, and inside the screen.
- **Cutout test:** a floating sensor over rotated keys.
- **Semantics order test** on a fan.
- **New goldens:** `layered_keyboard_rotated_cluster.png` and
  `layered_keyboard_rotated_upright_labels.png`. Existing goldens don't
  change.

---

## Phase G2: polygon keys and outline spacing

### API

- **`KeyShape.polygon(List<Offset> vertices)`** → `PolygonKeyShape`.
  - Vertices are fractions of the cell, from (0,0) top-left to (1,1)
    bottom-right, in order, forming a simple polygon.
  - Concave shapes are allowed (an L-shaped ISO Enter).
  - Equality is by value.
- **`KeyShape.regularPolygon({required int sides, double rotation = 0})`**
  → `RegularPolygonKeyShape`: inscribed in the cell's ellipse, with
  `rotation` in degrees clockwise and a vertex at the top when `rotation`
  is 0. `sides` must be at least 3.
- **Spacing for polygons follows the outline.** For `PolygonKeyShape` and
  `RegularPolygonKeyShape`:
  - The keycap equals the cell, with no rectangle inset.
  - The painted and touchable outline is the polygon inset by half the
    theme's key spacing on every edge. Each edge line moves inward by the
    same distance, and corners are mitred, then rounded by the theme's
    corner radius.
  - Two neighbouring polygons that share an edge therefore show exactly one
    key spacing between them.
  - If an inset would collapse the polygon or make it intersect itself,
    `validate()` reports the slot.
  - The other built-in shapes keep today's rectangle inset.
- **`CustomKeyShape.outline(Path Function(Rect cell, double inset) builder)`**
  opts a custom shape into outline spacing. The plain `CustomKeyShape`
  keeps today's behaviour.
- **`abstract final class Tessellations`** builds `CanvasNode`s, so the
  resolver stays unchanged. Each method fills a canvas with unrotated
  polygon slots whose shared edges line up:
  - `static CanvasNode triangles({required int rows, required int columns, String Function(int row, int column)? idOf})`:
    alternating up and down triangles, one unit wide at the base.
  - `static CanvasNode hexagons({required int rows, required int columns, HexOrientation orientation = HexOrientation.pointyTop, String Function(int row, int column)? idOf})`:
    offset rows (pointy top) or offset columns (flat top), one unit across
    the flats.
  - `static CanvasNode rhombi({required int rows, required int columns, double angle = 60, String Function(int row, int column)? idOf})`.

  `idOf` defaults to `'t:$row:$column'`. Ids are in reading order.
  `enum HexOrientation { pointyTop, flatTop }`.
- **Hit-testing** between tessellated keys uses the inset outlines. A touch
  in the spacing gap goes to the nearest outline, so there are no dead
  strips between keys.

### Exit gate

- **Inset tests:**
  - equal gaps on every shared edge of a triangle grid and a hex grid
  - an L-shaped polygon
  - the collapse error
- **Hit tests** at shared edges and at vertices where three or more keys
  meet.
- **Example:** a hexagon letters page in `example/`.
- **New goldens:** `layered_keyboard_hexagons.png`,
  `layered_keyboard_triangles.png` and `layered_keyboard_iso_enter.png`.
  Existing goldens don't change.

---

## Phase G3: `flutter_layered_keyboard_kle`, KLE import

A new companion package set up like `flutter_layered_keyboard_panels`. It
depends on `flutter` and the core.

### API

- **`KleLayout.parse(String source) → KleLayout`:**
  - It accepts standard JSON and KLE's lenient form with unquoted keys.
  - It throws `KleFormatException`, with the row, key and reason, on bad
    input. A metadata object anywhere but first is an error.
  - An `r`, `rx` or `ry` that isn't in a row's first property bag is also
    an error.
- **`KleLayout` fields:**
  - `List<KleKey> keys`, in file order, with decal keys dropped
  - `KleMetadata metadata`: `name`, `author`, `notes`, `backgroundColor`,
    and `extras` as a raw map
- **`KleKey` fields:**
  - `String id`: `'kle:<index>'`
  - `double x, y, width, height`
  - `double? x2, y2, width2, height2`
  - `double rotation`, `double rotationX`, `double rotationY`
  - `List<String?> labels`: 12 normalized slots, HTML stripped and
    entities decoded
  - `String? primaryLabel`: slot 4, else slot 0, else the first non-empty
    slot
  - `Color? color`
  - `bool isHoming`, `bool isGhost`
  - `bool get isStepped`: true when the second rectangle differs from the
    first
- **`KleLayout.toLayout({String id = 'kle', double padding = 0}) → KeyboardLayout`:**
  - It builds `CanvasNode.fitted` children.
  - Each key's position and size are its first rectangle. `rotation` is
    `r` and `pivot` is (`rx`, `ry`).
  - A stepped key's position and size are the union bounds of its two
    rectangles, and its shape is `KeyShape.polygon` of the union, in
    fractions of those bounds.
- **`KleLayout.toLayer(String name, {String? layoutId, KeyBinding? Function(KleKey key)? bind, bool importColors = false}) → KeyboardLayer`:**
  - The default `bind` maps a single-character label to a character key.
  - Labels match these names case-insensitively: Enter/Return,
    Backspace/Bksp, Shift (with `role: KeyRole.shift`), Tab, Space or an
    empty key 4u or wider, Caps Lock, Esc. Each maps to its built-in
    binding.
  - Any other label maps to `KeyboardAction.custom(label)` with the label
    shown.
  - A `null` from `bind` leaves the slot empty.
  - Front legends (slots 9–11) become the caption.
  - With `importColors`, `c` becomes `KeyStyle(color:)`.
  - Ghost keys get a 40%-opacity `KeyStyle`, and homing keys get no visual
    change.

### Cursor semantics (must match KLE exactly)

- **Positions are relative.** `x` and `y` are deltas added to the cursor.
  After each key, `x += width`, using the *primary* width only.
- **Values reset after each key:** `w` and `h` go back to 1; `x2`, `y2`,
  `w2`, `h2`, `n`, `l` and `d` go back to 0 or false. `w2` and `h2` equal
  0 means "follow `w`/`h`".
- **Everything else carries over**, including `r`, `rx`, `ry`, `a`, `c`
  and `g`.
- **At the end of every row**, `y += 1` and `x = rx`. An `rx` or `ry` in a
  row's first bag resets the cursor to (`rx`, the last `ry`).
- **Bag order.** A property bag applies in KLE's fixed order, whatever the
  key order in the JSON: `r`, `rx`, `ry`, `a`, `f`/`f2`/`fa`, `p`, `c`,
  `t`, `x`, `y`, `w`, `h`, `x2`, `y2`, `w2`, `h2`, `n`, `l`, `d`, `g`.
- **Falsy values.** Most properties apply only when truthy; `r`, `rx`, `ry`,
  `a` and `g` apply whenever they are present.
- **Labels.** Lines map to slots through KLE's alignment table for `a`
  values 0–7. A slot the table marks −1 is dropped.

### Exit gate

- **Fixture tests:** parse these three KLE files and assert every key's
  rectangle, rotation and polygon against hand-computed values:
  1. `[[{"w":1.5,"c":"#ff0000"},"A","B",{"x":0.5},"C"]]`
     - A is (0, 0, 1.5, 1)
     - B is (1.5, 0, 1, 1)
     - C is (3, 0, 1, 1)
  2. `[[{"r":25,"rx":4,"ry":2},"A","B"],["C","D"]]`
     - before rotation, A is (4,2), B (5,2), C (4,3), D (5,3)
     - after rotation about (4,2), A's corners are (4,2), (4.906,2.423),
       (4.484,3.329) and (3.577,2.906)
  3. `[[{"w":2},"A",{"x":0.25,"w":1.25,"w2":1.5,"h":2,"h2":1,"x2":-0.25},"Enter"],["B"]]`
     - Enter's union polygon is (2,0) (3.5,0) (3.5,2) (2.25,2) (2.25,1) (2,1)
     - the cursor after Enter is at 3.5
     - B is (0, 1, 1, 1)
- **Real layouts:** KLE's "ANSI 104" and "ISO 105" presets, saved as
  fixtures, import with the right key count and no overlaps, and render
  through a golden: `kle_ansi_104.png`.
- **Example:** an example page imports a pasted KLE JSON and shows it in
  a `KeymapView` with `KeyboardSizing.units()`, from
  `tester-and-editor.md`, so it keeps its true proportions.
- All the checks under `api-1.0.md`'s "Rules for every phase" pass.

---

## Phase G4: `flutter_layered_keyboard_ergo`, Ergogen-style placement

A new companion package. It depends on `flutter`, the core and `yaml`
(dart-lang). The typed Dart model is primary; YAML parses into it. The
package works in millimetres, like Ergogen, and converts to units at the
end.

### API

- **Config model:**
  - `ErgoConfig({Map<String, Object> units, List<ErgoZone> zones, ErgoKey key, double rotate, ErgoMirror? mirror})`
  - `ErgoZone(String name, {ErgoAnchor? anchor, List<ErgoColumn> columns, Map<String, ErgoKey> rows, ErgoKey key, double rotate, ErgoMirror? mirror})`
  - `ErgoColumn(String name, {ErgoKey key, Map<String, ErgoKey> rows})`
  - `ErgoKey`: every field is optional and unset by default, `$unset` is
    represented as `ErgoKey.unset`, and its `extend` method does the
    merge. Fields:
    - placement: `stagger`, `spread`, `splay`, `origin`, `orient`,
      `shift`, `rotate`, `adjust` (an `ErgoAnchor`), `padding`
    - size: `width`, `height`
    - inclusion: `skip`, `asym`, `mirror` (an `ErgoKey`)
    - naming and data: `name`, `colrow`, `tags`, `data`

    Each numeric field is a `num` or an expression `String`.
  - `ErgoAnchor({String? ref, ErgoAggregate? aggregate, Object? orient, Object? shift, Object? rotate, String? affect, bool resist})`,
    and `ErgoAnchor.chain(List<ErgoAnchor>)`.
  - `ErgoMirror({ErgoAnchor? ref, double? x, double distance = 0})`
- **`ErgoConfig.parseYaml(String source)`** supports the `points` section
  of an Ergogen config:
  - dotted keys (unnest), deep extend with `$unset`, `units` and
    `variables`
  - `$extends`
  - `$params` and `$concat`, which throw `ErgoUnsupportedException`

  Everything outside `points` (outlines, cases, PCBs) is ignored, with a
  warning in `ErgoResult.warnings`.
- **`ErgoConfig.resolve() → ErgoResult`:**
  - `Map<String, ErgoPoint> points`, where each `ErgoPoint` holds
    `x`, `y`, `r` (mm, y up, counter-clockwise) and `meta`
  - `List<String> warnings`
- **`ErgoResult.toLayout({String id = 'ergo', double padding = 0.25}) → KeyboardLayout`:**
  - It converts each point: `x / u`, `−y / u`, rotation `−r`, normalized to
    (−180, 180], and size `width / u` by `height / u`.
  - It then builds `CanvasNode.fitted` children centred on the converted
    point, each a `KeySlot` whose id is the point name.
  - Mirrored keys keep their `mirror_` prefix.
  - Skipped points are dropped.
- **Our own addition, `ErgoPathZone(String name, {required Path path, required List<String> keys, double? spacing, bool alignToTangent = true, double startOffset = 0})`:**
  - It places keys along a Flutter `Path` given in mm, y up, with
    `PathMetric.getTangentForOffset`, `spacing` mm apart (default `u`),
    each turned to the tangent.
  - It covers arcs, splines and curved rows, which Ergogen expresses only
    through chained rotations.
  - It is a `ErgoZone` subtype and may be referenced by later anchors.

### Semantics (must match Ergogen exactly)

- **Units:**
  - Defaults: `U=19.05`, `u=19`, `cx=18`, `cy=17`, `$default_stagger=0`,
    `$default_spread=u`, `$default_splay=0`, `$default_width=u-1`,
    `$default_height=u-1`, `$default_padding=u`.
  - `variables` override `units`.
  - Units are evaluated in order, and a unit may refer only to units before
    it.
  - Expressions support `+ − * / ^`, parentheses, unary minus, `sin`,
    `cos`, `tan`, `asin`, `acos`, `atan`, `sqrt`, `abs`, `min`, `max` (in
    radians), the `deg` suffix, `pi`, `triangle_sss` and `triangle_asa`.
- **Merge order for each key:**
  `default ← points.key ← zone.key ← column.key ← zone.rows[row] ← column.rows[row]`.
  Objects merge key by key, arrays merge element by element, and scalars
  are replaced.
- **Placement (per zone):**
  - The zone anchor's rotation becomes the first cumulative rotation.
  - For each column, `spread` (not on the first column) and `stagger`
    move the *unrotated* zone anchor, and they come from the column's first
    row only. `splay` and `origin` also come from the first row.
  - A non-zero `splay` pushes a rotation about `origin`, carried through
    the earlier rotations.
  - The running anchor applies all rotations in turn. Then for each row:
    `r += orient`, a shift in the local frame, `r += rotate`. These three
    accumulate within the column.
  - `adjust` is applied to a copy, so it doesn't accumulate.
  - The anchor then advances `padding` along local +y.
  - The zone's `rotate` turns its points about (0,0).
  - The zone mirror mirrors them: `x' = 2·axis − x`, `r' = −r`, names get
    `mirror_`, and `asym` decides which copies survive.
  - After all zones: the global `rotate`, then the global mirror for points
    not mirrored yet.
- **Anchors** apply base, then `orient`, then `shift`, then `rotate`, then
  `affect`, in that order.
  - `ref` reads only earlier points.
  - `aggregate` is `average` or `intersect`.
  - A non-number `orient` or `rotate` aims local +y at its target.
  - `resist` keeps a mirrored point's shift and rotation from being
    negated.

### Exit gate

- **Thumb-fan test.** The config is this:

  ```yaml
  points:
    zones:
      thumbfan:
        key: {spread: 0, origin: [0, -57]}
        columns:
          inner:  {rows: {near: {}, far: {}}}
          home:   {key: {splay: -20}, rows: {near: {}, far: {}}}
          outer:  {key: {splay: -20}, rows: {near: {}, far: {}}}
  ```

  It must give these points (mm, y up, `r`), within 0.01:

  | Point | x | y | r |
  |---|---|---|---|
  | `inner_near` | 0 | 0 | 0 |
  | `inner_far` | 0 | 19 | 0 |
  | `home_near` | 19.495 | −3.438 | −20 |
  | `home_far` | 25.993 | 14.416 | −20 |
  | `outer_near` | 36.639 | −13.336 | −40 |
  | `outer_far` | 48.852 | 1.219 | −40 |

  In canvas units relative to `inner_near`, `home_near` must be
  (1.026, 0.181) at 20°.
- **Other tests:**
  - the merge order with `$unset`
  - stagger only on the first row
  - mirroring with `asym`
  - `aggregate: intersect`
  - unit expressions with forward-reference errors
  - an `ErgoPathZone` on a circular arc, where centres sit on the arc,
    `spacing` apart, turned to the tangent
- **Example:** a split ergonomic keyboard page with column stagger, a
  splayed pinky column and a mirrored thumb fan. It has a golden:
  `ergo_split.png`.
- All the checks under `api-1.0.md`'s "Rules for every phase" pass.

---

## Out of scope

- **From Ergogen:** outlines, cases, PCBs, footprints, `bind`/`autobind`
  and `tags` filtering.
- **From KLE:** profiles, switch metadata, fonts and text sizes,
  background images and the CSS radii string, and exporting back to KLE.
- **Combos** are a separate ROADMAP item.
- **Key groups** (one shared outline over several keys, hat sectors) are
  the 0.7.0 ROADMAP item that sits next to this. They build on phase G2's
  polygons and get their own spec.
