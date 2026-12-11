# ZMK Firmware — Complete Behavior/Feature Set (docs.zmk.dev, development version as of 2026)

Scope/method: Primary source is current zmk.dev documentation (site states “You're viewing the documentation for the development version of ZMK. You may want the latest release v0.3.”) [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors); [Behavior Configuration](https://zmk.dev/docs/config/behaviors). “Development/main” semantics below may differ from pinned v0.3 release where flagged. Binding notation `&name params…` is devicetree/keymap syntax.

## 1. Keymap structure and layer resolution

### Takeaway
A keymap is an ordered stack of layers, each a fixed-length list of bindings by key position (plus an optional list by sensor). Layer 0 is always on; among active layers the highest-numbered wins regardless of activation order, subject to `&trans` fall-through.

### Cited Findings
- Behaviors can be bound to a key position, a sensor (encoder), or a combo/layer, and can be recursively invoked by other behaviors (e.g. macros) — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors); [Keymaps](https://zmk.dev/docs/keymaps).
- Each layer node must have `bindings` (one behavior binding per key position), optionally `sensor-bindings` (one per sensor; currently encoders) and optionally `display-name` (used by ZMK Studio/display) — [Keymaps](https://zmk.dev/docs/keymaps).
- Layers are numbered 0..n in definition order; layer 0 (default/base) “is always enabled”; on press/release “the highest-valued currently active layer is used”; priority is by definition order only, not activation order; a behavior may consume the event or pass it to the next-highest active layer — [Keymaps](https://zmk.dev/docs/keymaps).
- Stock/default keymap ships with each board/shield; user setup copies it to the user config repo for customization — [Keymaps](https://zmk.dev/docs/keymaps).
- A binding may include up to two extra parameters (e.g. `&kp A`, `&mt LSHIFT D`) — [Keymaps](https://zmk.dev/docs/keymaps).
- Practical corollary given by docs: for multiple base layouts via toggle (QWERTY/Colemak), make them layers 0 and 1 so momentary layers on top work over both — [Keymaps](https://zmk.dev/docs/keymaps).
- Runtime remapping exists: keymaps “can then be updated dynamically/at runtime using the ZMK Studio feature” over USB or BLE — [Keymaps](https://zmk.dev/docs/keymaps). Unlocking is via `&studio_unlock` — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).

### Inferences
- A virtual-keyboard port needs: ordered layer list, per-position binding list of equal length per layer, resolution = max active layer index ≠ transparent, press captured to the position+layer resolved at press time is the natural model (ZMK docs state behavior receives the event; capture-on-press semantics are not spelled out — see Gaps).

### Gaps
- Docs fetched do not explicitly state whether a held key’s binding is re-resolved if layers change mid-press, nor the exact “consume vs pass” list beyond `&trans`/`&none`; unverified here — do not assume.
- No “global vs local keymap” terminology found in keymap docs; only stock (board default) vs user keymap — [Keymaps](https://zmk.dev/docs/keymaps).

## 2. Basic key press, modifiers-as-functions, `&trans`, `&none`, `&kt`

### Takeaway
`&kp` is press=`keycode down`, release=`keycode up`, across keyboard/keypad/editing/media/app/power usage pages; modifier functions `LS(x)` etc. attach modifiers to one keycode; `&trans` falls through, `&none` swallows; `&kt` toggles a keycode.

### Cited Findings
- `&kp KEYCODE` (1 param): “sends standard keycodes on press/release”; categories DB: Keyboard, Modifiers, Keypad, Editing, Media, Applications, Input Assist, Power & Lock; raw HID usages encodable via `dt-bindings/zmk/keys.h` — [Key Press](https://zmk.dev/docs/keymaps/behaviors/key-press).
- Modifier functions `XX(code)`: `&kp LS(A)` = LSHIFT+A; nestable `&kp LC(RA(B))`; applicable to modifier codes `&kp LS(LALT)`; sided prefixes `LS LC LA LG RS RC RA RG`; some defines already include one (`DOLLAR` = `LS(NUMBER_4)`) — [Modifiers](https://zmk.dev/docs/keymaps/modifiers).
- Rollover rule for modifier functions: “Modified keys can safely be rolled-over. Modifier functions are released when another key is pressed” — press `LS(A)`, press `B`, release both ⇒ output `Ab` — [Modifiers](https://zmk.dev/docs/keymaps/modifiers).
- `&trans` (0 params): “simply ignores key position presses/releases, so they will be passed down to the next active layer” — [Miscellaneous](https://zmk.dev/docs/keymaps/behaviors/misc).
- `&none` (0 params): “simply swallows and stops”, **not** passed down — [Miscellaneous](https://zmk.dev/docs/keymaps/behaviors/misc); same table summary — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).
- `&kt KEYCODE` (1 param): toggles press; if not pressed, presses and holds until `&kt` pressed again or released “in some other way”; if pressed, releases it. Uses: shift-lock, holding ALT for window switching — [Key Toggle](https://zmk.dev/docs/keymaps/behaviors/key-toggle).
- `&kt` with modified key e.g. `LA(A)`: toggles based on base keycode `A`; “modifiers are ignored when determining whether or not the key is currently pressed” — [Key Toggle](https://zmk.dev/docs/keymaps/behaviors/key-toggle).
- Custom `&kt` variants via `toggle-mode = "on"|"off"|"flip"` (default `flip`): on-only/off-only behaviors — [Key Toggle](https://zmk.dev/docs/keymaps/behaviors/key-toggle); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).

### Inferences
- For a virtual keyboard, modifier-function keys need “attach-modifier-until-next-press” semantics on release/rollover, distinct from a physically held modifier.

### Gaps
- Exact release-ordering when the same keycode is sent by two held keys is not specified on these pages (a 2023 changelog item addressed pre-releasing already-pressed keys for fast typing, but that is release-history, not current-page semantics) — [ZMK State Of The Firmware #6](https://zmk.dev/blog/2023/10/05/zmk-sotf-6).

## 3. Layer behaviors: `&mo`, `&tog`, `&to`, `&sl`, layer locking

### Takeaway
`&mo` = on at press, off at release; `&tog` = flip (or on/off-only custom variants); `&to` = enable one, disable all except default; `&sl` = sticky one-shot layer. `&to`/`&tog` switching a layer on *locks* it against non-`&to`/`&tog` deactivation.

### Cited Findings
- Multiple layers may be active simultaneously; activating one does not deactivate higher layers — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers).
- `&mo LAYER` (1 param): “Immediately upon activation … layer is enabled, and immediately upon release … disabled” — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers).
- `&to LAYER` (1 param): “enables a layer and disables *all* other layers *except* the default layer” — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers).
- `&tog LAYER` (1 param): “enables a layer if it is currently disabled, or disables it if enabled” — action on press (release has no stated effect) — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers); overview — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).
- Custom toggle variants: `toggle-mode = "on"|"off"` on a `zmk,behavior-layer-toggle` node redefining/adding e.g. `&tog_on` — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers); config default `flip`, `#binding-cells=<1>`, `locking` bool default false for custom nodes — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- Layer locking: “When the behaviors `&to` and `&tog` toggle a layer on, they will ‘lock’ the layer in the active state. This prevents the layer from being deactivated by any behavior which is not a `&to` or a `&tog`.” Example: `&mo 1` held, tap `&tog 1` ⇒ layer stays after `&mo` release; tap `&tog 1` again to deactivate — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers).
- Locking is opt-in for custom behaviors via `locking;` property (config tables list `locking` for momentary/toggle/to-layer compatibles, default false) — [Behavior Configuration](https://zmk.dev/docs/config/behaviors); [Layers](https://zmk.dev/docs/keymaps/behaviors/layers).
- `&sl LAYER` (1 param): “Activates a layer until another key is pressed, then deactivates it”; default timeout 1s (`release-after-ms`) — [Sticky Layer](https://zmk.dev/docs/keymaps/behaviors/sticky-layer); overview — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).
- `&sl` differs from `&sk`: sticky layers are configured `quick-release` (released immediately when another key is *pressed*), enabling combos like tap `&sl 1`, tap `&sk LSHIFT` on layer 1, tap `&kp A` on base ⇒ Shift+A — [Sticky Layer](https://zmk.dev/docs/keymaps/behaviors/sticky-layer).
- Layer numbers are commonly named with C `#define`s (e.g. `#define LOWER 1`) — [Layers](https://zmk.dev/docs/keymaps/behaviors/layers).

### Inferences
- `&to` is the only built-in “exclusive base-layer switch”; `&tog`+locking emulates persistent layer state that `&mo` cannot cancel.

### Gaps
- Whether `&tog`/`&to` act on press only vs release is implied (toggle) but not stated in one sentence on the layers page; flagged as press-action inference, not quoted fact.
- Interaction of locking with `&sl` timeout expiry & conditional layers is not specified on fetched pages.

## 4. Hold-tap core: `&mt`, `&lt`, custom hold-tap composition

### Takeaway
Hold-tap is a user-composable pair (hold-behavior, tap-behavior) with two params forwarded 1→hold, 2→tap. Predefined `&mt` = `&kp/&kp`, hold-preferred, 200ms; `&lt` = `&mo/&kp`, tap-preferred, 200ms.

### Cited Findings
- Definition: hold behavior + tap behavior; config options govern interrupts and hold duration — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `&mt MOD KEY` (2 params): hold first keycode (usually modifier), tap second; “hold … for longer than 200ms or press any other key while it is held” ⇒ hold; “tap (release before 200ms)” ⇒ tap; default flavor `hold-preferred` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `&lt LAYER KEY` (2 params, order layer then keycode): enables layer when held, keycode when tapped; default flavor `tap-preferred` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- Both defaults: `tapping-term-ms=<200>`, `#binding-cells=<2>`; `&mt` bindings `<&kp>,<&kp>`, `&lt` bindings `<&mo>,<&kp>` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- Custom hold-taps may invoke most behavior types for hold/tap; the two keymap params are forwarded (1st→hold behavior’s 1st param, 2nd→tap behavior’s 1st param); zero-param behaviors need a dummy `0` at use site (e.g. `&caps CAPS 0` for hold=`&kp CAPS`, tap=`&caps_word`) — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- Behaviors needing >1 param (e.g. `&bt`, `&rgb_ug`) cannot be used directly in hold-tap due to devicetree format; workaround = wrap in a macro — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- Defaults/config (devicetree `zmk,behavior-hold-tap`): `flavor` default `"hold-preferred"`, `quick-tap-ms` default `-1` (disabled), `require-prior-idle-ms` default `-1`, `retro-tap` false, `hold-while-undecided` false, `hold-while-undecided-linger` false, `hold-trigger-on-release` false; Kconfig caps: `CONFIG_ZMK_BEHAVIOR_HOLD_TAP_MAX_HELD=10`, `MAX_CAPTURED_EVENTS=40` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- General rule: “When the hold-tap key is released and the hold behavior has not been triggered, the tap behavior will trigger” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).

### Inferences
- `&mt`/`&lt` are not special engines; they are presets of one engine. A port should implement one hold-tap engine + presets.

### Gaps
- Precise fate/ordering of an interrupting key pressed *before* resolution under `tap-preferred` (held-and-replayed vs passed through immediately) is not described on the hold-tap page; only the decision rule is documented.

## 5. Hold-tap flavors — decision rules with concrete timelines

### Takeaway
Flavor = what an “interrupt” (other key pressed while hold-tap undecided) does. `hold-preferred`: interrupt press ⇒ hold. `balanced`: interrupt press+release ⇒ hold. `tap-preferred`: interrupt irrelevant, time only. `tap-unless-interrupted`: hold *only* on interrupt-press before term; everything else (incl. long lone hold) taps.

### Cited Findings
- `hold-preferred`: “triggers the hold behavior when the `tapping-term-ms` has expired **or another key is pressed**” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap); QMK analogue `HOLD_ON_OTHER_KEY_PRESS` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `balanced`: “triggers the hold behavior when the `tapping-term-ms` has expired or another key is pressed *and* released while the hold-tap is held” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap); QMK analogue `PERMISSIVE_HOLD` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap). Docs’ use-case: matches “hold shift, tap a key, release shift” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `tap-preferred`: “triggers the hold behavior when the `tapping-term-ms` has expired. Pressing another key within `tapping-term-ms` does not affect the decision” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap); QMK default — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `tap-unless-interrupted`: “triggers a hold behavior **only** when another key is pressed before `tapping-term-ms` has expired. It triggers the tap behavior in all other situations. Note that this flavor *inverts* the decision logic with respect to the tapping term.” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- Full allowed flavor strings: `"hold-preferred" | "balanced" | "tap-preferred" | "tap-unless-interrupted"` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).

### Inferences (instantiating the cited rules; `&mt LCTRL A`, term=200ms)
- Hold-preferred: press `&mt`, press `B` at 100ms ⇒ Ctrl fires at 100ms (then B with Ctrl). Release `&mt` at 150ms with no interrupt ⇒ tap `A`.
- Balanced: press `&mt`, press+release `B` at 100–150ms ⇒ Ctrl fires (at that resolution). Press `&mt`, press `B` and keep holding both past 200ms ⇒ hold by term expiry. Release `&mt` at 150ms after merely *pressing* (not releasing) `B` ⇒ not balanced-hold — tap path per “pressed and released” wording.
- Tap-preferred (`&lt` default): press `&lt`, press `B` at 100ms, release `&lt` at 150ms ⇒ tap keycode. Hold `&lt` alone ≥200ms ⇒ layer on.
- Tap-unless-interrupted: press `&mt` alone and hold 500ms ⇒ tap keycode is held down (tap behavior in “all other situations”) — this is the documented inversion; press `&mt` + press `B` within 200ms ⇒ hold (Ctrl) fires.

### Gaps
- Whether balanced-hold fires exactly at the interrupting key’s *release* instant (vs its press, deferred) is strongly implied but not timed explicitly; treat release-triggered resolution as inference.
- `tap-unless-interrupted` + `quick-tap`/`retro-tap` interplay not documented on fetched pages.

## 6. Hold-tap timing/extra options

### Takeaway
Besides flavor+term: `quick-tap-ms` (re-press quickly ⇒ always tap), `require-prior-idle-ms` (recent non-mod key ⇒ immediate tap), `retro-tap` (hold only materialises on interrupt; lone release taps), `hold-while-undecided(+linger)`, and positional `hold-trigger-key-positions(+on-release)`.

### Cited Findings
- `tapping-term-ms`: “how long a key must be pressed to trigger the ‘hold’ behavior, alongside other factors”; default 200ms — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `quick-tap-ms`: “If you press a tapped hold-tap again within `quick-tap-ms` milliseconds **of the first press**, it will always trigger the tap behavior” (tap-then-hold-to-repeat, e.g. Backspace); disabled by default — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap). ZMK measures press→press, unlike QMK release→press `QUICK_TAP_TERM`, so use a larger value than QMK habit — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap); config default `-1` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `require-prior-idle-ms`: if hold-tap pressed within that window of another non-modifier *key* (not behavior), it “will always resolve in a tap”, effectively disabling hold while typing fast and removing delay (immediate tap resolution); example 125ms — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap); config description/default `-1` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `retro-tap`: “tap behavior is triggered when releasing the hold-tap key if no other key was pressed in the meantime. The hold key does not activate until another key is pressed, meaning that it cannot be used for mouse events like Shift Click”; example `&mt LEFT_SHIFT A` released alone ⇒ `a` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap); default false — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `hold-while-undecided`: hold behavior “immediately be held on hold-tap press, and will release before the behavior is sent in the event the hold-tap resolves into a tap” (useful for modifiers with mouse) — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap). Combo interaction: if the position is also in combos, hold-while-undecided “isn't immediate with key-down, but waits until all those combo timeouts have expired” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `hold-while-undecided-linger`: hold continues “until *after* the tap behavior is released” to avoid double-tap when tap activates same modifier (example hold=`&kp LGUI`, tap=`&sk LGUI` ⇒ host sees LGUI continuously) — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- Positional: setting `hold-trigger-key-positions` enables it; pressing any key **not** listed before term expiry ⇒ tap; otherwise unchanged. Intended for home-row mods (list = opposite-hand positions ⇒ cross-hand combos hold, same-hand rolls tap) — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap). Positions are 0-based in keymap order — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- `hold-trigger-on-release`: if set, the not-listed key produces tap when *released* (not pressed) before term expiry; docs recommend pairing with positional for home-row mods “so that modifiers on the same hand can be combined” — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).
- No `lazy` property exists for hold-tap in current config table (lazy belongs to sticky keys, §8); full hold-tap property list is exactly: `#binding-cells, bindings, flavor, tapping-term-ms, quick-tap-ms, require-prior-idle-ms, retro-tap, hold-while-undecided, hold-while-undecided-linger, hold-trigger-key-positions, hold-trigger-on-release` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).

### Inferences
- Home-row-mods recipe implied by docs: balanced or hold-preferred + `require-prior-idle-ms` (~125ms example) ± positional triggers ± `hold-trigger-on-release` — [Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap).

### Gaps
- Combinations precedence (e.g. quick-tap vs require-prior-idle vs positional) not specified; each forces tap, so conflicts are mostly benign but ordering vs `hold-while-undecided` is undocumented.
- `lazy` for hold-tap: no evidence in current docs — treat as **absent**, not a parameter to port.

## 7. Combos

### Takeaway
Combos are position-set chords processed *before* the normal keymap: all positions pressed within `timeout-ms` (default 50) fires one arbitrary behavior; optional layer scoping, `slow-release`, `require-prior-idle-ms`. No upstream long-press combo feature found.

### Cited Findings
- “Combo keys … combine multiple keypresses to output a different key” (e.g. Q+W ⇒ ESC); configured in a separate `combos { compatible="zmk,combos"; combo_esc{ timeout-ms=<50>; key-positions=<0 1>; bindings=<&kp ESC>; }; }` node, “processed before the normal keymap” — [Combos](https://zmk.dev/docs/keymaps/combos).
- All `key-positions` must be pressed within `timeout-ms` ms to trigger; positions are 0-based in keymap order — [Combos](https://zmk.dev/docs/keymaps/combos).
- `layers=<0 1…>` optionally limits to specific layers; omitted ⇒ global scope — [Combos](https://zmk.dev/docs/keymaps/combos); config table confirms omission = all layers — [Combo Configuration](https://zmk.dev/docs/config/combos).
- `slow-release`: combo binding released when **all** combo keys released; default releases as soon as **any** combo key released — [Combos](https://zmk.dev/docs/keymaps/combos); config default false — [Combo Configuration](https://zmk.dev/docs/config/combos).
- `require-prior-idle-ms` (advanced, like hold-tap): if any non-modifier key pressed within window before a combo key, combo will not trigger — [Combos](https://zmk.dev/docs/keymaps/combos); config default `-1` disabled, wording “the key will not be considered for the combo” — [Combo Configuration](https://zmk.dev/docs/config/combos).
- Config defaults: `timeout-ms` default 50; `CONFIG_ZMK_COMBO_MAX_PRESSED_COMBOS` default 4 simultaneous active combos — [Combo Configuration](https://zmk.dev/docs/config/combos).
- Overlapping: partially overlapping (`0 1` & `0 2`) and fully overlapping (`0 1` & `0 1 2`) supported; bindings are not limited to `&kp` — any behavior (`&mo`, `&bt`, `&mt`, `&lt`, …) — [Combos](https://zmk.dev/docs/keymaps/combos).
- Split-source rule: source-specific behaviors (e.g. reset) invoked via combo always trigger on the central side — [Combos](https://zmk.dev/docs/keymaps/combos).

### Inferences
- Combo timeout expiry with a subset pressed ⇒ those keys fall through as normal keys (implied by “must all be pressed within timeout” + capture-before-keymap model; the docs phrase it as trigger condition, not an explicit fallback sentence).

### Gaps
- **Long-press combos: not found** in current combos/config pages — no long-press timeout/trigger property exists there; tutorials using “long press” mean hold-tap keys, not combos. Flagged unverifiable/absent upstream as of docs fetched — [Combos](https://zmk.dev/docs/keymaps/combos); [Combo Configuration](https://zmk.dev/docs/config/combos).
- Exact behavior when a longer combo supersedes a shorter one already fired mid-timeout (ordering guarantee) is not specified beyond “fully overlapping supported”.

## 8. Sticky key/layer, tap-dance, caps word, key repeat

### Takeaway
`&sk`/`&sl` share one engine (`zmk,behavior-sticky-key`): hold target until next key (press-release configurable), 1000ms timeout, `quick-release`, `lazy`, `ignore-modifiers`. Tap-dance picks `bindings[count-1]` after `tapping-term-ms` (200) or immediately on interrupt/max-count. `&caps_word` shift-transforms only A–Z until a non-continue key. `&key_repeat` re-sends last keycode (modifier-inclusive tracking configurable by usage page).

### Cited Findings — sticky
- `&sk KEYCODE` (1 param, any `&kp` code incl. modified `&sk LG(LS(LA(LCTRL)))`): “stays pressed until another key is pressed” (summary; config section clarifies release timing below) — [Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key); overview “stays pressed until another key is pressed, then is released” — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).
- `release-after-ms`: default sticky stays 1s if no other key — [Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key); config default 1000 — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `quick-release` (default false): normally sticky “active until the next key is **released**” (can capitalise 2+ fast-typed letters); quick-release deactivates on next key **press** — [Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key).
- `lazy` (default false): activate sticky “right *before* the other key is pressed” instead of on sticky-press; avoids host seeing e.g. lone `&sk LGUI` menu trigger; lazy tap does **not** trigger release of other sticky keys/layers (workarounds: wrap in macro press, `&mo`, or tap `K_CANCEL`) — [Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `ignore-modifiers` (default **true**): pressing a modifier beforehand doesn’t cancel sticky; modifiers combine (callum-style rolling); needed for multi-mod `&sk LS(LALT)`; disable ⇒ chain only after release — [Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key).
- Combining: tap `&sk LCTRL`, `&sk LSHIFT`, `&kp A` ⇒ Ctrl+Shift+A — [Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key). Custom instances via `zmk,behavior-sticky-key` with own props; forwards its 1 param to `bindings` behavior; `CONFIG_ZMK_BEHAVIOR_STICKY_KEY_MAX_HELD=10` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `&sl` uses same engine with quick-release preset (see §3) — [Sticky Layer](https://zmk.dev/docs/keymaps/behaviors/sticky-layer); both `&sk`/`&sl` listed under sticky-key config nodes — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).

### Cited Findings — tap-dance
- User-defined only: each tap-dance needs its own `zmk,behavior-tap-dance` node (`#binding-cells=<0>`); `bindings` list index = tap count (`bindings[0]`=1 tap…); any behaviors allowed incl. hold-tap/sticky — [Tap-Dance](https://zmk.dev/docs/keymaps/behaviors/tap-dance).
- `tapping-term-ms` default 200: max time after last tap before selection — [Tap-Dance](https://zmk.dev/docs/keymaps/behaviors/tap-dance); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- “designed to resolve immediately when interrupted by another keypress … activate according to current counter **before** the interrupting keybind is registered” — [Tap-Dance](https://zmk.dev/docs/keymaps/behaviors/tap-dance).
- Reaching max count (`len(bindings)`) immediately invokes last binding without waiting term expiry — [Tap-Dance](https://zmk.dev/docs/keymaps/behaviors/tap-dance).
- Release nuance: alphanumeric `&kp` result “will release as soon as an interrupting key press occurs”, but a modifier result (e.g. `LSHIFT` as 1st) remains pressed until tap-dance key released (following letters capitalised while held) — [Tap-Dance](https://zmk.dev/docs/keymaps/behaviors/tap-dance). `CONFIG_ZMK_BEHAVIOR_TAP_DANCE_MAX_HELD=10` — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).

### Cited Findings — caps word
- `&caps_word` (0 params): like caps lock but “automatically deactivates when any key not in a continue list is pressed, or if the caps word key is pressed again”; modifiers applied **only to alphabetic A–Z** — [Caps Word](https://zmk.dev/docs/keymaps/behaviors/caps-word); overview same — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).
- `continue-list` default `<UNDERSCORE BACKSPACE DELETE>`; alphanumeric A–Z/0–9 always treated as included; any other non-modifier keycode turns it off — [Caps Word](https://zmk.dev/docs/keymaps/behaviors/caps-word); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `mods` default `<MOD_LSFT>`; overridable bitfield e.g. `<(MOD_LSFT|MOD_LALT)>` — [Caps Word](https://zmk.dev/docs/keymaps/behaviors/caps-word); config table — [Behavior Configuration](https://zmk.dev/docs/config/behaviors). Multiple distinct caps-word instances allowed — [Caps Word](https://zmk.dev/docs/keymaps/behaviors/caps-word).

### Cited Findings — key repeat
- `&key_repeat` (0 params; prompt’s `&key-repeat` does not exist): “when triggered will send whatever keycode was last sent/triggered” — [Key Repeat](https://zmk.dev/docs/keymaps/behaviors/key-repeat).
- Tracking `usage-pages` default `<HID_USAGE_KEY>` only (Consumer ignored); can add `HID_USAGE_CONSUMER` — [Key Repeat](https://zmk.dev/docs/keymaps/behaviors/key-repeat); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).

### Inferences
- Sticky-layer = sticky-key(engine) with quick-release preset; caps-word is a modifier-injecting state machine over subsequent `&kp` alphabetic events, not a text transform.
- Key-repeat includes “any modifiers applied to that key press” per its origin changelog — [ZMK State Of The Firmware #5](https://zmk.dev/blog/2022/04/10/zmk-sotf-5) (secondary to current page, which only says last keycode).

### Gaps
- `&key_repeat` press vs tap duration & release pairing on its own page: unspecified.
- Whether caps-word counts a *modifier* keycode as continue by “non-modifier” wording — docs say “Any other non-modifier keycode sent will turn off” implying modifiers don’t deactivate — [Caps Word](https://zmk.dev/docs/keymaps/behaviors/caps-word); inferred, not exampled.

## 9. Mod-morph (`&gresc`)

### Takeaway
A context-sensitive 2-way behavior chosen by currently-held modifiers at press: normal binding vs morphed binding; morphed side strips the triggering mods unless in `keep-mods`; any-of mods triggers (nest for AND-logic).

### Cited Findings
- `&gresc` (0 params): ESC alone, GRAVE `` ` `` if Shift/GUI held — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors); definition `bindings=<&kp ESC>,<&kp GRAVE>`, `mods=<(MOD_LGUI|MOD_LSFT|MOD_RGUI|MOD_RSFT)>` — [Mod-Morph](https://zmk.dev/docs/keymaps/behaviors/mod-morph).
- Custom: `zmk,behavior-mod-morph`, `#binding-cells=<0>`, `bindings` = [normal, morphed], `mods` bitfield over `MOD_LSFT/RSFT/LCTL/RCTL/LALT/RALT/LGUI/RGUI` — [Mod-Morph](https://zmk.dev/docs/keymaps/behaviors/mod-morph); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `keep-mods`: triggering mods are **not** sent with morphed keycode unless listed in `keep-mods` (default 0); example `keep-mods=<(MOD_RSFT)>` ⇒ LS+Backspace→Delete but RS+Backspace→RS+Delete — [Mod-Morph](https://zmk.dev/docs/keymaps/behaviors/mod-morph).
- Any-of semantics: “Any modifier used in `mods` will activate … isn't possible to require multiple … together”; nesting morphs in each other’s bindings achieves layered logic (Shift⇒B, Shift+Ctrl⇒C example) — [Mod-Morph](https://zmk.dev/docs/keymaps/behaviors/mod-morph).

### Gaps
- Decision moment (press instant vs evaluated on each event) implied press-time; docs say “during the key press” — [Mod-Morph](https://zmk.dev/docs/keymaps/behaviors/mod-morph); no mid-hold morph-switching described.

## 10. Mouse emulation: `&mkp`, `&mmv`, `&msc`, two-axis engine, input processors

### Takeaway
Mouse keys need `CONFIG_ZMK_POINTING=y`. `&mkp` = 5-button bitmask press/release. `&mmv`/`&msc` are presets of one two-axis engine: while held, repeatedly emits X/Y (or wheel) events every `trigger-period-ms` (16) accelerating to max velocity over `time-to-max-speed-ms` (300 preset) with exponent (move=1, scroll=0). Scaling/temporary layers happen in separate *input processors*, not in `&mmv` itself.

### Cited Findings
- Enablement: `CONFIG_ZMK_POINTING=y`; enabling mouse changes HID descriptor, needs BLE refresh — [Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation).
- `&mkp` (1 param `uint8`, bits 0–4): `MB1/LCLK`, `MB2/RCLK`, `MB3/MCLK`, `MB4`, `MB5` (typically back/forward) — [Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation).
- `&mmv` (1 param `uint32`, 16 bits/axis max velocity): `MOVE_UP/DOWN/LEFT/RIGHT`; custom signed `MOVE_X(100)`/`MOVE_Y(-100)` (positive = right/down); default max from `ZMK_POINTING_DEFAULT_MOVE_VAL` default 600 — [Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation).
- `&msc` (1 param `uint32`, 16 bits/axis velocity): `SCRL_UP/DOWN/LEFT/RIGHT`; custom values via `MOVE_X(5)`/`MOVE_Y(-5)` (positive = right or up per docs); default from `ZMK_POINTING_DEFAULT_SCRL_VAL` default 10; with smooth scrolling use `MOVE_*`-scale values instead — [Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation). (Docs’ reuse of `MOVE_X/Y` names for scroll is as-written; flagged, not guessed.)
- Two-axis engine (`zmk,behavior-input-two-axis`, `#binding-cells=<1>`): `x-input-code`, `y-input-code`, `trigger-period-ms` default 16, `delay-ms` default 0, `time-to-max-speed-ms` default 0, `acceleration-exponent` default 1 (`0`=uniform speed, `1`=uniform acceleration, `2`=linear acceleration) — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- Presets: `&mmv` → `INPUT_REL_X/Y`, `time-to-max-speed-ms=<300>`, `acceleration-exponent=<1>`; `&msc` → `INPUT_REL_HWHEEL/WHEEL`, `<300>`, `<0>` — [Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation).
- Processors attach via listener nodes: `&mkp_input_listener`/`&mmv_input_listener`/`&msc_input_listener` with `input-processors=<…>` e.g. `<&zip_temp_layer 2 2000>` — [Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation).
- Input processors overview: scale XY (`&zip_xy_scaler`, `&zip_x_scaler`, `&zip_y_scaler`), scale scroll (`&zip_scroll_scaler`, multiplier+divisor), transform/invert/swap (`&zip_xy_transform`, `&zip_scroll_transform`), XY→scroll mapper (`&zip_xy_to_scroll_mapper`), swap mapper, temporary layer (`&zip_temp_layer`), mouse-button behaviors (`&zip_button_behaviors`); include via `#include <input/processors.dtsi>` — [Input Processors](https://zmk.dev/docs/keymaps/input-processors).
- Pointing config: `CONFIG_ZMK_POINTING_SMOOTH_SCROLLING` (HID Resolution Multipliers) default off — [Pointing Configuration](https://zmk.dev/docs/config/pointing).
- `&zip_temp_layer LAYER TIMEOUTMS` = “Enable a certain layer temporarily until no events are received” — [Input Processors](https://zmk.dev/docs/keymaps/input-processors); this is the auto-mouse-layer mechanism (pointer activity holds layer, expires after timeout).

### Inferences
- No `&mxy` binding exists in current docs; diagonal movement is one `&mmv` param packing X+Y velocities in one uint32, and scroll+move simultaneously would be two keys/behaviors. Prompt’s `&mxy` treated as absent/legacy name, unverified.
- “Scaling/acceleration params” for a port split into: (a) two-axis velocity/accel/period/delay, (b) processor scaler multiplier/divisor — different layers of ZMK’s design.

### Gaps
- Exact velocity→event-size curve for exponent 1 vs 2 beyond labels (“uniform acceleration”/“linear acceleration”) is not formula-documented on fetched pages.
- `&zip_temp_layer` full option list (`require-prior-idle-ms`, `excluded-positions`) seen only via search snippet of its temp-layer page; not fetched in full — treat those two options as reported-but-unverified here — [Temporary Layer Input Processor](https://zmk.dev/docs/keymaps/input-processors/temp-layer).

## 11. Macros

### Takeaway
Macros are named, composable behavior sequences with per-step press/tap/release mode, global `wait-ms`/`tap-ms` (defaults 15/30) adjustable mid-sequence, optional pause-until-release, and up to 2 forwarded parameters. There is no `&macro-one-shot` in current docs.

### Cited Findings
- Definition: `compatible="zmk,behavior-macro"`, `#binding-cells=<0>` (0-param), `bindings=<…behavior invocations…>`; node label becomes binding name e.g. `&zed_em_kay` — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros).
- Modes (switchable anywhere in list): `&macro_tap` (default: press then release each), `&macro_press` (press only), `&macro_release` (release only) — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros); config table same — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- `&macro_pause_for_release`: pause until macro key itself released, then resume remaining bindings (canonical `&lm`-style layer+modifier macro) — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros).
- `wait-ms` (between behaviors) default `CONFIG_ZMK_MACRO_DEFAULT_WAIT_MS`=15; `tap-ms` (press→release of tapped behavior) default `CONFIG_ZMK_MACRO_DEFAULT_TAP_MS`=30; mid-list overrides `&macro_wait_time T` / `&macro_tap_time T` — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- Limits: internal queue default 64 events (`CONFIG_ZMK_BEHAVIORS_QUEUE_SIZE`; tap=2 events, press/release=1) ⇒ ~32 taps default; devicetree `bindings` max 256 entries — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros).
- Parameterized: `zmk,behavior-macro-one-param` (`<1>`) / `-two-param` (`<2>`; max 2); forward controls are one-shot to next non-control behavior: `&macro_param_1to1`, `1to2`, `2to1`, `2to2`; placeholder param in definition (any value, conventionally `MACRO_PLACEHOLDER`=0) is replaced at trigger — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- Any behaviors composable (examples `<&to 1>, <&bl BL_ON>, <&kp Z …>`); single modified keycode better via `&kp LC(…)` than macro — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros).
- Patterns documented: layer+modifier (`wait/tap=0`, press `&mo`+mod, pause, release both), layer+underglow color on press/release, keycode sequences (recommend ≥30–40ms wait/tap to avoid BLE HID grouping reorder), Windows Alt-code unicode (`&macro_press &kp LALT` … numpad digits … `&macro_release`) — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros).
- Convenience C macro `ZMK_MACRO(name, props…)` for 0-param macros — [Macros](https://zmk.dev/docs/keymaps/behaviors/macros).

### Inferences
- “One-shot macro” functionality = `&macro_tap` sequence (full press+release) or sticky-key composition, not a distinct control; prompt’s `&macro-one-shot` appears to be a misremembered/QMK-flavored name — no such binding on macro/config pages fetched.

### Gaps
- Whether macro continues independent of originating key release when no `&macro_pause_for_release` present (fire-and-forget) is implied by queue model but not stated as a sentence; flagged inference.
- Macro + hold-tap interruption interplay undocumented on fetched pages.

## 12. Conditional layers

### Takeaway
Declarative layer-combos: `then-layer` active **iff** all `if-layers` active; cascades allowed; a `then-layer` is owned by this feature (other activations are overridden).

### Cited Findings
- `conditional_layers { compatible="zmk,conditional-layers"; tri_layer { if-layers=<1 2>; then-layer=<3>; }; }` — layer 3 iff 1∧2 active; generalises tri-layer — [Conditional Layers](https://zmk.dev/docs/keymaps/conditional-layers).
- `then-layer` should generally outnumber `if-layers` (higher processed first) — [Conditional Layers](https://zmk.dev/docs/keymaps/conditional-layers).
- Chaining: activating a `then-layer` can satisfy another rule’s `if-layers`, “possibly repeatedly” — [Conditional Layers](https://zmk.dev/docs/keymaps/conditional-layers).
- Ownership warning: as a `then-layer`, status “entirely controlled” by feature; even `&mo` activation is “immediately deactivated if conditions not met”; avoid regular layer behaviors for then-targets — [Conditional Layers](https://zmk.dev/docs/keymaps/conditional-layers).

### Gaps
- Precedence if two rules share a `then-layer` with conflicting conditions: undocumented on fetched page.

## 13. Sensors / encoders

### Takeaway
Rotation is a per-layer `sensor-bindings` list (one entry per sensor). Simple: `&inc_dec_kp CW CCW`. General: user-defined sensor-rotate behaviors tap a behavior per direction (`tap-ms` default 5); push-button is an ordinary matrix key.

### Cited Findings
- Push button: assign like any key at its matrix position; rotation separate via `sensor-bindings=<BINDING CW_KEY CCW_KEY>`; multiple encoders = consecutive entries (Kyria example two `&inc_dec_kp`) — [Encoders](https://zmk.dev/docs/features/encoders).
- `&inc_dec_kp` still documented there as the key-press option — [Encoders](https://zmk.dev/docs/features/encoders) — but absent from current behaviors overview table (only custom Sensor Rotation listed) — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors); treat as legacy/simple alias of variable sensor-rotate.
- Fixed sensor-rotate (`zmk,behavior-sensor-rotate`, `#sensor-binding-cells=<0>`): `bindings` include full params; CW⇒bindings[0], CCW⇒bindings[1] (example RGB brightness) — [Sensor Rotation](https://zmk.dev/docs/keymaps/behaviors/sensor-rotate); [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- Variable sensor-rotate (`-var`, `<2>`): bindings exclude params; CW⇒bindings[0] with param1, CCW⇒bindings[1] with param2 (example `&rot_kp PG_UP PG_DN` with `bindings=<&kp>,<&kp>`) — [Sensor Rotation](https://zmk.dev/docs/keymaps/behaviors/sensor-rotate).
- `tap-ms` default 5 for sensor-rotate behaviors — [Behavior Configuration](https://zmk.dev/docs/config/behaviors).
- History: arbitrary-behavior encoder rotations added 2023 (#1758), previously only `&kp` via `&inc_dec_kp` — [ZMK State Of The Firmware #6](https://zmk.dev/blog/2023/10/05/zmk-sotf-6).

### Gaps
- No `&encoder-sensor` binding found; sensors are addressed by list position in `sensor-bindings`, not by named binding — [Encoders](https://zmk.dev/docs/features/encoders).

## 14. System / output / lighting / power bindings

### Takeaway
Press-triggered (no hold semantics documented): `&bt` profile management (5 profiles default), `&out` USB/BLE/none selection, `&sys_reset`, `&bootloader`, plus `&rgb_ug`, `&bl`, `&ext_power`, `&soft_off`, `&studio_unlock` inventoried by overview.

### Cited Findings
- `&bt CMD [PROFILE]` (up to 2 params; header `dt-bindings/zmk/bt.h`): `BT_CLR` clear current profile bond, `BT_CLR_ALL`, `BT_NXT`/`BT_PRV` cycle, `BT_SEL n` select 0-indexed, `BT_DISC n` disconnect inactive profile n; 5 profiles default; selection persisted to flash (debounced save) — [Bluetooth](https://zmk.dev/docs/keymaps/behaviors/bluetooth).
- `&out CMD` (1 param; `outputs.h`): `OUT_USB`, `OUT_BLE`, `OUT_TOG`, `OUT_NONE`; default USB when both connected; persisted debounced; purpose includes USB-power-only charging use — [Output Selection](https://zmk.dev/docs/keymaps/behaviors/outputs).
- `&sys_reset` (0 params): reset & re-run flashed firmware; `&bootloader` (0): reset into bootloader for flashing; both source-specific on split (side containing binding), combos invoke on central — [Reset](https://zmk.dev/docs/keymaps/behaviors/reset).
- `&rgb_ug ACTION [HSB]` (1–2 params; `rgb.h`): `RGB_ON/OFF/TOG/HUI/HUD/SAI/SAD/BRI/BRD/SPI/SPD/EFF/EFR`, `RGB_COLOR_HSB(h,s,b)` via `RGB_COLOR_HSB(128,100,100)` form (h≤360, s/b≤100%); settings persisted debounced; split-global — [RGB Underglow](https://zmk.dev/docs/keymaps/behaviors/underglow).
- Existence/binding names only (overview table): `&bl` Backlight, `&ext_power` VCC power toggle, `&soft_off` power off, `&studio_unlock` unlock for ZMK Studio edits — [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors).

### Inferences
- For a virtual keyboard these are “host/app action” analogues: profile/output = transport selection; reset/bootloader/rgb/bl/power have no direct virtual equivalent except as named custom actions.

### Gaps
- Parameter lists for `&bl`, `&ext_power`, `&soft_off`, `&studio_unlock` were **not fetched** (only overview names verified); do not implement from this note alone — fetch their pages before porting.

## 15. Newer / changed in 2025–2026 docs

### Takeaway
Current site = development/main ahead of v0.3 (2025-08-01). Notable behavior-relevant deltas: mouse move/scroll + input-processor behaviors, `toggle-mode`, macro release-state fix, smooth-scroll BLE fix; main now on Zephyr 4.1 with boot-retention enabling `&bootloader`.

### Cited Findings
- v0.2.0 (2025-03-01) features incl.: “Added `toggle-mode`, allowing toggle-on and toggle-off (#2555)”, mouse move/scroll support (#2477), input-processor behavior invocation (#2714), pre-defined scroll scaler (#2759) — [Changelog](https://github.com/zmkfirmware/zmk/blob/main/CHANGELOG.md); same entries on [GitHub Releases](https://github.com/zmkfirmware/zmk/releases).
- v0.3.0 (2025-08-01): “Correct macro release state for parametrized macros (#2942)”, “Fix smooth scrolling over BLE (#2998)” — [GitHub Releases](https://github.com/zmkfirmware/zmk/releases).
- Zephyr 4.1 update (2025-12-09 blog): main moved Zephyr 3.5→4.1; `&bootloader` previous enable method disabled, replaced by boot retention which “also enables `&bootloader` for SoCs which previously didn't work … such as STM32F072” — [Zephyr 4.1 Update](https://zmk.dev/blog/2025/12/09/zephyr-4-1).
- Docs versioning: user repos from 2025-07-03 pinned to latest release; pin to `v0.3` to stay off main; `v0.4` pending at blog time — [Zephyr 4.1 Update](https://zmk.dev/blog/2025/12/09/zephyr-4-1).
- Combo-in-behavior (“tap-only combos” via `behavior_state_changed`) was still a discussed/planned direction in Feb 2025 contributor sync, not shipped semantics — [Contributor Sync February 2025](https://zmk.dev/blog/2025/03/20/contributor-sync-1).

### Inferences
- A 2026 comparison baseline should target main/development semantics above, but flag v0.3-pinned users may lack Zephyr-4.1/boot-retention changes.

### Gaps
- No v0.4 release notes found in sources fetched (only “wait for v0.4” at Dec 2025); exact v0.3-vs-main behavior diffs beyond items above unverified.
- Combo-trigger-inside-hold-tap (tap-only combos) remains planned per Feb 2025 notes; no current-page evidence of shipment — treat as absent.
