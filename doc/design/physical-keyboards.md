# Physical keyboards: legends, keycaps, cases, and layouts in Dart

Draws a physical keyboard the way people expect one to look, and lets
people write KLE and Ergogen layouts in Dart, not only import them as
text. Nothing is published yet, so **breaking changes are allowed**
wherever they make the API better. Status: draft for review.

## Background

The Tester, Editor and import pages of the example showed four gaps.

1. **Legends.**
   - **Today:** a binding has one centred `label` or `icon`, a small
     `hintLabel` along the top edge (left, centre or right), and a
     `caption` under the label. That suits a phone keyboard.
   - **Missing for keycaps:**
     - one legend in the top-left corner;
     - two legends stacked, top and bottom, aligned left or centred
       (`!` over `1`);
     - an icon followed by text.
   - `labelBuilder` can draw each of these, but every app would rewrite
     the same widget.
   - The KLE parser reads all 12 legend positions, but `toLayer` keeps
     only the main legend and the front ones.
2. **Keycaps.**
   - **Today:** `KeyStyle` and the theme give colour, border, radius and
     a shadow (`KeyShadowStyle`: lip, soft, none). Every key is a flat
     rounded rectangle.
   - **Missing:** a 3D keycap, with a top face set into a darker rim and
     lit from one side, like VIA's.
   - The stick painters in `sensor_painters.dart` already fake depth with
     gradients, so the technique exists in the package.
3. **Case.**
   - **Today:** in units mode the board is centred and the theme's
     `backgroundColor` fills the rest of the width.
   - **Missing:** a case that hugs the keys, with its own padding,
     decoration, corner radius or image.
4. **Authoring.**
   - **KLE:** a layout can only be parsed from text. Building `KleKey`s
     by hand means absolute positions, without KLE's cursor.
   - **Ergogen:** the typed model exists, but its values are `Object?`.
     Loose numbers, lists and expression strings fail only when the
     layout is resolved, and there is no export back to YAML.
   - **Testers:** a tester needs each key's `PhysicalKeyboardKey`.
     - KLE has none.
     - The core's `Keymap.keyIdForPhysical` only knows characters, Enter,
       Backspace, Space, Shift, Tab, Caps Lock and Esc.
     - So the example's Tester lists all 104 physical keys by hand.

## Goals

1. **A physical keyboard looks like one.** Legends at their real
   positions, a keycap with depth and a case around the board. The
   phone look stays the default, and one theme switch gives the
   physical look.
2. **Optional and pluggable.** Flat stays the default keycap. Keycap
   styles are a family with a `Custom…` escape hatch, as the design
   invariants require. A custom style can draw anything the built-in
   ones draw.
3. **Write layouts the way their tools do, in Dart.**
   - The same terms as KLE and Ergogen, and the same results as parsing
     their text.
   - Export back to their text, so a layout can be opened in their tools.
   - Think drift: a typed Dart API over a well-known language.
4. **Anything drawn from a layout can be tested.** A tester needs only
   the layout. Physical keys come with it: worked out from KLE legends
   automatically, and supplied by the host for Ergogen.

## Rules for every phase

- **Process:** as in `api-1.0.md`: one PR per phase, against `dev`.
- **Breaking changes are allowed**, but each one goes in the changelog
  with how to update.
- **Everything that already holds still holds:**
  - painting is paint-only and a key never moves another;
  - reduced motion, text scaling, focus and semantics;
  - left-to-right physical layouts.
- **Visual changes:** goldens for every visual change, generated on
  macOS and compared on Linux, as now.

---

## Phase L1: legends (core, breaking)

### Model

```dart
/// Where a legend sits on the keycap: KLE's 12 positions.
enum KeyLegendPosition {
  topLeft, topCenter, topRight,
  centerLeft, center, centerRight,
  bottomLeft, bottomCenter, bottomRight,
  frontLeft, frontCenter, frontRight,
}

/// One legend: text, an icon, or an icon followed by text.
@immutable
class KeyLegend {
  const KeyLegend(this.text, {this.icon, this.color, this.scale});
  const KeyLegend.icon(IconData icon, {String? text, Color? color, double? scale});
  final String? text;
  final IconData? icon;
  final Color? color;
  /// Relative to the theme's size for the position: primary legends are
  /// larger than secondary ones.
  final double? scale;
}
```

`KeyBinding` gets:

```dart
/// The legends on the keycap, by position.
final Map<KeyLegendPosition, KeyLegend> legends;
```

### Removed or changed, all breaking

- **`label` and `icon` stay** as the primary legend, because popups,
  previews, Shift and semantics read them. The theme's legend layout
  decides where the primary legend sits.
- **`hintLabel`, `hintAlignment` and `hintBuilder` are removed.**
  - A hint becomes a legend at a top position.
  - A key with alternates and no legend at the theme's hint position
    gets one: the first alternate, as now.
  - `KeyboardTheme.hintAlignment` becomes the hint position of the
    theme's legend layout.
- **`caption` is removed.** It becomes a `bottomCenter` legend.
- **`labelBuilder` stays** as the escape hatch, and draws the primary
  legend only.

### Layout presets

`KeyboardTheme.legendLayout` holds a `KeyLegendLayout`:

| Preset | Primary legend | Shifted form (`shiftedLabel`, or a character's shifted pair) | Hint and alternates |
|---|---|---|---|
| `.phone()` (default) | centre | replaces it while Shift is on, as now | top-right badge |
| `.topLeft()` | top-left | not shown | top-right |
| `.stacked(align: left \| center)` | bottom | shown above it, always: `!` over `1`; aligned left or centred | none |
| `.centered()` | centre | shown above it, small | none |

- **Explicit legends win:** `legends` always overrides what the preset
  would put at that position.
- **Collisions:** only the primary legend has a fixed place. A secondary
  legend that would touch it shrinks, and is left out if it would become
  unreadable. This is today's hint rule, applied to every position.
- **Icon with text:** an icon and text in one legend sit on one line,
  icon first.

### KLE

- **Legends:** `toLayer` maps all 12 KLE slots to `legends`.
- **Primary legend:** the base character's slot is chosen as primary
  using KLE's alignment flags. For example, `!\n1` with `a: 4` gives
  primary `1` at the bottom left and `!` at the top left.
- **Imported theme:** KLE imports default to `KeyLegendLayout.stacked()`.
  Legends then stay where KLE drew them, even on a theme whose default
  is the phone layout.

### Tests

- Layout of every preset, LTR and RTL. Legends stay physical, so they
  don't mirror in right-to-left apps.
- Collision shrink and hide.
- Text scaling.
- Semantics are unchanged by legends.
- Golden: one ANSI row in each preset.

---

## Phase L2: keycap styles (core, breaking)

### Model

```dart
/// How a keycap is drawn. Flat is the default.
abstract base class KeycapStyle {
  const KeycapStyle();

  /// The face legends are laid out in, inside the key's outline: the
  /// whole outline for a flat cap, the inset top face for a sculpted one.
  Path face(Path outline, KeycapState state);

  /// Paints the cap under the legends.
  void paint(Canvas canvas, Path outline, KeycapState state, KeycapColors colors);
}

final class FlatKeycap extends KeycapStyle {
  const FlatKeycap({this.shadow = KeycapShadow.lip, this.elevation = 1});
}

final class SculptedKeycap extends KeycapStyle {
  const SculptedKeycap({
    this.lightAngle = -60,  // degrees, clockwise from up
    this.rimWidth = 0.12,   // fraction of the key's smaller side
    this.faceOffset = 0.04, // how far the face sits towards the back
    this.isDished = true,   // a subtle concave gradient on the face
    this.pressDepth = 0.5,  // how far the face sinks when pressed (0 to 1)
  });
}

/// The escape hatch: extend it to draw a keycap of your own.
abstract base class CustomKeycap extends KeycapStyle {
  const CustomKeycap();
}
```

`KeycapState` holds the pressed amount (0 to 1, already eased), whether
the key is active, hovered, focused or marked, and the scale.
`KeycapColors` holds the resolved key, rim, pressed and legend colours.

### Placement

- **Theme:** `KeyboardTheme.keycap`. `KeyboardTheme.physical(…)` and the
  KLE example use `SculptedKeycap`.
- **Per key:** `KeyStyle.keycap`.
- **Removed, breaking:** `keyElevation`, `keyShadowStyle` and
  `keyShadowColor` move into `FlatKeycap`, and the `KeyShadowStyle` enum
  becomes `KeycapShadow`.

### How a sculpted cap is drawn

All of it is built from the key's outline path, so rotated keys, polygon
keys and stepped KLE keys all work.

1. **Rim:** the outline, filled with the rim colour. By default the rim
   is the key colour darkened.
2. **Sides:** a linear gradient across the rim, lighter on the side that
   faces `lightAngle`.
3. **Face:** the outline inset by `rimWidth` and moved by `faceOffset`,
   filled with the key colour, with a slight gradient that is darker
   towards the front.
4. **Dish:** with `isDished`, a soft radial shade on the face.
5. **Press:** pressing moves the face down and shrinks the sides by
   `pressDepth`.
6. **Reduced motion:** the press jumps straight to its end state. The cap
   still looks 3D.

### Unchanged

- Marks, key group plates, cutouts around floating sensors, focus rings
  and popups keep their current painting, on top of the cap or around
  it.
- Sensors keep their own painters.

### KLE

- `importColors` also maps `t` (the legend colours, which KLE can set
  per legend) to `KeyLegend.color`.
- `c` maps to the key colour, as now.

### Tests

- A golden of each style.
- Polygon and rotated sculpted caps.
- Press states.
- Reduced motion.
- A `CustomKeycap` used through the public API only.

---

## Phase L3: the case (core, breaking)

```dart
@immutable
class KeyboardCaseTheme {
  const KeyboardCaseTheme({
    this.decoration,          // the case: color, gradient, image, border, shadow
    this.padding = EdgeInsets.zero, // between the case's edge and the keys
    this.fit = KeyboardCaseFit.keys,
    this.plate,               // optional decoration right under the keys
  });
}

enum KeyboardCaseFit {
  /// The case hugs the keys and their padding. The space beside it shows
  /// the background.
  keys,
  /// The case fills the available width, as today's background does.
  width,
}
```

- **Folded in, breaking:** `KeyboardTheme.backgroundColor`,
  `outerBackgroundColor` and `keyboardPadding` move into
  `KeyboardTheme.board`, a `KeyboardBoardTheme` with:
  - `background`: outside the case;
  - `case`: the `KeyboardCaseTheme` above;
  - `padding`: the board's own padding.
- **Defaults:**

  | Where | Fit | Background |
  |---|---|---|
  | `LayeredKeyboard` (phone) | `width` | as today |
  | `KeymapView` | `keys` | transparent, so the board sits on the page |

- **Where the case goes:** around the resolved key area, so it is the
  same in units mode and in stretched mode.
- **Also in this phase:** the review's `KeyboardSizing` cleanup. A
  `.units()` mode separate from the stretched mode, with no ignored
  parameters.

### Tests

- Goldens of a case that hugs the keys and one that fills the width.
- The case with scaling and scrolling in units mode.
- Key hit areas are unchanged by the case's padding.

---

## Phase L4: physical keys from layouts (core + kle)

### Core

- **`KeyboardLayout.physicalKeys`:** a `Map<String, PhysicalKeyboardKey>`
  from slot id to physical key. Physical keys belong to the layout's
  hardware, not to a layer, like sensors do.
- **`Keymap.keyIdForPhysical`:** uses the layout's map first, then
  today's guesses from the bindings.
- **`HardwareKeyMirror`:** picks the map up with no extra code.

### KLE

`toLayout(physicalKeys: …)` takes a `KlePhysicalKeys` option:

- **`KlePhysicalKeys.infer()`** (the default) works out each key from its
  legends and position:
  - **Named keys:** letters, digits, punctuation, F1 to F24, Esc, Tab,
    Caps, Enter, Backspace, Space, Ins, Del, Home, End, PgUp, PgDn,
    arrows, Print Screen, Scroll Lock, Pause, Menu.
  - **Left and right modifiers:** Shift, Ctrl, Alt, Win, Cmd and Option
    are told apart by which side of the spacebar's centre they sit on.
  - **ISO keys:** the key left of Z with `|` and `\` is `intlBackslash`;
    the `#` and `~` key beside Enter is `backslash`.
  - **Number pad:** a digit, operator, `Enter` or `.` that appears twice
    belongs to the pad when it sits in the right-hand cluster that
    `Num Lock` starts.
  - **Unknown keys:** a key that can't be worked out gets no physical
    key, and is reported in `KleLayout.unmappedKeys`.
- **Overrides:** a `(KleKey key, PhysicalKeyboardKey? inferred)`
  callback.

### Ergogen

- `ErgoResult.toLayout(physicalKeys: {'matrix_pinky_home': …})`.
- The host supplies the map; nothing is inferred.

### Tests

- Inference on the ANSI 104, ISO 105, 60%, TKL, Alice and numpad
  fixtures.
- The Tester page's hand-written list becomes the test's expected
  answer.

---

## Phase D1: KLE in Dart (kle, breaking where needed)

```dart
final kle = KleLayout.rows([
  [Kle.key('Esc'), Kle.key('F1', x: 1), Kle.key('F2'), Kle.key('F3')],
  [Kle.key('~\n`'), Kle.key('!\n1'), Kle.key('Backspace', w: 2)],
  [Kle.key('Tab', w: 1.5), Kle.key('Q'), Kle.key('W')],
  [Kle.props(c: Color(0xFF444444), a: 7),   // carries over, as in KLE
   Kle.key('Enter', x: 0.25, w: 1.25, h: 2, w2: 1.5, h2: 1, x2: -0.25)],
], metadata: const KleMetadata(name: 'Demo'));

kle.toSource();          // KLE JSON, for keyboard-layout-editor.com
kle.toSource(raw: true); // the bracketless raw-data form
```

### Items in a row

- **`Kle.key`:** a key, with KLE's own property names (`x y w h x2 y2 w2
  h2 r rx ry a c t f f2 fa p d g l n`).
  - The legend string uses KLE's `\n` convention.
  - A `legends:` map by `KeyLegendPosition` is accepted too.
- **`Kle.props`:** a bag of properties on its own.
- **Which properties persist:** they reset or carry over exactly as in
  KLE.

### One interpreter

- The parser turns JSON into these same items, and one interpreter runs
  KLE's cursor for both.
- `KleLayout.parse(s)` and `KleLayout.rows(items)` are equal for the
  same layout.

### Export

- `toSource` writes minimal KLE: a property only where it changes.
- `parse(toSource(x)) == x` holds for every fixture.

### Tests

- Builder and parser agree on every fixture.
- Round trip through `toSource` and `parse`.
- Builder errors carry the row and the key, like parse errors.

---

## Phase D2: Ergogen in Dart (ergo, breaking)

### Typed values

- **Numbers** are `double`.
- **`origin` and `shift`** are `(double, double)` records. Integer
  literals work in them: `origin: (-12, -19)`.
- **Units for Dart authors:** `ErgoUnits.u`, `cx` and `cy` are constants.
  Write `stagger: ErgoUnits.cy - 2`.
- **Expression strings disappear from the typed model.**
  - `ErgoConfig.parseYaml` evaluates every expression at parse time,
    with the config's `units` and `variables`.
  - This is equivalent to Ergogen, which also evaluates against the
    config's own units, and it removes the `Object?` fields.
- **`$extends` and `$unset` are YAML preprocessing.** They are resolved
  by the parser, so `unsetFields` and `isUnset` leave the model.

### Ordered collections

- `ErgoZone.rows` and `ErgoColumn.rows` become lists of `ErgoRow(name,
  key:)`, matching `columns`.
- Order is then part of the type, and `==` follows it.

### Anchors

- `ErgoAnchor(ref:, shift:, rotate:, orient:, affect:, aggregate:)`, all
  typed.
- `ErgoAggregate(parts:, method:)`.

### Export

- `ErgoConfig.toYaml()` writes the `points` section.
- Evaluated expressions come out as numbers. `toYaml` is equivalent to
  the source, not a copy of its text. The docs say so.

### Example: the 36-key split in Dart

```dart
final config = ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      anchor: const ErgoAnchor(rotate: 5),
      columns: const [
        ErgoColumn('pinky'),
        ErgoColumn('ring', key: ErgoKey(splay: -5, origin: (-12, -19), stagger: 12)),
        ErgoColumn('middle', key: ErgoKey(stagger: 5)),
        ErgoColumn('index', key: ErgoKey(stagger: -6)),
        ErgoColumn('inner', key: ErgoKey(stagger: -2)),
      ],
      rows: const [ErgoRow('bottom'), ErgoRow('home'), ErgoRow('top')],
    ),
    ErgoZone(
      'thumbfan',
      anchor: const ErgoAnchor(ref: 'matrix_inner_bottom', shift: (-7, -19)),
      columns: const [
        ErgoColumn('near'),
        ErgoColumn('home', key: ErgoKey(spread: 21.25, splay: -28, origin: (-11.75, -9))),
        ErgoColumn('far', key: ErgoKey(spread: 21.25, splay: -28, origin: (-9.5, -9))),
      ],
      rows: const [ErgoRow('thumb')],
    ),
  ],
  rotate: -20,
  mirror: const ErgoMirror(ref: 'matrix_pinky_home', distance: 223.7529778),
);
```

### Tests

- `parseYaml(source)` equals the Dart-built config for every fixture.
- `parseYaml(toYaml(c)) == c`.
- Resolving gives the same points as today, so the existing golden
  points don't change.

---

## Phase E: examples (example + package examples)

After the phases above, the `examples-polish` branch is reworked onto
them and merged as one PR:

- **Tester:** the board is written with `KleLayout.rows` (ANSI and ISO),
  and its physical keys are inferred. The hand-written list is deleted.
  Sculpted keycaps, stacked legends and a case.
- **Editor:** the VIA look, with sculpted caps, a case, stacked legends,
  and colour-coded layer and modifier keys.
- **Import KLE and Import Ergogen:** a "Source" and "Dart" toggle shows
  the same board as text and as builder code.
- **Package examples:** the KLE example is written with `KleLayout.rows`,
  the Ergo example with the typed `ErgoConfig`, and both show the
  export.

## Order

| Step | Phases, in parallel | Why |
|---|---|---|
| 1 | **L1** (core) and **D2** (ergo) | They touch separate packages. |
| 2 | **L2** (core) and **D1** (kle) | L2 lays legends out in the keycap face, so it needs L1. D1 uses L1's legend positions. |
| 3 | **L3** (core) and **L4** (core + kle) | L4 relies on D1's interpreter. |
| 4 | **E** | Uses everything above. |

## Open questions

1. Should `label` and `icon` also fold into `legends`, leaving a single
   source of truth? That's cleaner, but every keymap and every popup or
   preview would read the legend at its primary position instead.
2. Should `KeycapStyle` paint through a `CustomPainter`-like object that
   is passed the key's `Path`, as above, or give the cap a widget-level
   builder? A painter fits rotation, polygons and paint-only motion. A
   builder is easier for hosts, but costs one widget per key.
3. Should D2's typed model keep an `ErgoExpr` for authors who want
   expressions to survive `toYaml`, at the cost of a sealed value type
   on every numeric field?
4. Should the case live in the theme, as above, or be a widget parameter
   on `KeymapView` and `LayeredKeyboard`?

---

## Revisions after review

The draft was reviewed and the verdict was "agree with changes". The
decisions below **take precedence** over the sections above where they
conflict. They will be folded into the phase sections before work
starts.

### Contracts

A key has four independent parts. They coincide by default, and the
API lets them differ on purpose:

| Part | What it is | Where it lives |
|---|---|---|
| Primary content | what the key mainly shows | `KeyBinding.primaryLegend`, with `label` and `icon` as shorthands |
| Printed legends | everything else printed on the cap | `KeyBinding.legends` |
| Action | what pressing the key does | `KeyBinding.action` and `shiftedAction` |
| Physical identity | which switch on the board it is | `KeyboardLayout.physicalKeys`, by slot |

### L1: legends

1. **Primary legend.** The model becomes `primaryLegend`, an optional
   `primaryPosition` (null follows the theme's legend layout) and
   `legends` for the other fixed positions.
   - `label` and `icon` stay as constructor shorthands and getters.
     They are not stored a second time.
   - `KeyLegend` carries a `TextStyle` (font, weight, colour) and a
     finite, positive `scale`. It also has a `builder`, which replaces
     `hintBuilder` for any position.
2. **Hint and caption behaviour stays.** Before `hintLabel` and
   `caption` are removed, every behaviour they had keeps working:
   - the shifted state, and tap-dance count hints;
   - alternate hints and slide-down previews;
   - active icons and contextual Enter labels;
   - floating-sensor cutouts.
   
   `showKeyHints` and `showKeyCaptions` hide only generated legends.
   Printed legends always show.
3. **Printed legends suppress generated ones.** An explicit `!`/`1`
   never also gets an automatic hint or a centred `1`.
4. **One layout object.** `RenderKeyFace` is extended, not replaced, and
   it builds only the positions in use. Collisions between secondary
   legends, front legends and the slide animation of an off-centre
   primary legend all get rules and tests.
5. **No KLE in L1.** All KLE legend work moves to D1, including `t`,
   `f`, `f2` and `fa`.
   - Alignment flags decide only where a legend sits.
   - Which legend is primary, and which actions are inferred (`!\n1` →
     `character('1', shifted: '!')`; `7\nHome` is a pad 7, not a
     shifted Home), is a separate, documented heuristic. The `bind`
     callback overrides it.
   - An import never chooses the host's theme.

### L2: keycaps

1. **The family:**
   ```dart
   sealed class KeycapStyle {
     const factory KeycapStyle.flat(...) = FlatKeycap;
     const factory KeycapStyle.sculpted(...) = SculptedKeycap;
   }
   abstract base class CustomKeycap extends KeycapStyle {}
   ```
   - This matches `KeyShape`. Every style can be compared for equality
     and takes part in theme and `KeyStyle` merging, `copyWith` and
     `lerp`.
2. **Resting geometry is resolved once.**
   - Each style resolves a `KeycapGeometry` (`outline`, `face`,
     `legendBounds`, `frontLegendBounds`). It is cached by size, shape
     and style.
   - The face inset reuses the outline-spacing code that polygon keys
     already use.
   - A shape that can't be inset falls back to a documented
     bounding-rectangle face.
   - Fixtures: ISO Enter, a concave polygon, an ellipse, a narrow key,
     and a key cut out around a floating sensor.
3. **One press value.**
   - Pressing moves the face and its legends together, as a paint
     transform driven by the existing `KeyMotion` value. No relayout,
     and no second animation.
   - Reduced motion jumps to the end state.
4. **Shadows.**
   - `KeyShadowStyle` keeps its name, and the shadow colour moves into
     `FlatKeycap`.
   - Explicit `KeyStyle.shadow` lists, mark styles and sensor surfaces
     (`keycapShadows`) each get a stated rule.
5. **Homing bumps** are in scope: `KeyStyle.isHoming` paints a small bar
   on any style, and KLE's `isHoming` maps to it.

### L3: the case

1. **A sizing cleanup first.** `KeyboardSizing` is split into separate
   stretched and units variants in its own small PR, before the case,
   so geometry regressions stay separate from case regressions.
2. **What the case is.**
   - A theme member named `caseTheme`, because `case` is reserved in
     Dart: `KeyboardBoardTheme(backgroundColor, padding, caseTheme)`.
   - `fit` is nullable, so each widget supplies its own default.
3. **What it surrounds.**
   - A rectangle around the key area only. Toolbar, suggestions,
     panels and footer stay outside it.
   - It sizes to the keymap's largest layout, so it doesn't jump on a
     layer switch.
   - Cases shaped to the keys, and split cases, come later.
4. **Sizing.**
   - Scale mode subtracts the padding before fitting the unit.
   - Scroll mode keeps the unit and scrolls the case and the keys
     together.
   - Painting and hit testing share one origin. "Hit areas unchanged"
     is replaced by these rules.

### L4: physical keys

1. **Validation.** Unknown slot ids and duplicate physical keys are
   rejected. The map survives every rebuilt layout, including the
   floating-sensor transform. `KeyboardLayout` caches a reverse lookup.
2. **Lookup policy.**
   - `PhysicalKeyLookup { layoutOnly, layoutThenBindings, bindingsOnly }`.
   - Testers use `layoutOnly`; ordinary keymaps keep today's fallback.
   - The plan undersold today's binding guesses, which already include
     device keys, punctuation and part of the number pad.
3. **Inference returns a diagnosis.**
   - `kle.inferPhysicalKeys()` returns a `KlePhysicalKeyMapping`: the
     map, plus unmapped, ambiguous and conflicting keys. Pass the map to
     `toLayout(physicalKeys:)`.
   - Clusters are found first, from resolved positions.
   - Overrides can also set a key to none on purpose.
   - It is a documented heuristic for ANSI and ISO; standalone and
     left-hand pads, splits and non-US boards get tests or are
     documented as limits.
4. **Fixtures.** The Tester page's ANSI and ISO lists become test
   fixtures. Tests also check that editing bindings, layers or legends
   never changes a physical key.

### D1: KLE in Dart

1. **Source document vs resolved layout.**
   - `KleDocument` is the authored form: typed rows of a closed
     `KleItem` family. It keeps property bags, decals and markup.
   - `KleDocument.resolve()` gives the `KleLayout` of resolved
     `KleKey`s.
   - `KleDocument.parse` and `KleDocument.rows` build the same document.
   - `toSource()` lives on the document.
   - A layout built straight from absolute `KleKey`s is exported by
     writing each key's absolute position. That is documented.
2. **Export: valid first, short later.**
   - Exported source must import again correctly before any work goes
     into making it short.
   - Independently checked reference fixtures cover:
     - cursor resets and consecutive property bags;
     - rotations and secondary rectangles;
     - all eight alignments and sparse legends;
     - `t`, `f`, homing, ghosts, decals and metadata.
3. **Legends.**
   - The source model holds only what KLE can encode.
   - Positioned-legend maps are a Dart shorthand.
   - Conflicting inputs (a raw legend string and a map) are rejected.
4. **Stable ids.** `Kle.key(..., id: 'q')` gives a slot a stable id.
   Otherwise ids are sequential and change when keys are inserted, and
   the docs say so for editors.

### D2: Ergogen in Dart

1. **Inheritance keeps three states.** Inheriting a value, supplying
   one and clearing one all survive:
   - `ErgoKey(reset: {ErgoKeyField.padding})`;
   - `ErgoRow.removed('r2')`;
   - the merge tests stay as acceptance tests.
2. **Point references stay typed and resolve late.**
   - `ErgoAngle.degrees(5)` and `ErgoAngle.toward('east_c_r')` for
     `orient` and `rotate`.
   - Anchor chains, nested references, `resist`, aggregates and mirror
     overrides are all kept.
3. **No `ErgoExpr` on numeric fields.**
   - Numbers are evaluated when the YAML is parsed.
   - Units that change defaults, such as `u` for widths, spread and
     padding, are kept in the model.
4. **What `toYaml()` covers.**
   - It is defined for the subset Ergogen can express. `ErgoPathZone`
     throws `ErgoUnsupportedException`.
   - Warnings no longer count towards equality.
   - The guarantee is that the resolved points come out the same:
     positions, rotations, names, sizes and metadata.
   - Duplicate zone, column and row names are rejected.

### Every phase

- A breaking PR also updates every example, companion package and test
  it breaks, so `dev` stays green between phases.

### E: examples

1. **A real virtual keyboard.** A text field typing on a `LayeredKeyboard`
   built from a KLE layout and from an Ergogen layout: Shift, Backspace,
   Enter, modifiers and a layer switch.
2. **Source and Dart side by side** only for the built-in presets. Pasted
   source gets diagnostics and normalised export. A general `toDart()`
   generator is out of scope.
3. **Editor and Tester keep their behaviour**, including chatter
   detection and the keycodes the host owns. The editor shows that
   changing legends or actions leaves a key's physical identity as it
   was.
4. **Shown in examples, not built into the core:**
   - layer-coloured legends;
   - several layers printed on one cap, composed by the host;
   - Caps, Num and Scroll Lock lights.

### Revised order

| Step | Work, in parallel |
|---|---|
| 0 | **S0**: `KeyboardSizing` split (core, small) |
| 1 | **L1**: core legends, and **D2**: typed Ergogen |
| 2 | **L2**: keycaps, and **D1**: KLE document, legend import and colours |
| 3 | **L3**: case, and **L4**: physical keys |
| 4 | **E**: examples |

### Later, out of scope here

- Named profiles (Cherry, OEM, SA).
- JIS and regional inference.
- Rotary encoders, as sensors.
- VIA/QMK `info.json` import, as a companion package.
- Cases shaped to the keys, and split cases.
- `toDart()`.
