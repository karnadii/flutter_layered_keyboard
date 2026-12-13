# Key groups

Several ordinary keys that look and feel like one control: an ABXY
cluster on a round plate, a D-pad cut from one cross, an inverted-T of
arrows, a media cluster. Target release: 0.7.0, after phase G2 of
`free-form-geometry.md`.

This builds on results of other specs:
- **`api-1.0.md`:** string ids and `KeyStyle` (phase 4), `CanvasChild`
  and the sensor names (phase 5), `KeyBehavior` (phase 8).
- **`free-form-geometry.md`:** rotation (G1), and polygon outlines with
  outline spacing (G2).
- **`tester-and-editor.md`:** `KeySelection`, select mode and `KeyMarks`
  (E1).

**The names here are fixed**, as in those specs. The "Rules for every
phase" section of `api-1.0.md` applies to every phase here, and so does
its PR process.

## Background

Today a cluster can be built two ways, and both fall short:
- **`DPadSensor`** is one surface with its own engine. It rolls between
  directions and gives an exact 8-way hat, but its directions are not
  keys. They have no per-layer key bindings, no hold-tap or behaviours,
  no marks, and an editor can't select one arm.
- **Keys on a `CanvasNode`** are real keys, but nothing ties them
  together. There is no shared plate. Rolling a thumb from Up to Right
  lifts one key and misses the next when the touch crosses the gap. Two
  neighbours can't be pressed with one touch, so a 4-key D-pad has no
  diagonals.

A key group fills that gap. Its members stay ordinary keys; the group
only adds geometry, a plate and touch rules.

## Goals

1. **Members are keys.** Each member has its own id, shape and binding on
   every layer, and works with behaviours, marks, select mode, focus and
   semantics like any key. A group never types anything by itself.
2. **One outline, three ways.** The group has its own plate shape, or
   takes its outline from its members, or is one shape cut into member
   slices.
3. **Touch that fits the control.** Rolling between members and pressing
   two neighbours at once are group rules, so one touch can drive a D-pad
   the way a thumb drives a real one.
4. **No second D-pad.** A clear rule says when to use a group and when to
   use `DPadSensor`, and both share one look.

## Conventions (all phases)

- **Group frame.** A group has its own frame of `width` × `height` units,
  with `x` to the right and `y` downward, as in a canvas. Member
  positions are in this frame.
- **Fitting.** The resolver scales the frame uniformly to fit the group's
  cell and centres it, so members keep their proportions whatever the
  cell's aspect ratio.
- **Angles** are degrees clockwise on screen, measured from the group's
  centre, with 0 pointing **up**. That matches `DPadSensor` sectors and
  the G1 convention.
- **Rotation.** A group placed by a `CanvasChild` turns as a whole with
  G1 rotation. Its members turn with it; their labels follow
  `isLabelUpright` of the group's `CanvasChild`.
- **One press, one release.** Every rule below keeps the invariant: each
  member `keyDown` gets exactly one release, also when the group is
  removed mid-press by a layer or keymap change.

---

## Phase K1: the node, outlines and painting

### API

- **`final class KeyGroupNode extends LayoutNode`**, the free form:

  ```dart
  const KeyGroupNode({
    required String id,
    required double width,
    required double height,
    required List<CanvasChild> members,
    KeyGroupOutline outline = const KeyGroupOutline.none(),
    KeyGroupTouch touch = KeyGroupTouch.independent,
    KeyStyle? plateStyle,
    String? semanticLabel,
  })
  ```

  - `id` names the group. It shares the namespace of key and sensor slot
    ids in the layout, and must be unique there.
  - Every `CanvasChild.child` in `members` must be a `KeySlot`. Members
    keep their own `KeyShape`. G1 rotation of a member is allowed.
  - `intrinsicUnits` is `height`. In a row or column the group takes its
    share like a `KeySlot` whose size is `width` × `height` units.
- **`KeyGroupNode.partitioned`**, one shape cut into slices:

  ```dart
  const KeyGroupNode.partitioned({
    required String id,
    required List<String> sectorIds,
    KeyShape shape = KeyShape.ellipse(),
    double startAngle = -45,
    double centerRadius = 0,
    String? centerId,
    double width = 1,
    double height = 1,
    KeyGroupTouch touch = KeyGroupTouch.roll,
    KeyStyle? plateStyle,
    String? semanticLabel,
  })
  ```

  - `shape` is the whole control, drawn in the `width` × `height` frame.
    Any shape with an outline works: `KeyShape.ellipse()` (a circle in
    a square frame), `KeyShape.polygon` (a cross, an octagon) or
    `CustomKeyShape.outline`.
  - `sectorIds` are the members, clockwise. Sector *i* starts at
    `startAngle + i × 360 / n` and sweeps `360 / n` degrees. The default
    `-45` with 4 ids gives up, right, down and left sectors centred on
    the axes.
  - Each member's shape is its **slice**: `shape` intersected with its
    wedge, minus the centre disc. The slice is inset by half the key
    spacing on every edge, as G2 outline spacing does, so neighbouring
    slices show exactly one spacing between them.
  - `centerRadius` is a fraction of the inscribed radius, from 0 to
    0.8. With `centerId` it becomes a centre member, a disc inset the
    same way. Without `centerId` the centre is a dead hole that still
    belongs to the plate.
  - `touch` defaults to `roll`; `independent` is not allowed here,
    because slices are resolved by angle.
- **`sealed class KeyGroupOutline`**, for the free form:
  - `const KeyGroupOutline.none()`: no plate. Members are still one
    group for touch, focus and selection.
  - `const KeyGroupOutline.plate(KeyShape shape, {double padding = 0})`:
    the group's own shape, drawn in its frame and grown by `padding`
    units, painted behind the members. ABXY on a round plate.
  - `const KeyGroupOutline.hull({double padding = 0.1})`: the convex hull
    of the members' outlines, grown by `padding` units, with the theme's
    corner radius.
  - `const KeyGroupOutline.union({double padding = 0.1})`: the union of
    the members' outlines, each grown by `padding` units, so the plate
    takes on the members' shape. A cross from four arm keys.

  Equality is by value.
- **`enum KeyGroupTouch { independent, roll, chord }`.** Only the
  resolution of a touch to members depends on it in K1: `independent`
  only. `roll` and `chord` arrive in K2. Until then K1 accepts the
  values, and `validate()` reports them as not supported yet, so K1 can
  merge on its own.
- **`abstract final class KeyGroups`**, presets that return a
  `KeyGroupNode`:
  - `static KeyGroupNode dPad({required String id, String up = '$id.up', String right = '$id.right', String down = '$id.down', String left = '$id.left', String? center, KeyShape shape = KeyShape.ellipse(), KeyGroupTouch touch = KeyGroupTouch.chord})`:
    a partitioned group, with `semanticLabel` 'D-pad'.
  - `static KeyGroupNode cross(...)`, the same members on a cross
    polygon.
  - `static KeyGroupNode diamond({required String id, required String top, required String right, required String bottom, required String left, KeyShape buttonShape = KeyShape.ellipse(), double buttonSize = 0.36, KeyGroupOutline outline = const KeyGroupOutline.plate(KeyShape.ellipse())})`:
    four round buttons around a centre, for ABXY.
  - `static KeyGroupNode invertedT({required String id, String up = 'up', String left = 'left', String down = 'down', String right = 'right', KeyGroupOutline outline = const KeyGroupOutline.union()})`:
    arrows in a 3 × 2 frame.

  The default member ids are written as interpolation for clarity; in
  code they are computed, since a default can't read another parameter.
  The real signatures take nullable ids and fill them in.
- **`KeyGroupGeometry`**, in the resolved layout, next to `KeyGeometry`:
  - `final String id`
  - `final Rect cell`, the group's fitted frame in body coordinates,
    before rotation
  - `final double rotation`, radians clockwise, as on `KeyGeometry`
  - `final Path? platePath`, in body coordinates, after rotation, or null
    for `none`
  - `final List<String> memberIds`, in declaration order
  - `final Offset center`, and `Offset toLocal(Offset bodyPoint)` that
    returns a point in group units
- **`ResolvedLayout.groups`** lists them. `KeyGeometry.groupId` names a
  member's group, or is null.
- **`KeyboardTheme.keyGroup`**, a `KeyGroupTheme`:
  - `plateColor`, `plateBorder` (`BorderSide`), `plateShadows`
    (`List<BoxShadow>`)
  - `sectorDividerColor`, for partitioned groups drawn as one plate
  - `defaultPadding`, used when an outline's padding is left at its
    default

  Presets get values that read well on their key colours. `lerp` and
  `copyWith` like every sub-theme. `plateStyle` on a node overrides the
  plate's colour, border and shadows only.

### Behaviour

- **Layout.** The resolver places members as a fitted canvas inside the
  group's cell. A member keeps every existing rule of a key: `hitBounds`,
  `keycap`, `anchor` and G1 rotation.
- **Validation** (`KeyboardLayout.validate`) reports:
  - a member that isn't a `KeySlot`, or a group nested in a group
  - a member outside the group's frame
  - duplicate ids, including a member id equal to the group id
  - `partitioned` with fewer than 2 sectors, `centerRadius` out of range,
    or a slice that collapses after the spacing inset
  - an outline `padding` below 0
- **Painting order:** plates first, then keys, then marks and popups. A
  plate is paint only: it never takes touches by itself, never moves a
  key, and floating regions cut it like a keycap.
- **Pressed state.** A member paints pressed like any key. A partitioned
  member's slice is the pressed surface, so the pressed arm lights up
  inside the plate.
- **Hit-testing**, for `independent`: as today, by member shapes. A touch
  on the plate but outside every member goes to the nearest member, as a
  touch between canvas keys already does. A touch outside the plate is
  not the group's.
- **Partitioned groups** resolve a touch by angle and radius in the
  group frame:
  - Inside `centerRadius`: the centre member, or nothing for a dead hole.
  - Otherwise the sector that contains the angle, also in the spacing
    gap between slices, so there are no dead strips.
  - Outside the plate: not the group's.
- **Semantics.** The group is a semantics container with its label
  (`semanticLabel`, or the preset's default). Members are buttons inside
  it, in declaration order, with their own labels.
- **Accessibility.** Plates scale with text scaling like keys, and
  nothing in a group animates beyond what keys already do.

### Exit gate

- **Resolver tests:**
  - fitting in wide, tall and square cells
  - member geometry inside a rotated group
  - `hull` and `union` paths for the inverted-T and the cross
  - slice geometry for 4 and 8 sectors, with and without a centre, on a
    circle and on a cross polygon
  - equal gaps between slices
- **Validation tests** for every rule above.
- **Hit tests:** member, plate between members, partition sector edges,
  the centre, a dead hole, outside the plate, and a rotated group.
- **Example:** a "Gamepad" page in `example/` with a diamond ABXY plate,
  a partitioned D-pad and an inverted-T, all `independent` for now
  except the D-pad, which waits for K2 and uses `KeyGroupOutline.union`.
- **New goldens:** `layered_keyboard_group_abxy.png`,
  `layered_keyboard_group_dpad.png`,
  `layered_keyboard_group_inverted_t.png`. Existing goldens don't change.

---

## Phase K2: touch rules, focus, selection and shared visuals

### Touch rules

- **`roll`.** A touch that started on a member and moves onto another
  member of the same group ends the first press and starts the second,
  without lifting:
  - The first member gets its release as a normal release, not a
    cancel, so whatever its binding does on release happens. Arrows and
    gamepad buttons, which act on press, behave like a thumb rolling on
    a real D-pad.
  - Inside a roll or chord group, members resolve by **angle** from the
    group's centre to each member's centre, with a centre member taken
    by radius, so the gaps between arms never drop the touch. A member
    whose centre lies within `centerRadius` of the group's centre is the
    centre member; there can be at most one.
  - Leaving the plate keeps the last member pressed until the touch
    lifts, as a key keeps its pointer today. Coming back in rolls again.
  - A member being held by another touch stays pressed until its last
    touch leaves. Rolling onto it doesn't press it twice.
- **`chord`.** Everything `roll` does, plus bands between neighbours:
  - Neighbours are members next to each other in angle around the
    centre. The centre member is never part of a chord.
  - A band is `chordAngle` degrees wide (a field of the node, default 30)
    and centred on the boundary between two neighbours. A touch in a band
    presses **both**, so a 4-key D-pad gives 8 directions.
  - Entering a band from one neighbour keeps it pressed and presses the
    other. Leaving the band toward one releases the other. Each member
    still gets one release per press.
  - `chordAngle` must be from 0 to half the narrowest gap between
    neighbour angles; `validate()` reports it otherwise. With two members
    of ABXY, a chord presses A and B together.
- **Gestures turned off inside roll and chord groups,** because a slide
  means "move to the next member" there:
  - the alternates popup and the slide-down gesture of members
  - the spacebar trackpad and Backspace swipe, if a member is bound to
    those actions

  Long press still repeats, and behaviours (`KeyBehavior`, hold-tap)
  still get `onPress` and `onRelease` for every press and release the
  group makes.
- **Events.** Group rules produce ordinary key events. The controller
  learns nothing new; `LayeredKeyboardEvent` gains no field.

### Focus

- The group is one `FocusTraversalGroup`. Directional focus enters it at
  the member nearest the direction it came from, then moves between
  members by direction, and leaves at the edge. Tab order inside it is
  declaration order.
- Activating a focused member presses and releases it, as for any key.

### Selection and marks

- **`KeySelection.groupId`**: the member's group, or null.
- In `KeyboardInteraction.select` a tap selects a member, as for any key.
  A long press selects the group and calls
  **`LayeredKeyboard.onGroupSelected(KeyGroupSelection)`**:
  - `final String groupId`
  - `final String layerName`
  - `final List<String> memberIds`
  - `final Rect bounds`, the plate's axis-aligned bounds in body
    coordinates

  With no `onGroupSelected`, a long press selects the member, as today.
- **`KeyMarks`** accept a group id. The mark paints on the plate, under
  the members, and uses the same `KeyMark` presets.
- **`Keymap.keyIdsWhere`** and the edit helpers of E2 need no change:
  members are keys.

### Shared visuals with `DPadSensor`

- One internal painter draws a sectored plate for both a partitioned
  group and a `DPadSensor` face, reading `KeyboardTheme.keyGroup`.
- **The rule, written in the README's "Building a keyboard" section and
  in both dartdocs:**

  | Use | When |
  |---|---|
  | `KeyGroups.dPad` | The directions are **keys**: arrows, game buttons, anything bound per layer, selected in an editor or given a behaviour |
  | `DPadSensor` | The output is **one hat value** for the emulated gamepad, with the sensor's exact 8-way composition and repeat |

- Members bound to the emulated gamepad's D-pad buttons still give a hat
  through the devices package's composition; the table says which one
  to prefer, it doesn't forbid the other.
- `DPadSensor` keeps its engine, bindings and API. Its face changes only
  in that it is drawn by the shared painter.

### Exit gate

- **Gesture tests:**
  - roll across all four arms, and from an arm into the centre
  - chord into and out of every band of a 4-key D-pad, checking the exact
    sequence of downs and ups
  - leaving the plate mid-roll and coming back
  - two touches on one member
  - a layer change and a keymap change mid-roll and mid-chord: every
    down gets exactly one up
  - a hold-tap member in a roll group
  - alternates and slide-down don't open inside roll and chord groups
- **Focus tests:** entering from each side, moving inside, leaving.
- **Selection tests:** tap selects a member, long press selects the
  group, and the fallback without `onGroupSelected`.
- **Example:** the Gamepad page switches its D-pad to `KeyGroups.dPad`
  with `chord`, and the tester example marks a group.
- **Goldens:** `layered_keyboard_group_marks.png` is new.
  `DPadSensor`'s existing goldens must not change: the shared painter
  reproduces today's face pixel for pixel with the default theme.

---

## Worked examples

### ABXY on a round plate

```dart
final layout = KeyboardLayout(
  'gamepad',
  RowNode([
    LayoutChild.flex(KeyGroups.dPad(id: 'dpad'), 3),
    LayoutChild.flex(const Gap(), 1),
    LayoutChild.flex(
      KeyGroups.diamond(
        id: 'face',
        top: 'y',
        right: 'b',
        bottom: 'a',
        left: 'x',
      ),
      3,
    ),
  ]),
);
```

Each of `y`, `b`, `a`, `x`, `dpad.up` and the other arms gets a binding
on every layer, as any key does.

### A cross D-pad formed from its arms

```dart
const arms = KeyGroupNode(
  id: 'arrows',
  width: 3,
  height: 3,
  outline: KeyGroupOutline.union(padding: 0.08),
  touch: KeyGroupTouch.chord,
  semanticLabel: 'Arrows',
  members: [
    CanvasChild(x: 1, y: 0, width: 1, height: 1, child: KeySlot('up')),
    CanvasChild(x: 2, y: 1, width: 1, height: 1, child: KeySlot('right')),
    CanvasChild(x: 1, y: 2, width: 1, height: 1, child: KeySlot('down')),
    CanvasChild(x: 0, y: 1, width: 1, height: 1, child: KeySlot('left')),
  ],
);
```

The plate takes the shape of the cross; a touch between Up and Right
presses both.

### A round hat cut into eight slices with a centre button

```dart
const hat = KeyGroupNode.partitioned(
  id: 'hat',
  startAngle: -22.5,
  centerRadius: 0.3,
  centerId: 'hat.press',
  sectorIds: [
    'hat.n', 'hat.ne', 'hat.e', 'hat.se',
    'hat.s', 'hat.sw', 'hat.w', 'hat.nw',
  ],
);
```

### A media cluster

A `plate(KeyShape.stadium())` around play/pause, previous and next, with
`independent` touch, so each button behaves like a key and the plate
only groups them visually.

---

## Out of scope

- **Sensors as members.** A group holds keys only. A touchpad next to
  buttons is two slots.
- **Nested groups.**
- **Analog output** from a group. A thumbstick stays a sensor.
- **Combos** across groups. Pressing two members with two touches is
  ordinary multi-touch; combos as a binding feature are on the roadmap
  separately.
- **Plate interaction.** A plate never takes touches of its own and has
  no binding.
