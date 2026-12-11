# ZMK / QMK / Kanata feature audit — does `flutter_layered_keyboard` already cover all of ZMK?

**Short answer: no.** The package implements ZMK's layer family (`&mo`/`&tog`/`&to`/`&sl`/`&trans`/`&none`),
conditional (tri-)layers, and a binary timeout-only hold-tap (`&mt`/`&lt` presets) in full, and goes well
beyond ZMK/QMK/Kanata on sensors and emulated devices. But the *decision* features that make firmware
usable for fast rolling chords — hold-tap flavors and their timing options, combos, tap-dance — are
absent or divergent, and so are leader/sequences, key overrides, fork/switch conditionals, caps word,
auto-shift, repeat-last, sticky/one-shot modifiers as an action, mod-morph, layer lock, tap-toggle, and
timed macros. Several things that look equivalent (multi-tap character cycling, `keyChord`,
`macroSequence`, one-shot Shift, `latchModifiers`) are not — see §5.

## Scope, sources, and method

- This report synthesizes only the four supplied notes in
  `research_notes/ZMK and Kanata feature audit/` (`zmk.md`, `qmk.md`, `kanata.md`, `ours.md`); no new
  web research was done for it, and semantics those notes flag as unverified are carried into §7, not
  resolved here.
- Firmware baselines: ZMK current development docs (ahead of v0.3, 2025-08-01) at
  <https://zmk.dev/docs/keymaps/behaviors> and linked pages; QMK current docs (2026) at
  <https://docs.qmk.fm>; Kanata `main` config guide cross-checked against v1.12.0 (2026-07-05) at
  <https://github.com/jtroo/kanata/blob/main/docs/config.adoc>.
- Local baseline: `flutter_layered_keyboard` at HEAD
  `00fe87302bf3fb427e0e3760e72aa471a220f55e`; all local claims cite `ours.md`'s file:line references,
  spot-checked against the tree (see the 43/44 action-count note in §3.1).
- Judging standard (per the brief): this is a Flutter **touch** virtual keyboard borrowing firmware
  concepts, plus emulated devices. A feature is only "missing" if it would help a finger-driven,
  text-first keyboard — not because a physical-keyboard firmware has it. Transport/hardware features
  (BLE profiles, RGB, flash persistence, HID egress — the README states HID sending "needs the planned
  sibling packages and does not exist yet") are compared as *output behaviors*, not transport.

---

## 1. Executive summary

### 1.1 Verdict by feature family

| Family | Verdict | One-line reason |
| --- | --- | --- |
| Layer stack: momentary / toggle / to / transparent / none | **Implemented** | `layerMomentary`/`layerToggle`/`layerTo`/`transparent`/`noop` over a fixed precedence stack (base < toggled < sticky < momentary < conditional), `keyboard_action.dart:52-70,94-95`; `layered_keyboard_controller.dart:388-438` (ours.md §1, §3) |
| Conditional / tri-layers | **Implemented** | `ConditionalLayer(ifLayers, thenLayer)`, AND-only, iterative fixed-point closure — chains work like ZMK's (ours.md §3) |
| Layer-tap / mod-tap | **Implemented (one flavor)** | `layerTap`/`modTap` sugar over `HoldTapAction`; timeout-only decision equals ZMK `tap-preferred` / QMK default only |
| Hold-tap flavors & extra parameters | **Absent beyond the default** | No `hold-preferred`/`balanced`/`tap-unless-interrupted`, quick-tap, retro-tap, require-prior-idle, positional triggers, speculative/Flow/Chordal refinements anywhere in core (ours.md §2, §11) |
| Combos / chords (input) | **Absent** | `keyChord` *emits* a chord; nothing detects "these keys together → that action" (ours.md §11) |
| Tap-dance | **Absent** | `MultiTapAction` cycles characters in the composer; no per-tap-count action lists (ours.md §5, §11) |
| Sticky / one-shot **layer** | **Partial / divergent** | Exists (`layerSticky`) but with an explicit keep-list, no autonomous timeout, tap-to-disarm; different end conditions from ZMK `&sl`, QMK `OSL`, Kanata `one-shot-*` (§5.3) |
| Sticky / one-shot **modifiers** | **Absent as an action** (emergent equivalent) | Tap Shift is consumed by the next text key by default; `latchModifiers` opt-in latches; no `&sk`/`OSM` action type (ours.md §7, §11) |
| Leader key / interpreted sequences | **Absent** | `macroSequence` is output from one key; no "type A then B → action" input matcher (ours.md §11) |
| Key overrides | **Absent** | Only per-key `shiftedAction` substitution exists (ours.md §10, §11) |
| Fork / switch conditional actions | **Absent** | No condition-on-held-modifiers/history/layer branching at press time; `CustomAction` delegates to the host (ours.md §1, §11) |
| Caps word | **Absent** | Double-tap/long-press Shift → Caps **Lock** is a different feature (ours.md §7, §11) |
| Auto-shift / retro shift / space cadet | **Absent** | Auto-capitalization hint covers sentence starts only (ours.md §10, §11) |
| Key repeat (hold) | **Implemented, hard-coded whitelist** | Backspace/arrows/page keys (+Space if trackpad off), accelerating cadence (ours.md §6) |
| Repeat-last / alt-repeat | **Absent** | No last-key memory anywhere (ours.md §11) |
| Macros | **Partial** | Whole-string + ordered sequence playback, recursive flattening to depth 16; **no** wait/tap timing, press/release modes, or pause-for-release (ours.md §4) |
| Mouse keys & acceleration | **Partial** | Buttons (5) as key actions; wheel/move/acceleration only via sensor `MotionBinding`s, not key actions (ours.md §9) |
| Encoders / sensors | **Implemented — broader than all three firmwares** | 10 sensor types, 5 binding families, per-layer resolution, `canSwitch` held-touch gates (ours.md §8) |
| Unicode input | **Partial (text path superior, device path absent)** | Literal strings/`character` insert any rune as text; no codepoint action, no OS hex-entry synthesis for device output, unmappable chars fail all-or-nothing (ours.md §4, §11) |
| Mod-morph | **Partial** | `shiftedAction` covers the Shift case for text; no "morph depends on currently held modifiers (and strip them)" behavior (ours.md §10) |
| Layer lock / tap-toggle (TT) | **Absent** | `layerToggle` covers pinning by a tap, but there is no N-taps-to-toggle layer key and no lock-the-momentary-layer key (ours.md §1) |
| Aliases / virtual keys / dynamic macros | **Partial / absent** | Dart named constructors + `custom(id)` + sensor `pressKey` by id are the analogues; no named internal-key bus, no recorder (ours.md §1, §8) |
| Consumer/system keys, editing/clipboard actions | **Implemented — beyond firmware scope** | Real HID Consumer/System pages, cut/copy/paste/undo/redo/select-all/clear; Kanata-style clipboard *slots* absent (ours.md §1, §9) |

### 1.2 What this means in practice

- **If you port a ZMK keymap 1:1, three things silently change meaning:** (1) a hold-tap key fires its
  hold only on its own timer — pressing a second key first neither forces the hold nor is delayed, so
  `<hold-tap> + <key>` within 200 ms emits the second key *without* the modifier/layer (§5.1);
  (2) omitting a binding on a layer makes that slot blank, not transparent — fallthrough must be
  written explicitly per slot or per `KeyId` (§5.5); (3) a sticky layer survives taps of
  modifiers/layer keys/panels indefinitely (§5.3).
- **The biggest genuine gaps for touch typing** are not exotic: rolling two-thumb chords against a
  pending layer-tap/mod-tap, one-handed modifier use without a sticky action, macro sequences that
  need an OS settle delay on the device path, and acronym typing without Caps Lock (caps word).
- **The package is already ahead of all three firmwares** where touch differs: layout can differ per
  layer (sparse layouts), slide-down alternates, spacebar trackpad, backspace word-swipe, a five-stage
  text composer (multi-tap → word stage → double-space period → auto-cap hint), and a sensor system
  (touchpad/joystick/pointing-stick/knob/slider…) with per-engine held-touch rules that firmware
  encoders don't have. Recommendations in §6 therefore extend the existing seams rather than replacing
  them.

---

## 2. Condensed inventories: ZMK, QMK, Kanata

Parameters/timings are the documented defaults from the notes; "—" = not documented / not applicable.
Details and caveats live in the notes; unverified items are listed in §7.

### 2.1 ZMK (development docs, ahead of v0.3)

Keymap = ordered layers, each a fixed-length binding list by position (+ optional `sensor-bindings`);
layer 0 always on; highest active layer wins; `&trans` falls through, `&none` swallows
([Keymaps](https://zmk.dev/docs/keymaps), [Miscellaneous](https://zmk.dev/docs/keymaps/behaviors/misc)).

| Behavior | Parameters / defaults |
| --- | --- |
| `&kp code` (+ modifier functions `LS(x)`…, nestable, sided) | 1 param; modified keys release their mods when another key is pressed (rollover rule) ([Key Press](https://zmk.dev/docs/keymaps/behaviors/key-press), [Modifiers](https://zmk.dev/docs/keymaps/modifiers)) |
| `&kt code` key toggle | `toggle-mode` flip (default) / on / off; decision ignores modifiers on the code ([Key Toggle](https://zmk.dev/docs/keymaps/behaviors/key-toggle)) |
| `&mo` / `&tog` / `&to` | on-press-on / off-press-off; flip (custom on/off variants); exclusive (all but default off). `&tog`/`&to` turning a layer on **locks** it against non-`&to`/`&tog` deactivation ([Layers](https://zmk.dev/docs/keymaps/behaviors/layers)) |
| `&sl` sticky layer | Until another key is **pressed** (quick-release preset of sticky engine); `release-after-ms` default 1000 ([Sticky Layer](https://zmk.dev/docs/keymaps/behaviors/sticky-layer)) |
| `&sk code` sticky key | Stays until next key **released** by default; `quick-release`, `lazy` (arm just before the other key), `ignore-modifiers` (default true); chaining works (Ctrl+Shift+A) ([Sticky Key](https://zmk.dev/docs/keymaps/behaviors/sticky-key)) |
| Hold-tap engine (`&mt`, `&lt`, custom) | Pair (hold, tap), params forwarded 1→hold, 2→tap. `&mt`: `&kp/&kp`, `hold-preferred`, 200 ms. `&lt`: `&mo/&kp`, `tap-preferred`, 200 ms ([Hold-Tap](https://zmk.dev/docs/keymaps/behaviors/hold-tap)) |
| Hold-tap flavors | `hold-preferred` (interrupt press → hold) · `balanced` (interrupt press+release → hold) · `tap-preferred` (time only) · `tap-unless-interrupted` (hold **only** on interrupt; lone long hold taps — inverted term logic) |
| Hold-tap extras | `quick-tap-ms` (default −1 off; measured press→press), `require-prior-idle-ms` (−1 off; example 125), `retro-tap`, `hold-while-undecided(+linger)`, positional `hold-trigger-key-positions(+on-release)`. No `lazy` on hold-tap (that is sticky-only) ([Behavior Configuration](https://zmk.dev/docs/config/behaviors)) |
| Combos | Positions pressed within `timeout-ms` (default 50) → any behavior; optional `layers=` scope, `slow-release`, `require-prior-idle-ms`; overlapping supported; cap 4 simultaneous (`CONFIG_ZMK_COMBO_MAX_PRESSED_COMBOS`). **No long-press combo** found in current pages ([Combos](https://zmk.dev/docs/keymaps/combos)) |
| Tap-dance | User-defined nodes; `bindings[count-1]`, `tapping-term-ms` default 200; interrupt resolves *before* the interrupting key registers; max count fires immediately; modifier results stay down until the dance key releases ([Tap-Dance](https://zmk.dev/docs/keymaps/behaviors/tap-dance)) |
| `&caps_word` | Shifts only A–Z; `continue-list` default `<UNDERSCORE BACKSPACE DELETE>` (alphanumerics always continue); `mods` default `<LSFT>`; multiple instances allowed ([Caps Word](https://zmk.dev/docs/keymaps/behaviors/caps-word)) |
| `&key_repeat` | Re-sends last keycode; `usage-pages` default keyboard only, Consumer opt-in. (Name is `&key_repeat`, not `&key-repeat`.) ([Key Repeat](https://zmk.dev/docs/keymaps/behaviors/key-repeat)) |
| Mod-morph (`&gresc`, custom) | `(normal, morphed)` chosen by held mods at press; morphed side strips triggering mods unless in `keep-mods`; any-of semantics, nest for AND ([Mod-Morph](https://zmk.dev/docs/keymaps/behaviors/mod-morph)) |
| Mouse (`CONFIG_ZMK_POINTING=y`) | `&mkp` 5-button bitmask; `&mmv`/`&msc` = two-axis engine: `trigger-period-ms` 16, `time-to-max-speed-ms` 300, `acceleration-exponent` move 1 / scroll 0; scaling/temp-layer in separate *input processors* (`&zip_xy_scaler`, `&zip_temp_layer LAYER TIMEOUTMS`, …) ([Mouse Emulation](https://zmk.dev/docs/keymaps/behaviors/mouse-emulation), [Input Processors](https://zmk.dev/docs/keymaps/input-processors)) |
| Macros | Named sequences, 0–2 forwarded params; modes `&macro_tap` (default) / `&macro_press` / `&macro_release` switchable mid-list; `wait-ms` 15, `tap-ms` 30, mid-list `&macro_wait_time`/`&macro_tap_time`; `&macro_pause_for_release` (the `&lm`-style layer+mod pattern); queue 64 events, bindings ≤256. **No `&macro-one-shot`** in current docs ([Macros](https://zmk.dev/docs/keymaps/behaviors/macros)) |
| Conditional layers | `then-layer` active iff all `if-layers` active; cascading; then-layer owned by the feature ([Conditional Layers](https://zmk.dev/docs/keymaps/conditional-layers)) |
| Sensors/encoders | Per-layer `sensor-bindings` list; `&inc_dec_kp CW CCW` (legacy/simple) or custom sensor-rotate (fixed/variable, `tap-ms` default 5); push-button is an ordinary matrix key ([Encoders](https://zmk.dev/docs/features/encoders), [Sensor Rotation](https://zmk.dev/docs/keymaps/behaviors/sensor-rotate)) |
| System/output/lighting | `&bt` (5 profiles, persisted), `&out` (USB/BLE/toggle/none), `&sys_reset`, `&bootloader`, `&rgb_ug`, `&bl`, `&ext_power`, `&soft_off`, `&studio_unlock` (runtime remap over USB/BLE) — press-triggered ([Bluetooth](https://zmk.dev/docs/keymaps/behaviors/bluetooth), [Behavior Overview](https://zmk.dev/docs/keymaps/behaviors)) |
| 2025–26 deltas | `toggle-mode` on/off (v0.2), mouse move/scroll + input processors (v0.2), macro release-state fix + smooth-scroll BLE fix (v0.3); main on Zephyr 4.1 (boot-retention enables `&bootloader`); tap-only combos inside hold-tap still planned, not shipped (zmk.md §15) |

### 2.2 QMK (current docs, 2026)

Layer scan is top-down, first non-`KC_TRNS` wins; `KC_NO` blocks. Tap-hold options apply to MT/LT/TT/
OSM/OSL/Swap-Hands but **not** to Tap Dance beyond the term ([Layers](https://docs.qmk.fm/feature_layers),
[Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)).

| Behavior | Parameters / defaults |
| --- | --- |
| Mod-tap `MT(mod,kc)`, shortcuts `LCTL_T…HYPR_T/MEH_T` | Tap kc limited to 8-bit Basic Keycodes (≤0xFF); any right-hand mod makes all mods right-handed. Workaround for richer pairs: intercept in `process_record_user` via `record->tap.count` ([Mod-Tap](https://docs.qmk.fm/mod_tap)) |
| Tapping term | `TAPPING_TERM` 200 ms; per-key `get_tapping_term`; `DYNAMIC_TAPPING_TERM_ENABLE` runtime `DT_UP/DOWN/PRNT`, step 5 ms, non-persistent |
| Tap-hold decision modes (escalating hold-preference) | Default (term → hold, interrupts ignored) < `PERMISSIVE_HOLD` (also hold when another key is tapped ABBA within term; not on roll ABAB) < `HOLD_ON_OTHER_KEY_PRESS` (also hold on interrupt *press*). Per-key variants exist. Events are **delayed** until the decision settles; default mode delays longest |
| `QUICK_TAP_TERM` | Default = tapping term (capped); tap-then-hold within gap after **release** repeats the tap (OS auto-repeat); `0` disables/forces hold. Replaced `TAPPING_FORCE_HOLD` (2023). Also gates TT and one-shot tap-toggle |
| `RETRO_TAPPING` | Lone hold+release past term with no interrupt still sends the tap; `DUMMY_MOD_NEUTRALIZER_KEYCODE` + `MODS_TO_NEUTRALIZE` (default LAlt/LGUI) stop lone-mod OS actions |
| 2025 home-row refinements | **Flow Tap** (`FLOW_TAP_TERM` suggested 150: tap-hold pressed soon after a letter-class key settles immediately as tap; off while a tap-hold is undecided) · **Chordal Hold** (same-hand chord before term → tap; opposite-hand unchanged; geometry/`'L'/'R'/'*'` layout or callback) · **Speculative Hold** (released 2025-11-30: apply MT mod immediately on keydown, cancel just before sending the tap if it settles as tap; default Shift/Ctrl/Shift+Ctrl only). Suggested HRM recipe: term 250 + PERMISSIVE_HOLD + CHORDAL_HOLD ± Flow 150 |
| Layer keys | `DF`/`PDF` (persistent default) · `MO` · `TG` · `TO` (on keydown) · `LT(layer,kc)` (layer 0–15, kc 8-bit) · `LM(layer,mod)` (any right mod → all right) · `TT(layer)` tap-toggle: hold = MO, **5 taps** (`TAPPING_TOGGLE`) = TG, needs Quick Tap ≠ 0 |
| Tri-layer | `TL_LOWR`+`TL_UPPR` both on ⇒ adjust on; defaults 1/2/3; runtime setters not persistent |
| Layer Lock | `QK_LLCK` pins the highest layer reached via MO/LT/OSL/TT/LM (LM locks layer, not mods); tap LLCK or the originating switch again to unlock; `TO` unlocks; optional idle timeout (example 60000) ([Layer Lock](https://docs.qmk.fm/features/layer_lock)) |
| One-shot `OSM(mod)`/`OSL(layer)` | Active until next key pressed, then released; also work as normal mods while held; `ONESHOT_TIMEOUT` 5000 ms; `ONESHOT_TAP_TOGGLE` 5 (tap N× to lock); globals `OS_ON/OFF/TOGG` (off ⇒ OSM=plain mod, OSL=`MO`). Docs: one-shot keys are "usually called Sticky keys or Dead keys" — there is no separate `SK_` ([One Shot Keys](https://docs.qmk.fm/one_shot_keys)) |
| Key Lock `QK_LOCK` | Holds the *next* key until pressed again (basic + one-shot mods only); layer switches don't cancel |
| Tap Dance | Count taps within `TAPPING_TERM` of last press (timer resets each press); interrupt finishes the dance first, then the interrupting key processes; `DOUBLE` / `LAYER_MOVE` / `LAYER_TOGGLE` / `FN` / `FN_ADVANCED(+_WITH_RELEASE)` with `{count, pressed, interrupted, finished}`; max **3** simultaneous by default; documented quad-function + "double-single-tap" escape for doubled letters ([Tap Dance](https://docs.qmk.fm/features/tap_dance)) |
| Combos | Chord within `COMBO_TERM` 50 ms → any keycode/action; timer resets per press (`COMBO_STRICT_TIMER` = from first press only; `COMBO_NO_TIMER` = fire on first release); **longest-match** (ABC beats AB); max keys 8 default (6/16/32 variants); `COMBO_MUST_HOLD_MODS`+`COMBO_HOLD_TERM`, must-tap, must-press-in-order, per-combo callbacks, layer-reference remapping; runtime `CM_ON/OFF/TOGG` ([Combos](https://docs.qmk.fm/features/combo)) |
| Leader key | `QK_LEAD`, sequences ≤5 keys within `LEADER_TIMEOUT` 300 ms; `LEADER_PER_KEY_TIMING` (reset per key), `LEADER_NO_TIMEOUT` (infinite first key); MT/LT contribute only their tap portion by default ([Leader Key](https://docs.qmk.fm/features/leader_key)) |
| Key Overrides | (mods + key) → (replacement mods+key) rewrite, no input delay; layer bitmask, negative-mod mask, suppressed mods, activation-event options, custom action; trigger must be last non-mod key; repeat-delay emulation 500 ms (`KEY_OVERRIDE_REPEAT_DELAY`); `KO_ON/OFF/TOGG`. Worked ladder: one media key = Next/Prev/VolUp/VolDown/BrightUp/BrightDn via negative mods ([Key Overrides](https://docs.qmk.fm/features/key_overrides)) |
| Caps Word | Letters shifted, `-`→`_`; continues on A–Z/0–9/`- _ Del Bspc`; **5 s idle** off (`CAPS_WORD_IDLE_TIMEOUT`, 0 = never); activations: toggle key, both-shifts, double-tap Shift; `CAPS_WORD_INVERT_ON_SHIFT`; keycode-based (not layout-based — documented non-US quirks) ([Caps Word](https://docs.qmk.fm/features/caps_word)) |
| Auto Shift (+ Retro Shift) | Tap normal, hold past `AUTO_SHIFT_TIMEOUT` 175 ms (suggested 135–150) = shifted; other-key-first emits normal; disabled under held mods unless `AUTO_SHIFT_MODIFIERS`; group filters + per-key timeouts; repeat option. Retro Shift = the tap-hold analogue (lone long hold+release sends shifted tap) ([Auto Shift](https://docs.qmk.fm/features/auto_shift)) |
| Space Cadet | Tap LShift=`(`, RShift=`)` (Ctrl/Alt/Enter variants); hold = modifier; per-key `<held,tap-mod,tap-key>` tuples ([Space Cadet](https://docs.qmk.fm/features/space_cadet)) — no QMK feature named "space saver" found |
| Repeat Key / Alt Repeat | `QK_REP` repeats last non-mod/layer key **with remembered mods unioned** with current mods; `QK_AREP` built-in reversal table (arrows, Home↔End, Bspc↔Del, browser/media, Ctrl+F↔B…, plain J↔K, H↔L, W↔B) + custom callback ([Repeat Key](https://docs.qmk.fm/features/repeat_key)) |
| Grave Escape | `QK_GESC`: Esc alone, `` ` `` with GUI, `~` with Shift; per-mod `*_OVERRIDE` always-Esc escapes ([Grave Escape](https://docs.qmk.fm/features/grave_esc)) |
| Unicode | Synthesizes OS sequences (no raw codepoints): modes macOS/Linux/WinCompose/HexNumpad/Emacs (BSD not implemented), cycled by `UC_NEXT/PREV`, persisted unless disabled; Basic ≤ U+7FFF, macOS full via surrogates; `UC(c)`/`UM(i)`/`UP(i,j)`, UCIS subsequence entry; `UNICODE_TYPE_DELAY` 10 ms ([Unicode](https://docs.qmk.fm/features/unicode)) |
| Mouse Keys | 8 buttons + wheel; five curves — Accelerated (default: delay 10, interval 20, delta 8, max-speed 10, time-to-max 30; wheel 10/80/1/8/40), Kinetic, Constant 3-speed, Combined, **Inertia** (glide-to-stop, friction 24); `MS_ACL0/1/2`; overlap-reset options ([Mouse Keys](https://docs.qmk.fm/features/mouse_keys)) |
| Encoders | `encoder_map[layer][index][dir]` CW/CCW keycode pairs through the normal pipeline; default CW=VolUp/CCW=VolDown; callbacks, resolution, direction flip ([Encoders](https://docs.qmk.fm/features/encoders)) |

### 2.3 Kanata (main, cross-checked vs v1.12.0; main-only items flagged)

Positional model: one `defsrc` list maps 1:1 into each `deflayer`; `deflayermap` is the sparse
key→action alternative. Items marked **main-only** (gamepad, `suppress-keys`, `zippy-change-config`,
`windows-sync-keystates`, …) were absent from v1.12.0 and are unreleased semantics.

| Behavior | Parameters / defaults |
| --- | --- |
| Layers | `(layer-switch)` permanent base · `(layer-while-held)` + alias `layer-toggle` · `(release-layer)` by output state. Resolution: momentary stack → base → (opt-in `delegate-to-first-layer`) first layer → `defsrc`. `_` transparent steps **one** layer down; `use-defsrc` jumps straight to source; `XX` blocks; `nop0–9` never sent to OS but visible to `fork`/`switch`/sequences. `deflayermap` wildcards `_`/`__`/`___` = unmapped in-src / not-in-src / all; unmapped-unmatched is implicitly transparent ([config guide](https://github.com/jtroo/kanata/blob/main/docs/config.adoc)) |
| Tap-hold family (no `flavor=` enum, no defaults — timeouts are required numbers, examples conventionally 200/200) | `tap-hold tap-repress hold tap hold` · `-press` (early hold on any press) · `-release` (PermissiveHold: early hold on press+**release**) · `-press-timeout`/`-release-timeout` (5th arg = timeout action; release variant 6th `reset-timeout-on-press`) · `-release-keys`, `-release-tap-keys-release`, `-except-keys`, `-tap-keys` (early tap on listed **physical defsrc** keys) · `-keys` (v1.12: `(tap-on-press …)`/`(tap-on-press-release …)`/`(hold-on-press …)` lists, PermissiveHold fallback) · `-order` (v1.12: pure release-order, no hold timeout, `$buffer-ms` grace) · `-opposite-hand`/`-opposite-hand-release` (needs `defhands`; options timeout/same-hand/neutral/unknown-hand/tap-repress, defaults tap/tap/ignore/ignore/0) |
| Tap-hold timing globals | `tap-hold-require-prior-idle` defcfg (default 0/off; per-action override, `0` disables per key; resolves tap *before any other config*) — docs equate to ZMK `require-prior-idle-ms`. `concurrent-tap-hold` (default off: next tap-hold's timeout starts only after the previous expires; required by `defchordsv2`) |
| Tap-dance | `(tap-dance timeout actions…)` selects by count, timer resets per press; fires on timeout / different-key press / final action. `(tap-dance-eager …)` activates **every** action in sequence (type `a`, replace with `bb` via macro+bspc…) |
| One-shot (its sticky mechanism; no `sticky-key`/`ignore-modifiers` names exist) | Variants by end condition: `one-shot-press` (first press of another), `-release` (first release of a newly pressed), `-press-pcancel`/`-release-pcancel` (also re-press of an active one-shot). Holding = regular held key; overlapping one-shots combine and reset timeout; **first** activation fixes the end-variant for all overlapped. `(one-shot-pause-processing ms)` shields consumption from virtual-key side effects. Examples use 500/1500/2000 ms |
| `fork` / `switch` conditionals | `(fork left right trigger-output-keys…)` — single if-mod-held branch on **output** keys. `(switch (logic action break\|fallthrough)…)` — ordered cases, outermost list = OR, `or/and/not` nest; checks: output key active, `(key-history k slot)` slots 1–8, `(key-timing slot cmp ms)` 0–65535, `(input real\|virtual k)`, `(input-history …)`, `(layer …)`, `(base-layer …)`, `(device-history …)` (macOS), `(cmd-exit code)` + `(init-cmd …)` (cmd builds) |
| Chords v1 / v2 / zippy (three different systems) | v1 `defchords` per-layer labelled groups `2^n−1` combos, timeout/release/error oddities documented as inconsistent. v2 `defchordsv2` global physical keys, ≥2 per chord, timeout from first press, `first-release`/`all-released`, per-chord disabled-layers, processed **before** layer handling, `chords-v2-min-idle` default 5 ms, requires `concurrent-tap-hold`. `defzippy` = post-resolution **output-text** expansion, eager backspacing, follow-chords, smart-space options |
| Sequences (leader) | `sldr` enters mode; `defseq` maps virtual-key name → ordered keys; `sequence-timeout` default 1000 ms since last press; input modes `hidden-suppressed` (default) / `visible-backspaced` / `hidden-delay-type`; leader re-entry resets only in hidden-suppressed; `O-(…)` simultaneous groups (≤6 keys, permutation-generated); no documented cancel key (timeout/non-match cancels) |
| Aliases / vars / templates | `@alias` whole actions · `$var` arbitrary fragments (not in defcfg/defsrc, not action names) · `deftemplate` + `t!` textual expansion with `if-equal`/`if-in-list` conditionals · `include`/`platform`/`environment` composition |
| Virtual keys | ≤767 `defvirtualkeys`; triggers `on-press`/`on-release`/`on-idle ms`/`on-physical-idle ms`/`hold-for-duration ms`; verbs tap/press/release/toggle + `release-all-vkeys`; legacy `deffakekeys` still works. This is the bus that sequences, chord-v2 layer-escape, macros and TCP all reuse |
| Macros / dynamic macros | `(macro …)` taps sequence; bare numbers = ms delays; `d:key`/`u:key` down/up-only (stays down past macro end); ≤4 concurrent; variants release-cancel / cancel-on-press / both, `macro-repeat`. Dynamic macros record **physical inputs**: record/stop/stop-truncate/play, id 0–65535, cap `dynamic-macro-max-presses` default 128 |
| `multi`, output chords, repeat, unmod | `(multi …)` holds actions together until release (+`reverse-release-order`); output chords `C-`/`S-`… auto-release mods before the next key; `rpt` = most recent typed **key** (chord lost), `rpt-any` = most recent **action** (chord kept); holding `rpt` does not auto-repeat; `(unmod …)`/`unshift` temporarily release mods around output; `(suppress-keys …)` **main-only** |
| Mouse (+ gamepad main-only) | Held/tap buttons; `(mwheel-dir interval distance)` 1–65535, 120/notch, repeats while held; `(mwheel-accel-*)` inertial; `(movemouse-dir interval px)`; `(movemouse-accel-dir interval accel-ms min max)` linear ramp; `(setmouse x y)` absolute (not Linux; macOS px vs Windows normalized); `(movemouse-speed %)`/`(mousewheel-speed %)` held multipliers; `mouse-movement-key` tap for auto-mouse-layer. Gamepad input (`defgamepad`, sticks/d-pad projections, SOCD) is main-only |
| Unicode / caps-word / clipboard / cmd | `(unicode cp)` single codepoint, platform-dispatched synthesis (Linux Ctrl+Shift+U+hex+terminator…, Wayland may be broken; no `ucis`). `(caps-word ms)` lsft a–z + `-`; non-terminating: 0–9, kp digits, bspc/del, arrows; `(caps-word-custom …)` explicit lists; `-toggle` variants. Clipboard slots 0–65535 set/save/restore/swap + cmd-set variants; **no builtin paste** (macro a chord, with documented 20/300 ms delays). `(cmd …)` gated by `--features cmd` **and** `danger-enable-cmd yes`; `(push-msg …)` TCP broadcast; `(arbitrary-code n)` raw output number |
| Overrides / live reload / defcfg defaults | `defoverrides` (input-list→output-list, output-side, global); `defoverridesv2` adds exclude-modifiers/exclude-layers (edge: releasing an exclusion while input held *activates* the override); `override-release-on-activation` (default off). Live reload `lrld/lrnx/lrpv/lrld-num` (parse failure keeps old config; device config not re-read; reload resets to first layer). Defaults worth copying: sequence 1000 ms/hidden-suppressed, `rapid-event-delay` 5 ms, chords-v2-min-idle 5 ms, dynamic-macro 128 |
| Absent names (verified by grep in the notes) | No `flavor`, `holding-keys`, `ignore-modifiers`, `process-on-press`, `tap-hold-eager`, `layer-opens`, `adv-hotkeys`, `uc11`/`ucis` under those names in Kanata |

---

## 3. Our implemented catalog (from `ours.md`, HEAD `00fe873`)

### 3.1 The action vocabulary — 44 subclasses (audit said 43; see note)

> **Count discrepancy, stated openly:** `ours.md` §1 says "43 concrete subclasses behind 47 factory
> constructors". A direct count of the same file at the same HEAD (`rg -c "final class \w+Action extends"
> lib/src/models/keyboard_action.dart`) returns **44** (45 matches including the sealed base). The
> grouping below lists all 44, so it sums correctly; treat "43" in the audit as an off-by-one. Line
> citations are otherwise as audited.

`KeyboardAction` is sealed (`lib/src/models/keyboard_action.dart:17-218` factories, `:391-866`
subclasses). No variant carries a flavor/preference, delay, or condition parameter except
`HoldTapAction.tappingTerm`.

| Group | Actions (factory → subclass) |
| --- | --- |
| Character / text (9) | `character` (insert string; single-char upper-cased under Shift/Caps), `multiTap` (§3.5), `macro` (whole-string insert), `macroSequence` (§3.4), `tab`, `space`, `enter`, `backspace`, `deleteWord` — `:21-44,131-132,174-180,393-444,671-673,745-775` |
| Cursor / navigation (8) | `arrowLeft/Right/Up/Down`, `home`, `end`, `pageUp`, `pageDown` — `:97-119,571-608` |
| Editing / field (8) | `selectAll`, `undo`, `redo` (via `UndoHistoryController`), `cut`, `copy` (no-op w/o selection or obscured), `paste`, `clear`, `dismiss` (host closes) — `:134-162,676-716` |
| Shift / caps / modifiers (3) | `shift` (tap-toggle state machine, §3.2), `capsLock`, `modifier(ModifierType{ctrl,alt,meta,shift})` — `:46-50,121-122,447-454,611-641` |
| Layers (6) | `layerTo`, `layerMomentary`, `layerToggle`, `layerSticky`, `transparent`, `noop` — `:52-70,94-95,458-527,566-568` |
| Hold-tap (1 + 2 sugar factories) | `holdTap({tap, hold, tappingTerm})`; `layerTap` = hold `layerMomentary`, `modTap` = hold `modifier` — sugar, not new subclasses — `:72-92,531-563`; `KeyBinding.holdTap` mirrors it (`key_binding.dart:494-524`) |
| Panels (2) | `openPanel(id)`, `closePanel()` — stack beside layers, never change the active layer — `:164-172,723-741`; controller `:735-767,842-871` |
| Custom (1) | `custom(id, {data})` — emitted intact for the consumer; non-editing in the composer — `:124-129,649-668` |
| Device keys, explicit (6) | `key(PhysicalKeyboardKey)` (any HID usage incl. Consumer/System aliases), `keyChord(list)` (down in order, up reversed, tap holds `minimumTapDuration`), `mouseButton`, `gamepadButton`, `gamepadDPad`, `touchpadClick` — `:182-218,779-866` |

Binding-level (not actions): `KeyBinding` adds `shiftedLabel`/`shiftedAction` (user-Shift only),
`alternates`, `id`, `enableBackspaceWordSwipe=true`, `releaseWithoutMovingTypesKey=false`
(`key_binding.dart:188-210,636-698`).

### 3.2 Hold-tap, modifiers, and repeat semantics

- **Hold-tap is timeout-only.** On press a `Timer(tappingTerm)` starts; expiry activates the hold
  (long-press feedback, repeat stopped); release before expiry cancels and taps. Default term 200 ms
  controller-wide, per-key override (`key_press_session.dart:327-330,690-704,781-796`;
  `layered_keyboard_controller.dart:65`). **No other-key interruption is inspected anywhere** —
  `KeyPressOwner` is a per-pointer session map only (`key_press_owner.dart:7-91`). The sensor path is
  the same timer (`sensor_key_press.dart:32-60`). Term searches for flavor/retro/prior-idle/quick-tap/
  interrupt over `lib/` return no hold-tap hits (ours.md §2).
- **Hold activation** (`activateHold`, `layered_keyboard_controller.dart:1198-1251`): layer hold pushes
  the layer; modifier/shift hold registers a held modifier; device-capable hold presses/releases on
  devices; a `MacroSequenceAction` hold plays **once**; *any other hold action is simply run as a tap*.
  There is no way to hold layer+modifier together from one key (no `LM` analogue).
- **Shift** (`:927-989`): tap machine — caps-on or shift-on-no-recent-tap ⇒ both off; shift-on +
  last tap < 300 ms (`shiftDoubleTapTimeout`) ⇒ Caps Lock on; else toggle. Long-press Shift (600 ms)
  ⇒ Caps Lock. Any non-Shift tap clears double-tap memory. `capsLock` tap toggles caps, clears Shift.
- **Modifier taps toggle** in `activeModifiers` (`:994-1005`); held hold-tap modifiers are per-key
  (`_heldModifiers`, removed on release). **One-shot consumption** (default `latchModifiers=false`):
  after a text-ish tap, user Shift is consumed (unless latching + ModifierAction-originated), Tab
  consumes when not latching, and when not latching *all* pre-tap modifiers are removed after
  Text/Space/Enter/Tab (`:1096-1119`). Non-text keys (arrows…) do not consume in the text path.
- **Key repeat** is a hard-coded whitelist — Backspace, arrows ×4, PageUp/Down, Space iff trackpad
  off; nothing else repeats (`key_press_session.dart:987-998`). Cadence: initial 300 ms, 80 ms
  stepping −5 ms/tick ×10 to a 30 ms floor; feedback every 3rd tick (`keyboard_repeat_config.dart:14-63`).
  Controller-level config only; no per-key repeat flag.

### 3.3 Layers, sticky, conditional

- **Stack** (`layered_keyboard_controller.dart:388-438`): base < toggled (declaration order) < sticky <
  momentary (most-recent on top) < conditional closure. Duplicates suppressed.
- **`layerTo`** sets base, clears toggled+sticky, leaves momentary untouched (`:1006-1012`);
  `layerToggle` toggles membership, with the special case "toggle current non-default base ⇒ reset
  base to default" (`:694-708,1013-1017`); `layerMomentary` push-on-press/pop-on-release, deduped by
  key identity (`:1177-1194`).
- **`layerSticky` (one-shot layer):** tap toggles (tap again disarms); consumed after the next tap
  **unless** the action is in the keep-list — Shift, CapsLock, Modifier, LayerTo, LayerMomentary,
  LayerToggle, LayerSticky, Transparent, OpenPanel, ClosePanel, Noop (`:887-898,1018-1022,1123-1128`).
  Device-output taps consume on release via a per-press record. **No autonomous timeout** is
  documented in the audit.
- **Transparent:** by position (`auto:<row>:<column>` slots) resolves to the same slot in lower active
  layers; by `KeyId` takes the first *real* key with that id in reading order of each lower layer
  (duplicates → first wins); not found ⇒ `noop`. Only the **top** layer's transparent bindings are
  resolved, and only for slots in the top layer's layout; a slot with no binding is empty space
  (`:2111-2189`; `keyboard_layer.dart:43-53,109-113`). See §5.5.
- **Conditional layers:** `ConditionalLayer({Set<String> ifLayers, String thenLayer})`; every
  `ifLayers` entry active (empty set never fires) + then-layer exists & inactive; iterated to a fixed
  point so rules chain; no negation/counts/timeouts (`conditional_layer.dart:10-18`;
  `layered_keyboard_controller.dart:415-433`). Opt-in `returnToDefaultLayerOnSpace` also exists (`:62`).

### 3.4 Macros

- `macro(value)`: text path inserts the whole string in one `replaceRange`; device path types per-rune
  via the host layout, all-or-nothing if a character is unmappable (`input_composer.dart:488-489`;
  `layered_keyboard_controller.dart:1740-1751,1895-1919`).
- `macroSequence(actions)`: text path expands synchronously, in order, before all other composer
  stages, batched into one field update; nesting flattened, depth cap 16 (`maxMacroDepth`), origin
  layer preserved (`macro_expansion.dart:5-34`). Device path plays steps sequentially, each held
  `minimumTapDuration` (default 10 ms); text steps become one step per character (`:1615-1656`).
- **No delay/wait action, no press/release-only steps, no per-macro timing fields** — the subclass
  carries only `List<KeyboardAction> actions` (`keyboard_action.dart:759-775`).

### 3.5 Multi-tap stage and the text composer

`InputComposer` pipeline: macro expansion → **multi-tap** → word stage (pluggable `WordComposer`) →
double-space period (opt-in, default **off**, 300 ms window) → auto-cap hint (`input_composer.dart:17-58`).

- **Multi-tap:** repeated presses of the same `MultiTapAction` key within 1 s (configurable) cycle
  characters by replacing the pending letter in the composing range; settles on timeout, on any other
  key (which then processes normally), on ArrowRight (consumes the move), and Backspace deletes the
  pending letter instead of a character. Case is frozen from the **first** press. Same-key = identical/
  equal binding *and* equal character list; target must still hold the expected value
  (`multi_tap_stage.dart:50-281`; `input_composer.dart:270-407`).
- Controller pre-stage reports `characters.first` and consumes one-shot Shift like a character key.
  On **device** output a multi-tap key instead types its **last** character (`:946-954,1736-1739`).
- **Auto-cap:** `shiftFor` is null for Shift/Caps/Modifier taps, under `TextCapitalization.none` or
  Caps Lock; for cursor moves it only returns `false`. Automatic shift never triggers
  `shiftedAction`/`Label` and never downgrades a user Shift (`input_composer.dart:153-176`;
  `composer_rules.dart:86-116`).
- **Explicitly unimplemented in core:** dead keys, transliteration, CJK input (`input_composer.dart:57-58`).
  Suggestions are host-supplied (`SuggestionProvider`); no built-in dictionary ships.

### 3.6 Gesture-layer behaviors (touch-native, no firmware analogue)

- **Long-press alternates:** popup after 300 ms; slide to highlight, lift to run; no-move release can
  type the primary (`releaseWithoutMovingTypesKey`). Keys without alternates emit `keyLongPress`.
- **Alternate slide-down:** >16 px down selects the first alternate on lift; slide back up cancels;
  excluded for Space, Backspace, HoldTap, LayerMomentary, repeating keys, non-text device keys.
- **Spacebar trackpad:** >15 px horizontal after activation emits synthetic arrows (1 char, 2 if
  velocity >8, 3 if >15 at 60 Hz-normalized); default on; Space neither types nor repeats while active
  (`spacebar_trackpad_tracker.dart:74-163`).
- **Backspace word-swipe:** leftward past −30 px deletes one word per crossing (anchor re-based),
  suppresses the plain-backspace tap; per-key opt-out (`backspace_swipe_tracker.dart:9-45`).

### 3.7 Sensors and emulated devices

- **Sensors (hardware, installed once per keymap; behavior per layer in `sensorBindings`):**
  `TouchpadSensor` (tapTimeout 180 ms, landingGrace 35 ms, drag-lock, 3-finger drag, edge/clickpad…),
  `JoystickSensor`, `PointingStickSensor` (pulsed repeat 350→40 ms), `DPadSensor`, `TriggerSensor`,
  `WheelSensor` (detent 12 px), `RotaryEncoderSensor` (24 detents/turn), sealed `ValueSensor` →
  `KnobSensor`/`SliderSensor`, `RadialMenuSensor` (`keyboard_sensor.dart:96-964`; engine map
  `sensor_engine_host.dart:200-241`).
- **Binding families:** `none` (blocks lower layers), `StepBinding(inc, dec)`, `DirectionBinding`
  (8-way + repeat; presets arrows/wasd/hat), `MotionBinding` (`.mouse/.scroll/.leftStick/.rightStick/
  .axes/.axis/…`), `RadialMenuBinding` (1–8 items), `TouchpadBinding` (motion, 1/2/3-finger buttons,
  zoom, rotate, swipes, pinch…). Adjacent layers *merge* same-kind Direction/Touchpad bindings per
  part (`over()`); different kind stops the merge (`sensor_binding.dart:49-521`;
  `layered_keyboard_controller.dart:250-280`). Support matrix is validated at keymap construction.
- **`pressKey`** (joystick centre, stick click, DPad centre, trigger past threshold, encoder push)
  names an ordinary `KeyBinding` id resolved top-down with transparent fallthrough, and goes through
  `SensorKeyPress` → controller "like a key" — so hold-tap/layers/device keys work under a sensor
  switch (`sensor_key_press.dart:9-13`).
- **Held-touch rule:** engine `canSwitch(from,to)` (default false = keep the binding the touch began
  with) decides whether a held touch may follow a layer change — Wheel/DPad/Rotary always, Joystick
  Direction→Direction only, PointingStick mouse↔scroll or Direction→Direction, Touchpad unless
  either side is multiTouch (`sensor_engine.dart:192-227` and engine overrides).
- **Devices:** output routing `KeyboardOutput{textInput, emulatedDevices, both}`; explicit device
  actions bypass routing. `ConsumerKeys` are real HID Consumer-page usages (mute, vol±, play/pause,
  scan next/prev, stop, brightness±, back, home — `emulated_key.dart:10-49`); `SystemKeys` power/
  sleep/wake (`:55-64`). Mouse: 5 buttons, 3–5 configurable, optional horizontal wheel
  (`emulated_mouse.dart:5-51`). Gamepad: full button set + 8-way SOCD-cancelled hat; stick/trigger/aux
  motion only via sensor `MotionBinding`s (`emulated_gamepad.dart:13-147`). **Wheel/motion as key
  actions: none.** Deep engine curves in `lib/src/devices/engines/` were inventoried by name only
  (ours.md §8–9 gaps).

### 3.8 Confirmed absences (exhaustive term search over `lib/`, README, example)

Combos (input chords), tap-dance, leader key, input sequences, key overrides, auto-shift, caps word,
sticky/one-shot modifiers as an action, unicode input modes/UCIS, quick-tap, repeat-last-key,
retro-tap, require-prior-idle, hold-tap flavors — **zero hits** for every term in core and example
(ours.md §11). Nearest neighbours that must not be mistaken for these: `keyChord` (output chord),
`MultiTapAction` (character cycling), `macroSequence` (output sequence), `shiftedAction` (per-key
Shift substitution), one-shot Shift consumption + `latchModifiers` (emergent sticky). Caveat carried
from the audit: absence rests on term search plus full reads of the sealed action hierarchy; an
exotic spelling containing none of the searched terms cannot be 100% excluded (ours.md §11 gaps).

---

## 4. Parity table

**Ours:** ✅ Implemented · 🟡 Partial/divergent · ❌ Absent. "Firmware" column says who has it, briefly;
§2 has the parameters.

| Feature | ZMK / QMK / Kanata (who has it, briefly) | Ours | Notes (semantic differences that matter) |
| --- | --- | --- | --- |
| Layers: momentary (`&mo`/`MO`) | All three; Kanata `layer-while-held` (+ alias `layer-toggle`) | ✅ `layerMomentary` | Push on press, pop on release, deduped by key identity; also reachable as hold-tap hold. Stack order is fixed (see next rows) rather than pure numeric order |
| Layers: toggle (`&tog`/`TG`) | All three (ZMK custom on/off variants exist; Kanata's `layer-toggle` is a misleading alias for *momentary*) | ✅ `layerToggle` | Toggle membership; special case: toggling current non-default base resets base to default. No on-only/off-only variants |
| Layers: to (`&to`/`TO`/`layer-switch`) | All three; QMK `TO` fires on keydown; ZMK `&to` keeps default; Kanata `layer-switch` sets permanent base | ✅ `layerTo` | Sets base, clears toggled+sticky, leaves momentary stack alone — so a held momentary layer survives a `&to`. No persistent-default variant (QMK `PDF`); host store would be needed |
| Layers: one-shot/sticky layer (`&sl`/`OSL`/`one-shot`) | ZMK `&sl` (press-consumed, 1 s) · QMK `OSL` (held works, 5 s, tap-toggle lock, OS_ON/OFF/TOGG) · Kanata 4 end-condition variants | 🟡 `layerSticky` | Keep-list consumption, no timeout, tap-again disarms, no lock count. Full comparison §5.3 |
| Layers: layer-tap (`&lt`/`LT`) | All three (Kanata via tap-hold hold=`layer-while-held`) | ✅ `layerTap` (timeout flavor only) | Hold activates only after the full term (200 ms default); a second finger pressed inside the term does **not** get the layer — see §5.1. QMK/ZMK LT limit tap kc to basic codes; ours tap half is any action |
| Layers: layer+modifier (`LM`, ZMK macro pattern) | QMK `LM(layer,mod)` · ZMK via macro press+pause · Kanata `multi` | ❌ (partial via two keys) | One key cannot hold layer+modifier together: hold half is a single action; `MacroSequenceAction` hold plays once. `modTap`+`layerTap` need two keys |
| Transparent fallthrough (`&trans`/`KC_TRNS`/`_`) | All three, dense per-position layers; Kanata adds `use-defsrc` jump, `XX` block, sparse `deflayermap` wildcards | 🟡 `transparent()` (+ `noop()`) | Explicit-only fallthrough; unbound slot = blank (not fallthrough, not even a key). Position-based via `auto:row:col`, or `KeyId`-based first-real-in-reading-order. Only top layer's transparents resolve. §5.5 |
| Conditional layers | ZMK (general, cascading, then-layer owned) · QMK tri-layer only (fixed 3-layer) · Kanata: none documented as such (use `switch` on `(layer …)`) | ✅ `ConditionalLayer` | AND-only `ifLayers`, fixed-point closure (chains like ZMK); empty set never fires; no negation/timeout. Then-layer is *not* owned/exclusive as in ZMK — other activations are not overridden |
| Hold-tap flavors | ZMK 4 flavors · QMK 3-mode ladder · Kanata variant family (press/release/keys/order/opposite-hand…) | 🟡 tap-preferred equivalent only | Effective flavor = ZMK `tap-preferred` / QMK default. `hold-preferred`, `balanced`, `tap-unless-interrupted`, PermissiveHold-as-interrupt, release-order, key-list and handedness variants all absent. §5.1 |
| Hold-tap parameters | ZMK: term, quick-tap, require-prior-idle, retro, hold-while-undecided(+linger), positional triggers · QMK: per-key term, dynamic term, quick-tap-term, retro+neutralizer, Flow/Chordal/Speculative · Kanata: tap-repress-timeout, prior-idle (global+per-action), concurrent-tap-hold | 🟡 `tappingTerm` only (per-key + controller) | No quick-tap/repeat-window (double-tap Backspace repeat not expressible), no retro, no prior-idle fast-typing guard, no dynamic term, no speculative early-mod. §5.1 |
| Combos / chords (input) | ZMK combos (50 ms, any behavior, layer-scoped) · QMK combos (50 ms, longest-match, per-combo callbacks) · Kanata v1 labelled chords, v2 global physical chords, zippy output chords | ❌ Absent | `keyChord` emits simultaneous device keys; it cannot *detect* a chord. No buffering, longest-match, or subset fallback exists. §6 P2-8 |
| Tap-dance | ZMK (user nodes, interrupt-resolves-first) · QMK (`FN_ADVANCED` state machine, ≤3 default) · Kanata (+ eager variant) | ❌ Absent | `MultiTapAction` cycles characters of one list in the composer — one behavior, not per-count actions. §5.2 |
| Sticky / one-shot modifiers (`&sk`/`OSM`) | ZMK `&sk` (lazy, quick-release, ignore-modifiers, chaining) · QMK `OSM` (held works, 5 s, lock-by-taps) · Kanata `one-shot` on any action | ❌ Absent as action type | Emergent only: tap Shift consumed by next text key; `latchModifiers` keeps ModifierAction-originated Shift. No arm-for-next-key action for arbitrary modifiers, no timeout/lock/ignore-list. Non-text keys don't consume |
| Leader / interpreted sequences | QMK leader (≤5 keys, 300 ms) · Kanata `defseq`/`sldr` (1000 ms, 3 visibility modes, `O-(…)` groups) · ZMK: none (UCIS is QMK's unicode subsequence entry) | ❌ Absent | `macroSequence` is output-from-one-key. The visible touch equivalents (long-press alternates, layers) cover many use cases differently — §6 |
| Key overrides | QMK (mods+key rewrite, layer/neg-mod masks, no delay) · Kanata `defoverrides(v2)` (output-side rewrite, exclusions) · ZMK: none | ❌ Absent | Nearest: per-key `shiftedAction` (Shift only, text path, user-Shift only). No global (mods,key)→replacement map, no negative-mod ladder. §6 P0-2 |
| Fork / switch conditional actions | Kanata `fork` (output-mod branch) + `switch` (output/history/timing/input/layer/device/cmd conditions, break/fallthrough) · ZMK mod-morph is the narrow case · QMK: code callbacks (`process_record_user`) | ❌ Absent | `custom(id)` hands the decision to the host app — for host-state conditions that is arguably the right boundary; for *package-known* state (held mods, layers) there is no conditional action at all. §6 |
| Caps word | ZMK `&caps_word` (A–Z only, continue-list) · QMK (5 s idle, invert-on-shift, 3 activations) · Kanata `(caps-word ms)` (+custom lists) | ❌ Absent | Double-tap/long-press Shift gives Caps **Lock** (all-caps until toggled, incl. symbols via device path) — different end conditions and continued-casing rules |
| Auto-shift (+ retro shift, space cadet) | QMK only (175 ms hold-to-shift; Retro Shift for tap-holds; Space Cadet tap-shift=punct) | ❌ Absent | Auto-cap hint shifts sentence starts only. Deliberate-skip candidate for touch (§6): hold-to-shift collides with the 300 ms long-press alternates popup |
| Key repeat (hold-to-repeat) | OS/hardware repeat in firmware; QMK Auto-Shift repeat option; Kanata `allow-hardware-repeat` defcfg | ✅ (whitelist) | Backspace/arrows/Page±Space(trackpad-off) only; accelerating cadence; controller-level config. Characters/Enter/Tab/Home/End/DeleteWord never repeat |
| Repeat-last / alt-repeat | ZMK `&key_repeat` · QMK `QK_REP`/`QK_AREP` (remembered mods unioned/current mods; built-in reversal table) · Kanata `rpt` (key only) / `rpt-any` (action kept) | ❌ Absent | Holding a key repeats *itself*; nothing replays the last key/action after other keys intervene. §6 P2-7 |
| Macros & timing parameters | ZMK (wait 15/tap 30, mid-list overrides, press/release/tap modes, pause-for-release, ≤2 params) · Kanata (ms delays inline, `d:`/`u:`, cancel variants, repeat, ≤4 concurrent) · QMK (code-level `SEND_STRING`/callbacks per notes) | 🟡 `macro` + `macroSequence` | No wait/delay steps, no press/release-only steps, no pause-until-release, no cancel/repeat variants. Text path is instant-batch (better for text); device path fixed 10 ms/step. §5.4 |
| Mouse keys & acceleration | ZMK `&mkp`/`&mmv`/`&msc` + processors · QMK 5 curves, 8 buttons · Kanata interval/accel move+wheel, speed-multiplier keys | 🟡 buttons only (as keys) | `mouseButton` (5) ✅; move/scroll/accel/speed-keys only via sensors (`MotionBinding.mouse/scroll`, pointing-stick curves). No key that *moves* the cursor while held. Touch verdict in §6: mostly skip |
| Encoders / sensors | ZMK per-layer `sensor-bindings` (step CW/CCW, custom rotate) · QMK `encoder_map` CW/CCW keycode pairs · Kanata: none (mouse/gamepad as *inputs*, main-only gamepad) | ✅ `StepBinding` + 9 more sensor types | `WheelSensor`/`RotaryEncoderSensor` + `StepBinding` is the encoder analogue, resolved per layer with merge rules firmware lacks. Plus touchpad/joystick/stick/knob/slider/radial. Held-touch `canSwitch` has no firmware equivalent |
| Unicode input | ZMK: literal keycodes/Alt-code macro pattern · QMK modes+`UC/UM/UP`/UCIS (synthesized sequences) · Kanata `(unicode cp)` platform synthesis | 🟡 literal text only | Text path inserts any rune directly (superior — no mode machinery needed). Device path: unmappable rune fails the whole `macro`. No codepoint action, no OS-sequence synthesis, no shifted-pair map |
| Mod-morph | ZMK `&gresc`/custom (held-mods choose binding, morphed side strips mods) · QMK Grave Escape is the fixed special case · Kanata `fork`/output chords cover the shape | 🟡 `shiftedAction` only | Shift+key substitution exists per binding on the text path; GUI/Ctrl/Alt-conditioned morphing and mod-stripping do not. A mod-morph is really a 2-row key-override table (§6 P0-2) |
| Layer lock | QMK `QK_LLCK` (pin momentary layer; TO or re-tap unlocks; idle timeout option) · ZMK locking is narrower (a `&tog`/`&to`-activated layer can't be turned off by non-`&to`/`&tog`) | ❌ Absent | `layerToggle` achieves "stay on this layer" by tapping a toggle key instead of locking a held one — same end state, different gesture. No lock/unlock-by-originating-switch semantics |
| Tap-toggle (TT) | QMK `TT(layer)`: hold=MO, 5 taps=TG (needs Quick Tap) · one-shot tap-toggle lock (QMK 5) · ZMK n/a (custom toggle-mode is on/off-only) | ❌ Absent | `layerToggle` is a plain 1-tap toggle; there is no hold-or-N-taps dual behavior, and no tap-N-to-lock for sticky anything. Shift double-tap→Caps is the lone count-based tap-toggle in the package |
| Aliases / virtual keys / dynamic macros | Kanata `@alias`/`$var`/`deftemplate`, ≤767 virtual keys with on-press/release/idle triggers, tape + dynamic (record/play) macros · ZMK/QMK: named nodes / user code | 🟡 partial analogues | Dart constructors/consts = aliases; `custom(id)` + host state = a poor-man's virtual key; sensor `pressKey` by id = internal trigger. No named-key bus with idle triggers, no in-package macro recorder. §6: recorder is example-shaped |
| Key toggle (`&kt`) | ZMK only | ❌ (narrow equivalents) | Toggle exists for layers, Shift/Caps, modifiers (§3.2) but not for an arbitrary device/text keycode |
| Clipboard slots / cmd / push-msg | Kanata slots+cmd-set, `(cmd)`, `(push-msg)` · QMK/ZMK: none (keys only) | ❌ slots/cmd; ✅ plain clipboard | Cut/copy/paste/clear and the host `ClipboardPanelController` exist in core; numbered save/restore slots and shell-out actions do not (and `cmd` should stay out — §6 skips) |
| Consumer / system & transport keys | ZMK `&bt`/`&out`/`&rgb_ug`/`&bl`/`&sys_reset`/`&bootloader`/… · QMK hardware feature keys | 🟡 consumer/system ✅, transport ❌ | Real Consumer/System HID usages via `key()` ✅. Profiles/outputs/lighting/power/studio have no virtual analogue except `custom`/`dismiss` host actions — correctly out of scope (§6) |

---

## 5. Deep-dives: divergences that look equivalent but are not

### 5.1 Timeout-only hold-tap vs the three flavor systems

**Ours** (`key_press_session.dart:327-330,690-704`): a lone `Timer(tappingTerm)` (200 ms default).
Release before expiry ⇒ tap; expiry ⇒ hold. Nothing observes other fingers. In firmware vocabulary
this is exactly **ZMK `tap-preferred`** / **QMK default mode** / Kanata plain `tap-hold` — the
"irrelevant interrupt, time only" flavor. It is a legitimate flavor; it is just the *only* one.

What the other systems add, and what each would change on a touchscreen:

- **`hold-preferred`** (ZMK `&mt` default; QMK `HOLD_ON_OTHER_KEY_PRESS`; Kanata `tap-hold-press`):
  another key's *press* while undecided fires the hold immediately. Touch case: thumb on a
  layer-tap key, index finger taps a symbol 80 ms later. Firmware: layer/mod is active *before* the
  symbol resolves — the chord works. Ours: the symbol resolves on base layer (wrong layer), then at
  200 ms the layer pops on with nothing to type on it; releasing the thumb early instead taps the
  layer-tap's tap half *after* the symbol. This is the single most likely "my ZMK keymap feels broken"
  report.
- **`balanced` / PermissiveHold** (ZMK `balanced`; QMK `PERMISSIVE_HOLD`; Kanata `tap-hold-release`):
  hold fires when the interrupting key is pressed **and released** (ABBA), not on a roll (ABAB — QMK
  explicitly distinguishes nested tap from roll). Firmware can buffer the interrupting key and replay
  it after the mod/layer is down. Ours has no buffer and no cross-key observation, so balanced
  semantics cannot be faked by a timer tweak — it needs `KeyPressOwner`-level coordination (§6 P0-1).
- **`tap-unless-interrupted`** (ZMK only): hold *only* if interrupted; a lone long hold resolves as
  **tap held down** — deliberately inverted term logic. Niche, but unrepresentable today.
- **The parameter layer** matters as much as flavors: ZMK/QMK `require-prior-idle` (≈125 ms example)
  makes a hold-tap pressed right after a letter resolve instantly as tap — the standard fast-typing
  guard without which home-row mods misfire constantly. QMK's 2025 refinements compose on top:
  Flow Tap (fast-typing ⇒ instant tap), Chordal Hold (same-hand chord ⇒ tap — needs hand geometry
  firmware layouts have and touch layouts only approximately do), Speculative Hold (apply the mod
  *now*, cancel if it settles as tap — the analogue of ZMK `hold-while-undecided`). Ours has none of
  these; it also has no `quick-tap` window, so "tap Backspace, then hold to repeat it" — a common
  firmware idiom for dual-role Backspace — is inexpressible (hold-repeat of the *same* key still
  works for plain Backspace via the repeat whitelist, but not for a hold-tap Backspace).

Net: ours is a correct implementation of *one* flavor with *one* parameter, presented under the
generic name `holdTap`. The flavor is the safest one (no misfires from rolls, no buffering latency),
which is a defensible touch default — but it should be named and exposed as a choice, not mistaken
for the whole system (§6 P0-1).

### 5.2 Multi-tap character cycling vs tap-dance

These share the word "tap" and nothing else:

| | Ours: `MultiTapAction` (composer stage) | Firmware tap-dance (ZMK/QMK/Kanata) |
| --- | --- | --- |
| Where it lives | `InputComposer` **after** the controller has already emitted a character event | `KeyPressSession`-level decision, *before* any output |
| What repeats choose | Next **character** from one list, by replacing the pending letter in place (composing range) | A whole **action** from a per-count list (`bindings[count-1]`) |
| Intermediate output | Every press visibly types & replaces (phone-keypad model); settles on timeout/other key/ArrowRight/Backspace | Nothing is emitted until resolution (term expiry, interrupt, or max count); then the chosen action fires once |
| Case | Frozen from the first press; later Shift ignored | Whatever the chosen action says; a modifier result can stay down while the dance key is held (ZMK) |
| Device output | Types the **last** character (host can't un-type) | The chosen action, including device keys/layers |
| Failure it solves | One physical key, many letters (`2`→a/b/c) | One key, many *behaviors* (`,` / `?` / layer / double-tap-hold…) |

Consequences: (1) firmware recipes like "double-tap `,` = `?`, triple-tap = go to layers" are
inexpressible — and the package's *own* double-tap behaviors (Shift→Caps at 300 ms, double-space
period at 300 ms) already occupy the multi-tap window for those keys. (2) Conversely, tap-dance as
firmware defines it is a **bad** fit for frequent letters: QMK's docs warn it cannot mimic
PermissiveHold and document a "double-single-tap" escape hatch just to type `ff` in "buffer" —
ours' replace-in-place cycling is the better letter mechanism. (3) The closest firmware cousin to
ours is Kanata's `tap-dance-eager` (activate every action in sequence, backtracking with bspc
macros) — ours does the same replace-without-backspace trick, but only for characters, only in the
composer, and only against text the stage itself inserted. A real tap-dance (§6 P1-4) must therefore
be a *session* feature with its own conflict rules against multi-tap, long-press alternates (300 ms),
and the Shift double-tap window — not a composer tweak.

### 5.3 Our one-shot layer (keep-list) vs ZMK `&sl` / QMK `OSL` / Kanata `one-shot`

All four latch a layer for "one more key", but the latch **end conditions** differ in ways users feel:

- **ZMK `&sl`**: sticky engine with quick-release — the layer drops the instant another key is
  *pressed* (so `&sl 1` → `&sk LSHIFT` on layer 1 → `&kp A` on base composes Shift+A); 1000 ms
  autonomous timeout.
- **QMK `OSL`**: while *held* it behaves like `MO`; tapped, it stays until the next key press, with a
  5000 ms timeout, tap-N-times-to-lock, and global on/off/toggle switches.
- **Kanata `one-shot-*`**: four explicit end variants (end on next press / next release / either, or
  re-press cancels), overlapping one-shots combine and reset the timeout, first activation wins the
  end-variant, and `(one-shot-pause-processing)` exists precisely because virtual-key side effects
  kept eating the one-shot.
- **Ours `layerSticky`**: tap toggles it (tap again disarms — a *toggle*, which none of the firmware
  versions quite is); it is consumed after the next tap **unless** that tap is in a 10-entry keep-list
  (Shift/Caps/Modifier/all layer actions/Transparent/panels/Noop); device-output consumption happens
  on *release*, recorded per press; no timeout, no lock count, no held-equals-momentary behavior
  documented.

Practical divergences: (a) `sticky-layer → tap Shift → tap A` works in ours (Shift is keep-listed)
and in ZMK (different mechanism: quick-release-on-press still lets the sticky *modifier* arm) — but
`sticky-layer → open a panel → tap a layer key → tap A` also keeps it alive in ours, where firmware
would have consumed it long before. The keep-list is a superset of "the next key" — it is really
"the next *content* key, as we define content", with panels and layer keys defined as non-content.
That is a reasonable touch choice (panels are chrome, not typing), but it means the layer can outlive
its welcome if the user wanders through panels. (b) No timeout means a forgotten sticky layer (tapped
accidentally, then pocketed) persists until the next content tap or a `layerTo` — firmware's 1–5 s
timeout is a safety property ours lacks. (c) Because consumption is tap-based, multi-finger
simultaneous taps during a sticky layer depend on tap *ordering* across sessions — the same
cross-pointer blindness as §5.1.

### 5.4 Macros without timing parameters vs ZMK/QMK macro systems

Ours has two macro forms and a fixed cadence: text = atomic batch, devices = 10 ms (`minimumTapDuration`)
per step, recursion flattened to depth 16 with the origin layer preserved. Firmware macro systems are
**timed, modal languages**:

- ZMK: per-step mode (`&macro_tap` press+release / `&macro_press` / `&macro_release`, switchable
  mid-list), global `wait-ms` 15 / `tap-ms` 30 with mid-list overrides, `&macro_pause_for_release`
  (press layer+mod, wait until the macro key itself releases, release both — the only way ZMK spells
  `LM`), up to 2 forwarded parameters, documented ≥30–40 ms waits to stop BLE HID grouping from
  reordering quick sequences.
- Kanata: bare numbers are ms delays inline (with digit keys needing aliases/`Digit0…` spelling),
  `d:`/`u:` down/up-only steps that outlive the macro, release-cancel / cancel-on-press / repeat
  variants, ≤4 concurrent macros, documented paste delays (20 ms/300 ms) because clipboard
  propagation is slow.
- QMK (per the notes): macros are user C code (`SEND_STRING`, `process_record_user`, combo
  dictionaries) — maximally powerful, no declarative timing language to port.

What this costs ours: sequences that must *breathe* — Alt-Tab switching (press Alt, tap Tab N times,
release Alt: needs press-only + release-only steps 800 ms apart), Unicode-via-Alt-code entry,
paste-after-clipboard-set, "open app then type" — cannot be expressed; on the device path they'd run
at 10 ms/step with no way to insert a settle. The `&lm` pattern (one key = held layer+modifier) is
also impossible (§4, LM row), because even a macroSequence hold fires once and lets go. The honest
counterweight: on the **text** path ours is *better* than firmware — one field update, formatters and
callbacks run, no HOST-side race at all. Timed macros are therefore a device-path feature (§6 P1-6),
and the API should say so instead of pretending one model serves both.

### 5.5 Unbound-slot = blank vs the fallthrough conventions

Firmware keymaps are **dense**: every layer has a binding for every position, so "what happens here"
is always defined (`&trans`/`KC_TRNS` = look below, `&none`/`KC_NO` = block). Kanata keeps the dense
positional model for `deflayer` but adds a sparse `deflayermap` where unmapped keys are *implicitly*
transparent, `_` steps down one layer, `use-defsrc` jumps to the source key, and `XX` blocks —
four distinguishable "no explicit binding" outcomes.

Ours is **layout-driven and sparse**: the top layer's layout defines which slots exist at all. A slot
with no binding in the top layer is empty space — not a key, not a fallthrough, not a block (there is
nothing to touch). Fallthrough happens only when a *present* key is explicitly `transparent()`:
position-based (`auto:row:col`, splits `:<part>`) it resolves to the same slot below; `KeyId`-based
it takes the first real key with that id in reading order of each lower layer (first duplicate wins);
nowhere ⇒ `noop`. Only the top layer's transparent bindings are resolved.

Translation hazards when porting a firmware keymap:

1. **Omitting a binding changes meaning.** In ZMK/QMK dense layers, omitting is impossible — you
   write `&trans`/`KC_TRNS` to fall through and `&none` to block. In ours, writing nothing (or a
   layout without that slot) makes the key *not exist* on that layer — visually blank and
   untouchable, which matches neither `&trans` (shows the lower key) nor `&none` (shows a dead key).
   Rows-built layouts partially hide this (slots are generated), but hand-built layouts must author
   `transparent()` deliberately per key.
2. **`KeyId` transparency is order-based, not position-based.** Firmware fallthrough is same-position
   by definition. Ours' id-based search ("first real key with this id in reading order") exists so a
   `space`/`shift`/`backspace` key can survive layouts of different shapes — a genuinely touch-shaped
   idea (layers may have different geometry) — but duplicate ids resolve by reading order, so a
   firmware-style same-position expectation silently picks a neighbour. When ids are unique per
   layout the two models coincide; the divergence only bites with duplicates or reshaped layers.
3. **One level of resolution.** Firmware `&trans` chains naturally (each layer's binding is consulted
   in turn). Ours resolves only the top layer's transparents, then hands the found key over — if that
   key is itself transparent in its layer, the `KeyId` redirect rule (`ours.md §3`) is the only chain.
   Porting deeply-stacked `&trans` columns needs testing, not assumption.

Verdict: the model is coherent and touch-appropriate (variable layer geometry is a feature firmware
can't have), but it is *not* "ZMK layers with different syntax" — §6 recommends documenting it as a
first-class convention with a porting checklist rather than bending it toward firmware density.

---

## 6. Prioritized recommendations

Ranking criterion: **touch-UX value ÷ implementation cost/risk**, judged for a text-first virtual
keyboard. Everything marked "core" is sketched against the existing seams: `KeyPressOwner`/
`KeyPressSession` (gestures), `LayeredKeyboardController` (layer resolution, modifier consumption),
`SensorKeyPress` (sensor twin of the session), and `InputComposer` stages (macro → multi-tap → word →
double-space → auto-cap).

### 6.1 Ranking summary

| # | Feature | Home | Value | Cost | Headline risk |
| --- | --- | --- | --- | --- | --- |
| P0-1 | Hold-tap flavors (`hold-preferred`, `balanced`) + `requirePriorIdle` | Core | **High** — makes rolled chords/layer-taps work two-thumb | Medium | Cross-pointer ordering; conflicts with long-press popup & slide-down |
| P0-2 | Key overrides / mod-morph as one controller rewrite table | Core | **High** — Shift/Ctrl+key ladders, `&gresc`, firmware's most portable QMK idea | Low–Med | Consumption semantics (sticky layer/shift) vs replaced action |
| P1-3 | Caps word (composer stage + device-path shift injection) | Core | Medium-High — acronyms without stuck Caps Lock | Low | Interplay with multi-tap frozen case & auto-cap hint |
| P1-4 | Tap-dance (opt-in, per-count actions) | Core (opt-in) | Medium — punct/symbol keys without layers | Medium | Tap latency on participating keys; steals Shift-double-tap & double-space windows |
| P1-5 | One-shot/sticky modifier action (formalize existing behavior) | Core | Medium — one-handed Ctrl/Alt chords; accessibility | Low–Med | Overlap with `ModifierAction` toggle & `latchModifiers` must be specified once |
| P1-6 | Macro timing: delay steps + per-macro wait/tap + press/release-only steps (device path) | Core | Medium — Alt-Tab, paste-after-set, `LM` pattern | Low–Med | Scheduler ownership vs repeat/long-press timers; text path must stay atomic |
| P2-7 | Repeat-last (+ optional alt-repeat table in example) | Core | Low-Med — re-send last word/emoji/arrow | Low | What counts as "last" (multi-tap? device chords? layers?) must be pinned |
| P2-8 | Combos (participation-scoped, opt-in per keymap) | Core hook, example-first recipes | Medium *if* two-thumb chords are a goal | **High** | Typing latency & misfires; slide/trackpad/repeat interplay |
| P2-9 | `unicode(codepoint)` action (text trivial; device via synthesized sequence) | Core (after P1-6) | Low-Med — mostly covered by literal strings today | Med (device half) | OS sequence differences; needs P1-6 delays |
| P2-10 | Layer tap-toggle (TT) / layer lock | Example-first / defer | Low — `layerToggle` already pins a layer | Med | Users stranded on layers; needs visual affordance |
| — | Leader/sequences, dynamic-macro recorder, zippy expansion, host-state fork/switch, auto-shift experiments, mouse speed keys | **Example** | Varies | — | Invisible-state UX belongs in app-controlled examples, not defaults |
| — | Flow/Chordal/Speculative/positional handedness, auto-shift in core, `cmd`/shell actions, firmware transport (BT/RGB/power/studio), mouse-curve key actions, UCIS/mode-cycling, QMK raw HID | **Skip deliberately** | — | — | Reasons in §6.4 |

### 6.2 Core additions (sketches)

**P0-1 — Hold-tap flavors + require-prior-idle.** Add `HoldTapFlavor {tapPreferred (default, today's
behavior), holdPreferred, balanced}` to `HoldTapAction` (and a controller default), preserving
`tappingTerm` semantics. Implementation: `KeyPressOwner` (today a per-pointer map,
`key_press_owner.dart:7-91`) gains a pending-hold-tap registry — when any session sees a *down*,
pending `holdPreferred` sessions activate their hold *before* the new key's tap is dispatched to the
controller; `balanced` activates on the interrupting key's *up* while the hold-tap is still down.
`requirePriorIdleMs` (nullable, per action) checks the owner's last-non-modifier-down timestamp at
press and resolves tap immediately. Mirror everything in `SensorKeyPress` or the sensor twin will
drift (it duplicates the timer today). *Risks, in order:* (1) **ordering** — activating a layer/mod
must happen before the interrupting key resolves, which means the owner, not the session, must
sequence dispatch; a second finger already sliding (slide-down alternates are excluded for HoldTap
keys today — keep that exclusion for flavor activation too) must not count as an "interrupt press"
after its slide threshold. (2) **Timer collisions** — `tappingTerm` 200 ms vs long-press alternates
300 ms vs Shift long-press 600 ms: a flavor-activated hold must suppress the alternate popup, and
tests should pin what a hold-tap key *with alternates* does under each flavor. (3) **Balanced
honesty** — firmware balanced *buffers* the interrupting key; on touch the finger is already down on
a real keycap, so true balanced needs a replay queue. Ship `holdPreferred` first (no queue needed),
then `balanced` only with the queue — or document balanced-touch as "hold activates on interrupt
release; the interrupt itself already emitted" and name it differently. Deferred on purpose: retro-tap,
quick-tap, positional triggers, Flow/Chordal/Speculative (§6.4).

**P0-2 — One rewrite table for overrides + mod-morph.** Add `KeyOverrideRule {requiredModifiers,
forbiddenModifiers, layers?, match (action type / KeyId / keycode), replacement}` evaluated in the
controller at tap dispatch (next to `shiftedAction` handling, `key_binding.dart:719-749`), using
`activeModifiers` + held modifiers + active layer names. Priority must be specified once:
override > `shiftedAction` > base binding; consumption (sticky layer keep-list, one-shot Shift,
`latchModifiers`) is computed from the *replacement*, and that sentence goes in the docs. Mod-morph
is then just a 2-row table (mods present ⇒ morphed, mods stripped by replacement construction) —
do not add a separate `ModMorphAction` type; `&gresc` becomes a documented recipe. *Risks:* device
path mod-flashing when a rule drops a held mod (acceptable for emulated devices whose consumers are
in-app; note it), and rule-vs-rule priority when several match (use declaration order, first match —
and say the firmware notes could not verify QMK's multi-match priority, §7).

**P1-3 — Caps word.** A composer stage (after multi-tap, before word stage) with
`CapsWordConfig {mods = shift, continueKeys = alphanum + underscore/backspace/delete, idleTimeout =
5 s (QMK) / none}` following ZMK's shape (A–Z only; QMK's `-`→`_` continuation as an option).
State lives with the composer/`TextInputHandler` and resets on target change like the multi-tap
stage's `expectedValue` guard. Device path: controller injects the shift modifier for alphabetic
`key()` taps while active. *Risks:* multi-tap freezes case from its first press (`multi_tap_stage.dart:50-54`)
— decide whether caps-word re-cases a cycling letter (recommend: caps word wins, multi-tap inherits);
auto-cap hint must not fight it (`shiftFor` already returns null under Caps Lock — caps *word* needs
the same null); `shiftedAction` must not double-fire (automatic shift already excludes it — reuse
that flag).

**P1-4 — Tap-dance (opt-in).** New `TapDanceAction(List<KeyboardAction>, term)` handled in
`KeyPressSession`: count down/up cycles within term of *last press*; resolve on term expiry, on
interrupt (before the interrupting key dispatches — needs the same owner sequencing as P0-1), or
immediately at max count; a press-and-hold past term resolves as the current count's action held
(QMK double semantics). Opt-in per key only, and docs should steer it to punctuation/symbol keys,
never frequent letters (QMK's own warning). *Risks:* participating keys gain up-to-term latency —
unavoidable, so never default; collisions with Shift double-tap (300 ms), double-space period
(300 ms), multi-tap (1 s, text path: a tap-dance emitting characters must bypass or feed the
multi-tap stage — pick "feeds it as ordinary character events" and test), and repeat (a resolved
tap-dance result is not repeat-eligible unless its action is — the whitelist reads the *result*).
Kanata's eager variant can come later as a flag; skip it in v1.

**P1-5 — One-shot modifier, formalized.** Add `oneShotModifier(ModifierType, {timeout, tapToggleCount})`
as a distinct action rather than overloading `ModifierAction` (which means *toggle* and hosts may
rely on it). Semantics to pin in one place: tap arms the modifier (also combinable by tapping
several, ZMK-style chaining); consumed by the next *content* tap using the same content definition
as the sticky-layer keep-list (§5.3) — ideally one shared `isContentTap` predicate for both;
held-press behaves as a normal held modifier; N rapid taps latch (QMK model). *Risks:* three
overlapping systems (Shift tap-consumption, `latchModifiers`, sticky layer) must be documented as
one matrix or users will find emergent combinations; device chords (`keyChord` with mods) must
define whether they consume.

**P1-6 — Macro timing (device path).** Add a delay step (`KeyboardAction.delay(Duration)` or a
`MacroStep.delay` wrapper — action-shaped is more consistent with the sealed hierarchy) and optional
`waitMs`/`tapMs` on `MacroSequenceAction`; add press-only/release-only step variants for device
output. Text path ignores delays (documented: text edits are atomic batches, delays would only add
latency) — or, if a delay step appears on the text path, it is a no-op by definition. Playback moves
to the existing scheduler seam (`key_repeat_scheduler.dart` pattern) instead of fixed
`minimumTapDuration`; releasing the macro key mid-playback cancels (Kanata's
release-cancel as the default, documented). This unlocks the `LM` pattern (press layer+mod, pause
until release, release both) — implement pause-for-release as a step too, or the recipe stays
impossible. *Risks:* timer ownership vs key-repeat and long-press timers in the same session;
`minimumTapDuration` remains the floor per step so 0 ms waits don't produce zero-width device taps.

**P2-7 — Repeat-last.** Controller records the last *content* tap (action + modifiers active at tap,
excluding layer/panel/modifier taps themselves — QMK's tracking rules are the right default) and a
`repeatLast` action re-dispatches it through the normal text/device paths; alt-repeat (reversal
table) ships as an *example* table, not core data. Mods union with currently held mods (QMK), which
must be stated because ZMK's text ("last keycode") leaves it ambiguous (§7). *Risks:* multi-tap
letters (record the settled character, not the cycling key), `macro` strings (record as one unit),
and obscured fields (repeat must respect the same no-op rules copy/paste obey).

**P2-8 — Combos, participation-scoped.** If chords are wanted at all on touch, do **not** copy
firmware's "buffer every key for 50 ms" — letters must never wait. Instead: a keymap-level combo
table declares participating key ids/positions; the *owner* delays only participating keys up to
`comboTimeout` (default 50 ms); if the full set lands, members' sessions are cancelled before any
long-press/repeat/slide threshold and the combo action fires; on timeout, members replay in down
order (their sessions must be *created paused*, not resolved — this is the invasive part); longest
match wins; `slowRelease` mirrors ZMK. *Risks are the highest in this list:* slide-down (>16 px) or
trackpad activation on a member must cancel the combo and fall back to the gesture; two-thumb
ordinary typing with both thumbs on participating keys will misfire at rates firmware (10 fingers,
home row) never sees — hence example-first recipes and a loud "opt-in" label. This is a core *hook*
with example *content*, not a default feature.

**P2-9 — Unicode codepoint action.** Cheap on text (`CharacterAction` already proves runes work):
`unicode(codepoint)` inserts the rune. Device half needs P1-6: synthesize the OS sequence as a
generated `macroSequence` (Linux Ctrl+Shift+U…, Windows Alt+<numpad>, macOS hold-Alt) using the
host layout mapping, failing all-or-nothing like `macro` does today. Skip QMK's mode-cycling/
persistence/UCIS machinery — a Flutter host choosing an input method is an app setting, not a keymap
feature (§6.4).

**P2-10 — TT / layer lock: defer.** `layerToggle` already gives "pin this layer" with one tap; TT's
hold-is-momentary distinction and QMK Layer Lock's unlock-by-originating-switch are real but narrow,
and both risk stranding touch users on a layer without a clear visual state (the widget would need a
pinned-layer affordance first). Revisit only if example keymaps demonstrate demand.

### 6.3 Example-only (no core API needed, or hook already exists)

- **Leader/sequences:** implement as a `WordComposer`/composer wrapper in the example (precedent:
  `MathWordComposer`, `example/lib/math_word_composer.dart:74`). The invisible-recall UX is wrong as
  a core default when visible long-press alternates and layers exist; an example proves demand.
- **Dynamic macro recorder:** example app records resolved taps (better fidelity than Kanata's
  physical-input recording), persists via the existing `KeyboardDataStore`, plays back as
  `macroSequence`. Recording UX (start/stop/truncate/list) is app chrome, not package core.
- **Zippy-style text expansion:** a dictionary `WordComposer`/`SuggestionProvider` in the example
  (the core already ships the plug points and the suggestion strip). Kanata's eager-backspace output
  model doesn't map onto composing text; abbreviation expansion at the word stage does.
- **Host-state fork/switch:** conditions the package cannot know (active app, field type beyond
  `allowsWordWork`, OS state) belong behind `custom(id)` in the example app, which already owns the
  host side. Core should only grow conditions over state it owns (P0-2 covers mods/layers).
- **Alt-repeat tables, mod-morph/override ladders, auto-shift prototypes, mouse speed-multiplier
  recipes** (via sensor `pressKey`/`StepBinding`): example keymaps over P0-2/P2-7 hooks.

### 6.4 Deliberately skipped (with reasons)

| Skipped | Reason |
| --- | --- |
| Auto-shift in core | "Hold a letter slightly longer" has no distinct touch gesture: it collides head-on with the 300 ms long-press alternates popup and with key-repeat (300 ms initial). The auto-cap hint already covers the common case (sentence starts). Prototype in the example only if demand appears |
| Flow Tap, Chordal Hold, Speculative Hold, positional hold-triggers, `defhands` handedness | All presuppose a physical home row and hand geometry. Touch has no home row; left/right half *could* proxy handedness, but multi-modal (phone/tablet/trackpad) layouts make it fragile. Speculative Hold's problem (lone-mod OS flicker) mostly doesn't exist for text emitters. Revisit only for the *device* path if mod-tap lag is ever reported there |
| `tap-unless-interrupted`, release-order tap-hold, key-list tap-holds | Narrow firmware idioms; each adds a decision mode to test against slide/trackpad/long-press. Add only behind P0-1 if a concrete keymap needs one |
| Full Kanata `switch` (history/timing/device/cmd conditions) | The package knows layers/mods/time-since-key; history windows, device ids and shell exit codes are host/app state (and `cmd` is a security surface a keyboard package should not grow). P0-2 + `custom` cover the legitimate core |
| `(cmd …)`, `push-msg`, `arbitrary-code`, QMK raw HID | Arbitrary command execution from a keymap is out of scope for a UI package; HID egress is already declared a separate planned sibling package (README) |
| Mouse-curve *key* actions (QMK's five curves, ZMK processors, Kanata accel move/wheel) | A finger is already the pointing device; cursor keys would fight the spacebar trackpad. Sensors already provide mouse/scroll motion with curves. Nothing to add as keys |
| UCIS, unicode mode cycling/persistence, QMK unicode songs | Text-first package inserts runes directly; input-method selection is a host setting. Only P2-9's device-path synthesis is worth having |
| Firmware transport/lighting/power (`&bt`, `&out`, `&rgb_ug`, `&bl`, `&ext_power`, `&soft_off`, `&sys_reset`, `&bootloader`, `&studio_unlock`, VIA-style live remap) | No virtual analogue; host apps rebuild keymaps in Dart and persist via `KeyboardDataStore`. `custom`/`dismiss` are the seams |
| Tap-dance on frequent letters; leader on frequent letters | Both add resolution latency or invisible state to the hottest keys. Documented anti-pattern in QMK's own tap-dance docs |
| Kanata v1 chord decomposition semantics, zippy follow-chords, QMK combo callback zoo (`COMBO_PROCESS_KEY_*`, per-combo must-hold/tap/order matrices) | Each firmware's chord system has documented inconsistencies (Kanata v1) or unverified defaults (QMK must-press-in-order conflict, §7). P2-8 takes the smallest coherent subset (timeout, longest-match, slow-release) and no more |

### 6.5 Documentation debt worth paying regardless of code

1. **Name the flavor:** docs should state "`HoldTapAction` currently implements the tap-preferred /
   QMK-default decision: time-only" so ZMK users don't discover §5.1 by accident.
2. **Porting checklist for §5.5:** dense → sparse conversion (`&trans` must be authored, `&none`
   becomes an absent slot or an explicit dead key), `KeyId` uniqueness requirement, one-level
   transparent resolution.
3. **Consumption matrix:** sticky layer keep-list × Shift consumption × `latchModifiers` × device
   taps, as one table (P1-5 makes this unavoidable; writing it now is free).

---

## 7. Open questions — unverified items carried over from the notes

These are **not** answered here; the notes flag them as gaps, and any implementation touching them
must verify against firmware source/docs first. Grouped by source.

**ZMK** (zmk.md): whether a held key's binding is re-resolved if layers change mid-press, and the
exact "consume vs pass" list beyond `&trans`/`&none`; release ordering when two held keys send the
same keycode; whether `&tog`/`&to` act on press only (implied, not stated); locking interaction with
`&sl` expiry and conditional layers; balanced flavor's exact firing instant (interrupting *release*
is inferred); `tap-unless-interrupted` interplay with quick-tap/retro-tap; precedence among
quick-tap / require-prior-idle / positional triggers; combo subset fallback on timeout (inferred)
and ordering when a longer combo supersedes a fired shorter one mid-timeout — **no long-press combo
exists** in current combo/config pages (absence verified there, not merely unfound); `&key_repeat`'s
press/release pairing and whether applied modifiers are included (current page says "last keycode";
modifier inclusion rests on a 2022 changelog); caps-word continuing on modifier keys (inferred from
"non-modifier" wording); mod-morph decision instant (press-time inferred); mouse acceleration
curve formulas for exponents 1 vs 2; `&zip_temp_layer`'s `require-prior-idle-ms`/
`excluded-positions` (seen only via search snippet, not fetched in full); `&mxy` (treated as
absent/legacy — unverified); whether macros without `&macro_pause_for_release` are fire-and-forget
(implied by the queue model); macro × hold-tap interruption; two conditional rules sharing one
`then-layer`; parameter lists for `&bl`, `&ext_power`, `&soft_off`, `&studio_unlock` (names only —
pages not fetched); exact v0.3-vs-main behavior diffs (no v0.4 notes found); tap-only combos inside
hold-tap remain *planned* (Feb 2025), not shipped semantics.

**QMK** (qmk.md): the precise "next key" definition that consumes `OSL`/`OSM` (which key types
count); `COMBO_TERM_PER_COMBO` sibling `COMBO_MUST_PRESS_IN_ORDER_PER_COMBO` default is documented
as **true** in the per-combo table but the global flag defaults off — a contradiction to resolve in
code before relying on either; `COMBO_PROCESS_KEY_EVENTS` (from the audit brief) was **not found** —
documented hooks are `COMBO_PROCESS_KEY_RELEASE`/`_REPRESS`; whether an unmatched leader sequence
emits anything (swallowed vs passed through — not stated); key-override priority when multiple
rules match simultaneously (array order implied by examples only); a QMK feature named "space
saver" (not found — the implementable analogue is dual-role space via LT/MT); Raw HID semantics
(page not fetched in that pass); BSD unicode mode (explicitly "not implemented"); exact release
dates/versions for Chordal Hold, Flow Tap, mouse Inertia and the per-combo options (not stated on
their doc pages; only Speculative Hold's 2025-11-30 core release is externally dated).

**Kanata** (kanata.md): no documented `layer-opens` action exists under that name; ZMK names
`flavor`, `holding-keys`, `ignore-modifiers`, `process-on-press`, `quick-tap-ms`, `tap-hold-eager`
do not exist in Kanata (semantics under those exact names unverifiable); exact priority ordering
among overlapping tap-hold triggers beyond require-prior-idle's documented firstness; one-shot
"ignore these modifiers" list and timeout-refresh rules beyond overlapped-reset (absent as
features under those names); the internal tick quantum (only implied ≈1 ms); v1 chord
decomposition release semantics (documented in prose only, called inconsistent by the guide
itself); whether sequences have an undocumented cancel key in source (docs-level "none" only);
total precedence among `defoverrides(v2)` vs sequences/zippychord (output-side) vs chords-v2 —
only local statements exist; an `adv-hotkeys` feature (not found; closest mechanisms are
overrides/`switch`/`cmd`); per-platform unicode success matrix (documented only qualitatively —
"may be broken entirely" on Wayland); mouse accel integration/tick and diagonal normalization;
**all main-only items** (gamepad/`defgamepad`, `suppress-keys`, `zippy-change-config`,
`log-layer-changes-name-only`, `danger-tcp-allow-keylogging`, `windows-sync-keystates`) are
provisional until the next release after v1.12.0.

**Ours** (ours.md): the 43-vs-44 action-subclass count (direct count says 44 — see §3.1; treat the
audit figure as an off-by-one); absence claims rest on term search + full reads of the sealed
hierarchy (an exotic spelling containing none of the searched terms cannot be 100% excluded);
per-engine inner geometry and device-engine curves were sampled/inventoried by name, not exhaustively
transcribed; runtime behavior (web/desktop) was not exercised and tests/goldens were not re-run for
the audit — README-vs-code agreement is a source-level claim at HEAD `00fe873`.
