# QMK Firmware — key behavior/feature inventory (docs.qmk.fm, as of 2026) for a virtual on-screen keyboard

Scope note: hardware-only features (RGB, backlight, VIA flashing, splits, OLED, audio hardware) omitted except where they define user-visible key semantics. All defaults/constants below are from the live QMK docs fetched for this audit unless flagged as a gap.

## Mod-tap (MT/MOD_TAP) flavors, decision rules, timing constants, retro tap, per-key modular functions

### Takeaway
QMK tap-hold has three nested decision modes (default < PERMISSIVE_HOLD < HOLD_ON_OTHER_KEY_PRESS), a per-key/global tapping term, a quick-tap/auto-repeat term that replaced TAPPING_FORCE_HOLD in 2023, retro tapping, and very recent (2025) modifiers: Flow Tap, Chordal Hold, Speculative Hold. Events are *delayed* until the tap/hold decision settles.

### Cited Findings
- `MT(mod,kc)` = modifier when held, plain keycode when tapped; mods use `MOD_LCTL|MOD_LSFT|MOD_LALT|MOD_LGUI|MOD_R*|MOD_HYPR|MOD_MEH` and may be OR-combined; convenience shortcuts `LCTL_T/LSFT_T/LALT_T/LGUI_T/.../HYPR_T/MEH_T` exist for all left/right 1–4-mod combos — [Mod-Tap](https://docs.qmk.fm/mod_tap)
- MT tap keycode is limited to 8-bit Basic Keycodes (`<=0xFF`); if any right-hand mod is specified, *all* mods become right-handed (cannot mix L/R) — [Mod-Tap](https://docs.qmk.fm/mod_tap)
- Workaround for non-basic tap/hold (e.g. shifted `KC_DQUO`, `LT(0,KC_X)`→Ctrl+X on hold): intercept in `process_record_user` using `record->tap.count` — [Mod-Tap](https://docs.qmk.fm/mod_tap)
- `TAPPING_TERM` default **200ms**; `TAPPING_TERM_PER_KEY` + `uint16_t get_tapping_term(keycode, record)` for per-key terms, filterable by keycode range (`QK_MOD_TAP..QK_MOD_TAP_MAX`) or by mods (`QK_MOD_TAP_GET_MODS` etc.) — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- `DYNAMIC_TAPPING_TERM_ENABLE` adds runtime keys `DT_UP/DT_DOWN/DT_PRNT`, step `DYNAMIC_TAPPING_TERM_INCREMENT` default **5ms**, non-persistent across power loss; per-key functions must use variable `g_tapping_term` not the macro to see runtime changes — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Decision modes in increasing hold-preference: (1) default = hold only after tapping term, ignores interrupts; (2) `PERMISSIVE_HOLD` = also hold if another key is *tapped* (pressed+released, "nested" ABBA) within term, but not on "roll" (ABAB, other key still down when tap-hold released); (3) `HOLD_ON_OTHER_KEY_PRESS` = also hold immediately when another key is *pressed* within term (covers both nested and roll); HOLD_ON_OTHER_KEY_PRESS makes PERMISSIVE_HOLD unnoticeable — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Until decision completes (release, term expiry, or mode condition), key events are delayed/not sent to host; default mode delays longest — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Per-key variants for both modes: `PERMISSIVE_HOLD_PER_KEY`+`get_permissive_hold(kc,record)`, `HOLD_ON_OTHER_KEY_PRESS_PER_KEY`+`get_hold_on_other_key_press(kc,record)` — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- `QUICK_TAP_TERM` (default = `TAPPING_TERM`, capped at tapping term if set higher): tap-then-hold within this gap after release repeats the *tap* keycode (OS auto-repeat); `0` disables auto-repeat and forces hold on second press; also gates TT tap-toggle and One-Shot tap-toggle; per-key via `QUICK_TAP_TERM_PER_KEY`+`get_quick_tap_term` — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- `TAPPING_FORCE_HOLD` was **replaced by `QUICK_TAP_TERM`** (2023-02-26 changelog, PR #17007); `TAPPING_FORCE_HOLD_PER_KEY`/`get_tapping_force_hold()` deprecated in favor of `QUICK_TAP_TERM_PER_KEY`/`get_quick_tap_term()` returning 0 — [QMK Breaking Changes 2023-02-26](https://docs.qmk.fm/ChangeLog/20230226)
- `RETRO_TAPPING`: hold+release a dual-role key *without pressing another key* sends the tap keycode even past tapping term (otherwise hold+no-interrupt sends nothing); per-key `RETRO_TAPPING_PER_KEY`+`get_retro_tapping`; `DUMMY_MOD_NEUTRALIZER_KEYCODE` (basic HID only, e.g. `KC_RCTL`/`KC_F18`) + `MODS_TO_NEUTRALIZE` (default LAlt/LGUI) prevents the lone-mod press/release from falsely triggering OS tap-modifier actions — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Home-row-mods suggested starting config in docs: `TAPPING_TERM 250` + `PERMISSIVE_HOLD` + `CHORDAL_HOLD`, consider `FLOW_TAP_TERM 150` — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Flow Tap (`FLOW_TAP_TERM`, suggested 150ms): if a tap-hold key is pressed within the term of the previous key press *and* both tap keycodes are in {`KC_SPC`, `KC_A..KC_Z`, `KC_DOT`, `KC_COMM`, `KC_SCLN`, `KC_SLSH`} (default `is_flow_tap_key()`, also returns false while Ctrl/GUI/Alt mods active for hotkeys), settle immediately as *tap* (no lag); disabled while a tap-hold key is undecided so multiple mod-taps can chord; customizable via `is_flow_tap_key(keycode)` and/or `get_flow_tap_term(keycode,record,prev_keycode)` (0 = disabled, latter wins if both defined) — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Chordal Hold (`CHORDAL_HOLD`, intended with PERMISSIVE_HOLD or HOLD_ON_OTHER_KEY_PRESS): same-hand chord before term settles tap-hold as tapped; opposite-hand chord gets no new behavior (HOLD_ON_OTHER_KEY_PRESS settles held on other press, PERMISSIVE_HOLD on other release); no effect after term; combos exempt by default; multi same-side mods can combine for hotkeys (e.g. Ctrl+Shift+V from two right-hand mod-taps + left V); handedness from geometry default, or `chordal_hold_layout` char grid `'L'/'R'/'*'` (exempt), or keyboard.json `"hand"` (first layout only), or `chordal_hold_handedness(keypos)` (takes precedence over layout); per-chord override `get_chordal_hold(tap_hold_kc,tap_hold_rec,other_kc,other_rec)` with `get_chordal_hold_default()` fallback — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Speculative Hold (`SPECULATIVE_HOLD`): applies MT modifier *immediately on keydown* before decision settles (fixes Shift+click lag); if settled as tap, speculative mod is cancelled just before tap keycode is sent; does not change decision logic; **default applies only to Shift/Ctrl/Shift+Ctrl mod-taps**, override with `get_speculative_hold(kc,record)`; flashing-mods risk mitigated by `DUMMY_MOD_NEUTRALIZER_KEYCODE`; `SPECULATIVE_HOLD_ONE_KEY` restricts to when no mods already active; `SPECULATIVE_HOLD_FLOW_TERM <ms>` disables speculation if a key was pressed within that window — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Tap-hold options apply to MT, LT, TT, OSM/OSL, Swap Hands `SH_T/SH_TT`, but *not* to Tap Dance beyond the tapping term — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)

### Inferences
- For a virtual keyboard: the three-mode ladder + per-key term + quick-tap term are the portable core; Flow Tap/Chordal Hold/Speculative Hold are the 2025 home-row-mod refinements and map to "fast-typing force tap", "same-hand force tap", and "apply mod immediately, cancel if tap" — all implementable as a decision state machine on pointer down/up with a timer.
- Speculative Hold's "flashing mods" and retro-tap neutralizer exist because hosts/OSes react to lone modifier taps; a virtual keyboard emitting text events directly mostly avoids that host-visible side effect.

### Gaps
- No current-doc mention of `TAPPING_FORCE_HOLD` as a live option (only the 2023 changelog replacement above); treat it as removed/deprecated, not a 2026 flavor.

## Layer-tap (LT), MO/TG/TO/DF/LM/TT, tri-layer, layer lock

### Takeaway
Layers are a stack scanned top-down with `KC_TRNS` fall-through; LT/LM carry the same 8-bit tap-code and layers-0–15 limits as MT; TT is tap-toggle-count based and depends on Quick Tap; Layer Lock pins a momentarily-accessed layer; tri-layer is a single fixed 3-layer rule keyed off two momentary layers.

### Cited Findings
- Layer scan: highest active layer first, first non-`KC_TRNS` wins; multiple layers can be active simultaneously; momentary keys (MO/LM/TT/LT) should be left transparent on the target layer or they stop working — [Layers](https://docs.qmk.fm/feature_layers)
- `DF(layer)` switch default (base) layer, non-persistent; `PDF(layer)` persistent default across power loss; `MO(layer)` momentary while held; `TG(layer)` toggle; `TO(layer)` activate layer + deactivate all others except default, fires on keydown — [Layers](https://docs.qmk.fm/feature_layers)
- `LT(layer,kc)`: momentary layer when held, `kc` when tapped; layer limited 0–15, kc limited to Basic Keycodes (8-bit) — [Layers](https://docs.qmk.fm/feature_layers)
- `LM(layer,mod)`: MO + modifier(s) while held; mods use `MOD_*` prefix, OR-combinable; layers 0–15; any right-hand mod makes all mods right-handed (e.g. `MOD_RALT|MOD_LSFT` actually sends RAlt+RSft) — [Layers](https://docs.qmk.fm/feature_layers)
- `TT(layer)` tap-toggle: hold = momentary (like MO), repeated taps toggle like TG; default **5 taps** (`TAPPING_TOGGLE`, e.g. 2), requires Quick Tap enabled (`QUICK_TAP_TERM != 0` / per-key non-zero) — [Layers](https://docs.qmk.fm/feature_layers)
- Programmatic layer control: `layer_on/off/invert/move/or/and/xor/clear`, `default_layer_*`, `set_single_(persistent_)default_layer`, `update_tri_layer(x,y,z)`; callbacks `layer_state_set_kb/user`, `default_layer_state_set_kb/user`; checks `layer_state_is`, `get_highest_layer` — [Layers](https://docs.qmk.fm/feature_layers)
- Tri-layer (`TRI_LAYER_ENABLE=yes`): `TL_LOWR`/`TL_UPPR` momentarily enable lower/upper; both on ⇒ adjust layer on; defaults lower=1, upper=2, adjust=3 (`TRI_LAYER_*_LAYER` defines, non-consecutive ok); runtime setters `set_tri_layer_*` are **not persistent** across power loss — [Tri Layer](https://docs.qmk.fm/features/tri_layer)
- Layer Lock (`LAYER_LOCK_ENABLE=yes`, key `QK_LAYER_LOCK`/`QK_LLCK`): locks the highest active layer if it was reached via MO/LT/OSL/TT/LM (LM locks layer not mods); tap LLCK or the originating switch again to unlock; `TO(other)` unlocks; locking base layer has no effect; optional `LAYER_LOCK_IDLE_TIMEOUT` ms auto-unlock (example 60000); API `is_layer_locked/layer_lock_on/off/invert`, callback `layer_lock_set_user(locked_layers_bitfield)` — [Layer Lock](https://docs.qmk.fm/features/layer_lock)
- Layer Lock can be bound to an MT tap via intercepting `process_record_user` (`record->tap.count`) since `MT(mod,QK_LLCK)` is invalid (non-basic keycode) — [Layer Lock](https://docs.qmk.fm/features/layer_lock)

### Inferences
- For a virtual keyboard the layer *stack + transparent fall-through + default layer* is the essential model; MO/LT/TT/TG/TO/DF/LM are just different activation lifetimes (held / tap-hold / N-taps / toggle / exclusive-on-press / persistent-base / held+mods) over that stack.
- Layer Lock ≈ "pin the held layer so the thumb/pinky can release", directly implementable as a locked-bits overlay cleared by TO or by re-tapping the switch.

### Gaps
- None for these keycodes; persistence semantics of DF vs PDF assume EEPROM/flash on hardware — a virtual keyboard would need its own settings store analogue (not specified by QMK docs).

## One-shot layers/modifiers (OSL/OSM), timeouts, sticky keys (SK), key lock

### Takeaway
QMK has no `SK_` sticky keycode; its sticky equivalent *is* the one-shot family (docs explicitly call one-shot keys "usually called Sticky keys or Dead keys"), with a 5s timeout, N-tap lock, and on/off/toggle globals. Key Lock (`QK_LOCK`) is the distinct "hold next key until pressed again" feature.

### Cited Findings
- One-shot keys "remain active until the next key is pressed, then are released"; also work as normal modifiers while held; docs intro: "These keys are usually called 'Sticky keys' or 'Dead keys'" — [One Shot Keys](https://docs.qmk.fm/one_shot_keys)
- `OSM(mod)` uses `MOD_*` prefix; `OSL(layer)`; prebuilt `OS_LCTL/OS_LSFT/.../OS_HYPR` and right-hand equivalents for all single/pairs/triples/quad mods — [One Shot Keys](https://docs.qmk.fm/one_shot_keys)
- Globals: `OS_ON/OS_OFF/OS_TOGG` (`QK_ONE_SHOT_*`); when one-shot is OFF, `OSM()` behaves like a normal modifier and `OSL()` like `MO()` — [One Shot Keys](https://docs.qmk.fm/one_shot_keys)
- `ONESHOT_TIMEOUT` default **5000ms** before auto-release; `ONESHOT_TAP_TOGGLE` default **5** (example 5; tapping that many times in a short period locks the key until tapped again) — [One Shot Keys](https://docs.qmk.fm/one_shot_keys)
- QUICK_TAP_TERM timing also impacts One-Shot Tap Toggle (per tap-hold page) — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Callbacks `oneshot_mods_changed_user(mods)`, `oneshot_locked_mods_changed_user(mods)`, `oneshot_layer_changed_user(layer)` (+ `_kb` equivalents); imperative API `set_oneshot_layer/clear_oneshot_layer_state/reset_oneshot_layer`, `set_oneshot_mods/clear_oneshot_mods` for use from macros/tap-dance — [One Shot Keys](https://docs.qmk.fm/one_shot_keys)
- Key Lock (`KEY_LOCK_ENABLE=yes`, `QK_LOCK`): holds the *next* key pressed (standard action keys + one-shot mods only; excludes shifted/complex keycodes like `KC_LPRN` and other QMK specials) until that key is pressed again; layer switches do not cancel it; `cancel_key_lock()` cancels programmatically — [Key Lock](https://docs.qmk.fm/features/key_lock)

### Inferences
- Virtual-keyboard mapping: OSM/OSL = one-shot-modifier / one-shot-layer state cleared after the next non-modifier key (or after ONESHOT_TIMEOUT); tap-toggle count = "tap N times to lock the sticky"; Key Lock = lock-next-key toggle. A separate ZMK-style SK (sticky key that latches a single keycode) has no direct QMK keycode — closest are OSM (latches mods) and QK_LOCK (latches an arbitrary next basic key).

### Gaps
- No `SK_` / "Sticky Keys" feature page or keycode table found in current docs; equivalence rests on the one-shot page's own naming (cited above). Exact "next key" definition for OSL/OSM clearing (which key types count/consume) is not spelled out beyond "next key pressed" in the fetched page.

## Tap Dance

### Takeaway
Tap Dance is a separate, simpler tap-count machine (not governed by tap-hold modes): count taps within `TAPPING_TERM` of the last press, interrupt finishes the dance first, then the interrupting key is processed; custom callbacks give full single/double/hold/multiple-tap control.

### Cited Findings
- Enable `TAP_DANCE_ENABLE=yes` (~<1k firmware); actions: `ACTION_TAP_DANCE_DOUBLE(kc1,kc2)` (kc1 on single tap *and* press-and-hold, kc2 otherwise incl. tap-then-hold), `ACTION_TAP_DANCE_LAYER_MOVE(kc,layer)` (≈TO), `ACTION_TAP_DANCE_LAYER_TOGGLE(kc,layer)` (≈TG), `ACTION_TAP_DANCE_FN(fn)`, `ACTION_TAP_DANCE_FN_ADVANCED(on_each_tap,on_finished,on_reset)`, `ACTION_TAP_DANCE_FN_ADVANCED_WITH_RELEASE(...,on_each_release,...)` (release fn also fires after hold-past-term release) — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- Only Basic Keycodes supported in `ACTION_TAP_DANCE_DOUBLE`; custom keycodes unsupported there — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- Timing: `TAPPING_TERM` is max gap *between taps* (timer resets each press, so N taps can span >1 term total); example: term 175ms ⇒ double-tap Enter only if second tap lands <175ms after first, else two single taps — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- State given to callbacks: `count`, `pressed`, `interrupted`, `finished`; `on_each_tap` fires on every press (counter incremented, timer reset first); `on_dance_finished` fires on interrupt or term expiry (skipped if `finished` set); `on_reset` fires after finished-callback would have run and no sooner than key release; `reset_tap_dance(state)` ends immediately (skips finished, not reset) — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- Interruption semantics: a non-tap-dance key press finishes the active dance first and is enqueued; a different tap-dance key fires the old dance first; `tap_dance_task()` finishes dances on term expiry — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- Limit: only **3** simultaneous tap-dance keys by default; `TAP_DANCE_MAX_SIMULTANEOUS` (e.g. 5) raises it, later ones have no effect if exceeded — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- Quad-function pattern documented: distinguish single-tap/single-hold/double-tap/double-hold/double-single-tap/triple-tap/triple-hold from {count, interrupted, pressed}; "hold" occurs after term unless `interrupted` checks are removed for instant hold; double-single-tap case exists to type doubled letters ("buffer" → `ff`) without firing the double-tap action; docs warn tap-dance is poorly suited to frequent letters and cannot mimic PERMISSIVE_HOLD — [Tap Dance](https://docs.qmk.fm/features/tap_dance)
- Tap-dance can emulate MT/LT with non-basic tap codes (e.g. `(` tap / Alt hold) via FN_ADVANCED, but docs recommend intercepting a real MT/LT in `process_record_user` instead ("simpler and often superior", gets full tap-hold options) — [Tap Dance](https://docs.qmk.fm/features/tap_dance)

### Inferences
- Virtual keyboard: tap-dance = per-key tap counter with reset-on-interrupt ordering guarantee (dance result emitted *before* the interrupting key). The "double-single-tap" escape hatch is the key usability detail for letters.

### Gaps
- Tap Dance interaction with Chordal/Flow/Speculative/permissive modes: docs state tap-hold options (other than term) do not apply to Tap Dance — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold); no finer precedence table found.

## Combos

### Takeaway
Combos chord multiple keys within `COMBO_TERM` (default 50ms) into one action, with longest-match (larger chord wins over its subsets), a delay/buffer tradeoff, and extensive per-combo/global customization including must-hold/must-tap/strict-order and layer-reference remapping.

### Cited Findings
- Enable `COMBO_ENABLE=yes`; define key arrays terminated by `COMBO_END` + `combo_t key_combos[]` via `COMBO(keys,result)`; result may be any keycode incl. modified (`LCTL(KC_Z)`), `MO()` layer keys, custom keycodes (handled in `process_record_user`), or `COMBO_ACTION(keys)`=`COMBO(keys,KC_NO)` + `process_combo_event(index,pressed)` — [Combos](https://docs.qmk.fm/features/combo)
- Advanced keycodes (MT, LT, TD) can be combo members if written in full in the combo definition — [Combos](https://docs.qmk.fm/features/combo)
- Overlapping/longest-match: if AB and ABC both match, only the 3-key combo fires (older behavior fired both) — [Combos](https://docs.qmk.fm/features/combo)
- Runtime toggles: `QK_COMBO_ON/OFF/TOGGLE` (`CM_ON/CM_OFF/CM_TOGG`), functions `combo_enable/disable/toggle/is_combo_enabled` (disable clears buffer) — [Combos](https://docs.qmk.fm/features/combo)
- `COMBO_TERM` default **50ms**; timer normally starts on first press and *resets on each subsequent press* within term (more relaxed, more misfires); `COMBO_STRICT_TIMER` = timer only from first press (full chord must fit in term); `COMBO_NO_TIMER` = timer disabled, combos fire on first key release and must-hold features stop working — [Combos](https://docs.qmk.fm/features/combo)
- Buffer sizing: max keys per combo 6 (`EXTRA_SHORT_COMBOS`, 1-byte state) / **8 default** / 16 (`EXTRA_LONG_COMBOS`) / 32 (`EXTRA_EXTRA_LONG_COMBOS`); `COMBO_KEY_BUFFER_LENGTH` default 8, `COMBO_BUFFER_LENGTH` default 4 — [Combos](https://docs.qmk.fm/features/combo)
- Modifier combos: `COMBO_MUST_HOLD_MODS` extends window for combos resolving to a modifier via `COMBO_HOLD_TERM` (default = `TAPPING_TERM`), and such combos can no longer be tapped (less misfire-prone); `COMBO_MUST_PRESS_IN_ORDER` = keys must be pressed in array order — [Combos](https://docs.qmk.fm/features/combo)
- Per-combo (all opt-in defines): `COMBO_TERM_PER_COMBO`+`get_combo_term(index,combo)`, `COMBO_MUST_HOLD_PER_COMBO`+`get_combo_must_hold` (default false), `COMBO_MUST_TAP_PER_COMBO`+`get_combo_must_tap` (default false; tap-only useful when chord contains MT/LT/MO — tap fires combo, hold falls through to individual keys), `COMBO_MUST_PRESS_IN_ORDER_PER_COMBO`+`get_combo_must_press_in_order` (default **true** per docs table — note tension with global flag default-off; verify in code before relying on it) — [Combos](https://docs.qmk.fm/features/combo)
- `COMBO_SHOULD_TRIGGER`+`bool combo_should_trigger(index,combo,keycode,record)` gates activation per-press (e.g. disable a combo on a given layer) — [Combos](https://docs.qmk.fm/features/combo)
- `COMBO_PROCESS_KEY_RELEASE`+`bool process_combo_key_release(index,combo,key_index,keycode)` (return true = release combo early; e.g. unregister one mod per released chord key); `COMBO_PROCESS_KEY_REPRESS`+`bool process_combo_key_repress(...)` (re-pressing a released chord key, e.g. AltTab F/G example: repress next/prev) — [Combos](https://docs.qmk.fm/features/combo)
- Layer-independent combos: `COMBO_ONLY_FROM_LAYER n` always resolves chord keycodes from layer n; alternatively per-layer reference via `combo_ref_from_layer(layer)` / macros `COMBO_REF_LAYER(layer,ref)` + `DEFAULT_REF_LAYER(ref)` — [Combos](https://docs.qmk.fm/features/combo)
- Dictionary management: gboards `combos.def` with `COMB(name,result,keys...)` / `SUBS(name,"str",keys...)` (SEND_STRING) via `g/keymap_combo.h` (conflicts with user-defined `process_combo_event`) — [Combos](https://docs.qmk.fm/features/combo)

### Inferences
- Virtual keyboard: combos need a press buffer held for COMBO_TERM (keys not emitted immediately), longest-match suppression of subset combos, and the timer-reset-vs-strict choice; on a touchscreen, "must press in order" default-true per-combo vs global-off is a semantics fork to resolve before copying.

### Gaps
- The assignment's `COMBO_PROCESS_KEY_EVENTS` was **not found** in current combo docs; documented hooks are `COMBO_PROCESS_KEY_RELEASE` and `COMBO_PROCESS_KEY_REPRESS` (above). Flagged as unverifiable/possibly renamed — do not assume a `COMBO_PROCESS_KEY_EVENTS` symbol exists in 2026 docs.

## Leader key

### Takeaway
Leader = sequential (not simultaneous) chord alternative: press `QK_LEAD`, then up to 5 keys within `LEADER_TIMEOUT` (default 300ms) to trigger a custom action matched in `leader_end_user`.

### Cited Findings
- Enable `LEADER_ENABLE=yes`, place `QK_LEADER`/`QK_LEAD`; sequences up to **5 keys**; match with `leader_sequence_one_key..five_keys(kc...)` in `leader_end_user()`; hooks `leader_start_user()`/`leader_end_user()`, filter hook `leader_add_user(keycode)` (true = finish sequence) — [Leader Key](https://docs.qmk.fm/features/leader_key)
- `LEADER_TIMEOUT` default **300ms** for whole sequence; `LEADER_PER_KEY_TIMING` resets timer per key (docs suggest lowering timeout to ~250ms then); `LEADER_NO_TIMEOUT` = infinite time to type the *first* key after leader, then timeout applies — [Leader Key](https://docs.qmk.fm/features/leader_key)
- Default: only the tap portion of MT/LT keys is added to the sequence buffer (e.g. `LT(3,KC_A)` adds `KC_A`); `LEADER_KEY_STRICT_KEY_PROCESSING` stores full keycodes instead — [Leader Key](https://docs.qmk.fm/features/leader_key)
- API: `leader_start/end`, `leader_sequence_active/add/timed_out`, `leader_sequence_one..five_keys`, `leader_reset_timer` — [Leader Key](https://docs.qmk.fm/features/leader_key)

### Inferences
- For a virtual keyboard this is a modal sequence buffer with three timeout shapes (global, per-key-reset, no-initial-timeout) — all trivially implementable; the MT/LT tap-portion rule matters if leader sequences can contain dual-role keys.

### Gaps
- Whether unmatched leader sequences emit anything (swallowed vs passed through) is not stated in the fetched page beyond a "fail"/rick-roll example implying no match = no action; verify against source before copying.

## Key Overrides

### Takeaway
Key Overrides remap (modifiers + one key) → (replacement mods+key) like OS shortcuts, with layer masks, negative-mod filters, suppressed mods, activation/deactivation event options, custom actions, and OS-style key-repeat-delay emulation — and crucially *without* the input delay combos impose.

### Cited Findings
- Enable `KEY_OVERRIDE_ENABLE=yes`; global `const key_override_t *key_overrides[]`; general rule: if trigger mods + trigger key pressed, replace with replacement mods+key in the report — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Initializers: `ko_make_basic(mods,key,replacement)` (still fires if extra unspecified mods also down), `ko_make_with_layers(...,layers_bitmask)`, `ko_make_with_layers_and_negmods(...,negative_mods)`, `ko_make_with_layers_negmods_and_options(...,options)` — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- `key_override_t` fields: `trigger` (non-mod key; `KC_NO` = mods-only trigger), `trigger_mods` (if both sides of a mod set, either side suffices), `layers` (bitmask, bit i = layer i), `negative_mod_mask` (override inactive while any of these mods down; deactivates if one comes down), `suppressed_mods` (held from host view while active), `replacement` (keycode/mod-combo or `KC_NO`), `options`, `custom_action(bool activated,void*context)` (return false to suppress normal replacement register/unregister), `context`, `enabled` (NULL = always on, else *enabled bool) — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- `ko_option_t`: `ko_option_activation_trigger_down`, `ko_option_activation_required_mod_down`, `ko_option_activation_negative_mod_up` (three activation events; default all), `ko_option_one_mod` (any trigger mod suffices = OR; default all required = AND), `ko_option_no_unregister_on_other_key_down`, `ko_option_no_reregister_trigger`, `ko_options_default` — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Activation constraint: trigger key must be the *last* non-modifier key pressed (emulates OS shortcut handling); deactivation on trigger lift, negative-mod press, or another non-modifier press; by default trigger key is re-registered on deactivation if still held and no other non-mod pressed since (suppressible via `ko_option_no_reregister_trigger`) — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Repeat-delay emulation: if trigger was held before the completing modifier, activation is deferred until `KEY_OVERRIDE_REPEAT_DELAY` (default **500ms**) measured from trigger press — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Runtime toggles `QK_KEY_OVERRIDE_ON/OFF/TOGGLE` (`KO_ON/KO_OFF/KO_TOGG`) — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Worked uses: Shift+Backspace→Delete; Ctrl/Alt/Shift modifier ladder on one media key via negative mods (Ctrl+Play=Next, Ctrl+Shift+Play=Prev, Alt+Play=VolUp, Alt+Shift+Play=VolDown, Ctrl+Alt=BrightUp, Ctrl+Alt+Shift=BrightDn) with `ko_option_no_reregister_trigger`; mods-only trigger (`trigger=KC_NO`, `suppressed_mods`=both mods, `negative_mod_mask`=~both, `ko_option_no_unregister_on_other_key_down`, custom action toggling a momentary layer) to use rGUI+rAlt as Fn — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Vs combos: overrides are shortcut-like (many mods + one key), combos are near-simultaneous chords of any keys; overrides do not delay regular input — [Key Overrides](https://docs.qmk.fm/features/key_overrides)
- Flashing-mods neutralizer shared with retro tap: `DUMMY_MOD_NEUTRALIZER_KEYCODE` + `MODS_TO_NEUTRALIZE` (default LAlt/LGUI) — [Key Overrides](https://docs.qmk.fm/features/key_overrides)

### Inferences
- This is arguably the most virtual-keyboard-relevant QMK feature: a pure (active-mods,active-key,layer) → replacement rewrite with positive/negative mod masks and layer masks, no timing buffer except the optional 500ms repeat-delay case.

### Gaps
- Priority when multiple overrides match simultaneously is not fully specified in the fetched page (first-match/array order implied by examples only); treat as unverified.

## Caps Word, Auto Shift (+ Retro Shift), Space Cadet / "space saver"

### Takeaway
Three shift-avoidance mechanisms: Caps Word (auto-capitalizing word mode with idle timeout and invert-on-shift), Auto Shift (hold a key past a timeout to get its shifted form, plus Retro Shift for tap-hold keys), and Space Cadet (tap a Shift/Ctrl/Alt for a parenthesis, hold for the modifier).

### Cited Findings
- Caps Word (`CAPS_WORD_ENABLE=yes`): while active letters are shifted and `-`→`_` (for `PROGRAM_CONSTANTS`); does **not** use OS Caps Lock; auto-off at word end (any key other than `KC_A..KC_Z`, `KC_0..KC_9`, `KC_MINS`, `KC_UNDS`, `KC_DELETE`, `KC_BACKSPACE`) and after **5s idle** (`CAPS_WORD_IDLE_TIMEOUT`, 0 = never); activation via `QK_CAPS_WORD_TOGGLE`/`CW_TOGG`, `BOTH_SHIFTS_TURNS_ON_CAPS_WORD` (LShift+RShift together; conflicts with Command feature on same combo), `DOUBLE_TAP_SHIFT_TURNS_ON_CAPS_WORD` (double-tap LShift within `TAPPING_TERM`/per-key term), or code `caps_word_on()` — [Caps Word](https://docs.qmk.fm/features/caps_word)
- Caps Word customization: `CAPS_WORD_INVERT_ON_SHIFT` (Shift continues word but inverts shift per-letter, e.g. "PDFs"; works with plain/mod-tap/one-shot shifts, one-shot shift treated as held-only while on); `caps_word_press_user(keycode)` decides continue+shift / continue / word-break (default shown in docs); `caps_word_set_user(bool)` state callback; API `caps_word_on/off/toggle/is_caps_word_on` — [Caps Word](https://docs.qmk.fm/features/caps_word)
- Caps Word is keycode-based not layout-based: known quirks with non-US/UK OS layouts (e.g. Dvorak `DV_COMM`=`KC_W` gets shifted, Spanish `ES_NTIL`=`KC_SCLN` doesn't capitalize) — [Caps Word](https://docs.qmk.fm/features/caps_word)
- Auto Shift (`AUTO_SHIFT_ENABLE=yes`): tap = normal, hold past `AUTO_SHIFT_TIMEOUT` (default **175ms**, docs suggest 135–150 typical) = shifted; pressing another key first emits normal; disabled when any modifier is held unless `AUTO_SHIFT_MODIFIERS` (then Ctrl+A held ⇒ Ctrl+Shift+A); does not apply to tap-hold keys (see Retro Shift) — [Auto Shift](https://docs.qmk.fm/features/auto_shift)
- Auto Shift groups/filters: defaults shift alpha+numeric+symbols+Tab; `NO_AUTO_SHIFT_ALPHA/NUMERIC/SYMBOLS/SPECIAL/TAB` omit groups (special = symbols+Tab; symbols = `-_=+[{]}` `;:'",.<>/?`); `AUTO_SHIFT_ENTER` adds Enter; `AUTO_SHIFT_TIMEOUT_PER_KEY`+`get_autoshift_timeout` (cannot override individual keys inside a used group — group cases shadow them); `get_auto_shifted_key`/`get_custom_auto_shifted_key` per-key opt-in; `autoshift_press_user/release_user(keycode,shifted,record)` for custom shifted values (must use weak mods) — [Auto Shift](https://docs.qmk.fm/features/auto_shift)
- Auto Shift repeat: `AUTO_SHIFT_REPEAT` enables key-repeat of shifted key (disable via `AUTO_SHIFT_NO_AUTO_REPEAT`); per-key `get_auto_shift_repeat`/`get_auto_shift_no_auto_repeat` only with `AUTO_SHIFT_REPEAT_PER_KEY`/`AUTO_SHIFT_NO_AUTO_REPEAT_PER_KEY`; repeat state "belongs" to last key pressed (known limitation) — [Auto Shift](https://docs.qmk.fm/features/auto_shift)
- Auto Shift setup keys (temporary): `AS_DOWN/AS_UP/AS_RPT` adjust/report timeout at runtime, `AS_ON/AS_OFF/AS_TOGG` toggle feature; finalize with `AUTO_SHIFT_NO_SETUP` — [Auto Shift](https://docs.qmk.fm/features/auto_shift)
- Retro Shift (`RETRO_SHIFT`, optional value ms): hold+release a tap-hold key with no interrupting key ⇒ shifted tap keycode on release (instead of nothing/hold only); does not require `RETRO_TAPPING`, and if both on, retro-tapping applies only when tap keycode isn't Auto-Shift-matched (`RETRO_TAPPING_PER_KEY` checked before retro shift); if given a value (must be > `TAPPING_TERM`), holds longer than it trigger true hold (for Shift+mouse-click); enables PERMISSIVE_HOLD-like behavior on applicable mod-taps even if not enabled; tap-hold keys must be added to Auto Shift (helper `IS_RETRO`) — [Auto Shift](https://docs.qmk.fm/features/auto_shift)
- Space Cadet: tap LShift=`(`, RShift=`)` (also `SC_LCPO/SC_RCPC` Ctrl, `SC_LAPO/SC_RAPC` Alt, `SC_SENT` RShift-tap=Enter); hold = normal modifier; conflict with Command (both shifts) if enabled; per-key 3-tuples `<held-mod>,<tap-mod>,<tap-key>` e.g. `LSPO_KEYS KC_LSFT, LSPO_MOD, LSPO_KEY` defaults `(KC_LSFT,KC_LSFT,KC_9)`, `(KC_RSFT,KC_RSFT,KC_0)`, Ctrl/Alt variants use Shift as tap-mod; `KC_TRNS` tap-mod = send no modifier; `SPACE_CADET_MODIFIER_CARRYOVER` preserves mods held before the cadet key for the tap — [Space Cadet](https://docs.qmk.fm/features/space_cadet)

### Inferences
- For a virtual keyboard Caps Word and Space Cadet are near-free wins (text-level shift state / tap-vs-hold on modifier keys); Auto Shift needs a real hold-duration timer per key and interacts awkwardly with touch (no distinct "hold slightly longer" gesture beyond long-press timing) — Retro Shift is the tap-hold analogue.

### Gaps
- "Space saver": **no QMK feature by that name found** in current docs/search (only firmware-size squeezing docs and community SpaceFN-via-`LT(1,KC_SPC)` concept). The implementable QMK equivalent of a spacebar dual-role is plain LT/MT on space; flagged unverifiable as a named feature.

## Repeat Key, Grave Escape, Unicode input

### Takeaway
Repeat Key replays the last non-modifier/layer key *with its remembered mods* (unions with current mods), plus an Alternate Repeat with a built-in reversal table; Grave Escape is a context-sensitive Esc/Grave key; Unicode input synthesizes OS-specific hex-entry sequences (with mode cycling/persistence) rather than sending code points directly.

### Cited Findings
- Repeat Key (`REPEAT_KEY_ENABLE=yes`): `QK_REPEAT_KEY`/`QK_REP` repeats last pressed key; remembered mods union with mods held during Repeat (e.g. last Ctrl+Z, then Shift+Repeat ⇒ Ctrl+Shift+Z) — [Repeat Key](https://docs.qmk.fm/features/repeat_key)
- `QK_ALT_REPEAT_KEY`/`QK_AREP`: performs the "alternate" of last key if defined; built-ins include Left↔Right, Up↔Down, Home↔End, PgUp↔PgDn, mouse cursor/wheel reversals, BSPC↔DEL, brackets/braces, browser back/fwd, media next/prev, FF↔RW, VolUp↔VolDn, BrightUp↔BrightDn, and mod-combos (Ctrl/Alt/GUI+F↔B, D↔U, N↔P, A↔E, O↔I; plain J↔K, H↔L, W↔B); disable built-ins with `NO_ALT_REPEAT_KEY`; customize via `get_alt_repeat_key_keycode_user(last_kc,mods)` returning `KC_NO`=none / `KC_TRNS`=default / any keycode incl. custom — [Repeat Key](https://docs.qmk.fm/features/repeat_key)
- Tracking rules: modifier and layer-switch keys always ignored (not remembered); `remember_last_key_user(kc,record,*remembered_mods)` can ignore keys and/or strip remembered mods (e.g. forget Shift on letters); `get_repeat_key_count()` = 0 normal, >0 repeats, <0 alt-repeats for custom handlers; API `get/set_last_keycode`, `get/set_last_mods`, `get_alt_repeat_key_keycode` — [Repeat Key](https://docs.qmk.fm/features/repeat_key)
- Grave Escape: `QK_GRAVE_ESCAPE`/`QK_GESC` sends `KC_ESC` alone, `` ` `` (KC_GRV) with GUI/CMD held, `~` (shifted grave) with Shift held; `GRAVE_ESC_ALT/Ctrl/GUI/SHIFT_OVERRIDE` = always send Esc when that mod is down (workarounds for Ctrl+Shift+Esc task-manager etc.); macOS Cmd+` is intercepted by OS window-cycling — [Grave Escape](https://docs.qmk.fm/features/grave_esc)
- Unicode core (`UNICODE_COMMON=yes`): types OS-specific sequences, not raw code points; limits Basic Unicode to `U+7FFF` (no emoji), while macOS mode supports all code points via surrogate pairs — [Unicode](https://docs.qmk.fm/features/unicode)
- Unicode input modes & keys: `UNICODE_SELECTED_MODES` list cycled by `UC_NEXT/UC_PREV`, direct switches `UC_MAC/UC_LINX/UC_WIN/UC_BSD(not implemented)/UC_WINC/UC_EMAC`; persisted to EEPROM unless `UNICODE_CYCLE_PERSIST=false`; per-mode begin keys `UNICODE_KEY_MAC=KC_LEFT_ALT` (hold), `UNICODE_KEY_LNX=LCTL(LSFT(KC_U))` (tap), `UNICODE_KEY_WINC=KC_RIGHT_ALT`; `UNICODE_TYPE_DELAY` default **10ms** between hex keystrokes; mode songs optional — [Unicode](https://docs.qmk.fm/features/unicode)
- Unicode sequences by mode — start/finish/cancel: macOS hold-then-release Alt; Linux tap Ctrl+Shift+U … Space / Esc; WinCompose tap RAlt+U … Enter / Esc; HexNumpad hold LAlt + Numpad+ … release / release; Emacs Ctrl+X,8,Enter … Enter / Ctrl+G — [Unicode](https://docs.qmk.fm/features/unicode)
- Unicode keycodes: `UC(c)` direct code point ≤0x7FFF, `UM(i)` index into `unicode_map`, `UP(i,j)` shift/caps-sensitive pair; APIs `register_unicode`, `send_unicode_string`, UCIS subsequence entry (`ucis_start/add/finish/cancel/register_ucis`) — [Unicode](https://docs.qmk.fm/features/unicode)

### Inferences
- Repeat/AREPEAT is a clean virtual-keyboard feature (remember {keycode,mods}, optional alternate table) and notably *unions* remembered mods with current mods rather than replacing them.
- Unicode via synthesized sequences is a hardware-keyboard necessity (host expects keystrokes); a virtual keyboard composing text directly would send the code point itself — only the mode/keycode ergonomics (direct `UC`, map index, shifted-pair) transfer.

### Gaps
- BSD unicode mode explicitly "not implemented" in current docs — [Unicode](https://docs.qmk.fm/features/unicode).

## Mouse keys, encoders, raw/HID-style custom handling

### Takeaway
Mouse Keys offer five movement curves (accelerated default, kinetic, constant 3-speed, combined, inertia) with full delay/interval/delta/max-speed parameter sets and 8 buttons + 4-way wheel; encoders are per-layer CW/CCW keycode pairs funneled through the normal keycode pipeline (default volume), or arbitrary code via callback.

### Cited Findings
- Mouse Keys (`MOUSEKEY_ENABLE=yes`): cursor U/D/L/R, buttons 1–8 (`MS_BTN1..8`; feature summary says "press 5 buttons" but keycode table lists 8), wheel U/D/L/R, accel levels `MS_ACL0/1/2` (=¼, ½, max speed in accelerated mode) — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Accelerated (default, X11 MouseKeysAccel algorithm) params: `MOUSEKEY_DELAY` 10ms, `MOUSEKEY_INTERVAL` 20ms, `MOUSEKEY_MOVE_DELTA` 8, `MOUSEKEY_MAX_SPEED` 10, `MOUSEKEY_TIME_TO_MAX` 30, `MOUSEKEY_WHEEL_DELAY` 10, `MOUSEKEY_WHEEL_INTERVAL` 80, `MOUSEKEY_WHEEL_DELTA` 1, `MOUSEKEY_WHEEL_MAX_SPEED` 8, `MOUSEKEY_WHEEL_TIME_TO_MAX` 40; time-to-max 0 disables acceleration for that channel — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Kinetic mode (`MK_KINETIC_SPEED`): quadratic speed curve; `MOUSEKEY_INITIAL_SPEED` 100, `MOUSEKEY_BASE_SPEED` 5000, `MOUSEKEY_DECELERATED_SPEED` 400, `MOUSEKEY_ACCELERATED_SPEED` 3000 px/s (delay 5 / interval 10 / delta 16 defaults for this mode); wheel by movements-per-second (initial 16 / base 32 / accelerated 48 / decelerated 8, step fixed 1) — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Constant mode (`MK_3_SPEED`, optional `MK_MOMENTARY_ACCEL`): three fixed speeds, momentary (default speed = unmodified, ACL0<ACL1<unmod<ACL2) or tap-to-select latching (default ACL1); per-level cursor offset+interval (`MK_C_OFFSET_*`/`MK_C_INTERVAL_*`, unmod 16/16, ACL0 1/32, ACL1 4/16, ACL2 32/16) and wheel offset+interval (`MK_W_*`, unmod 1/40, ACL0 1/360, ACL1 1/120, ACL2 1/20) — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Combined mode (`MK_COMBINED`): accelerated normally, momentary constant speed while an ACL key is held; Inertia mode (`MOUSEKEY_INERTIA`, mutually exclusive with Kinetic/Constant/Combined): quadratic accel while held + glide-to-stop after release, X/Y velocity tracked separately, cursor only (wheel uses default accelerated); recommended delay 150ms, interval 16ms, max speed 32, time-to-max 32 frames, `MOUSEKEY_FRICTION` 24 (1–255, 8–40 effective) — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Overlapping-direction control: by default a second overlapping direction continues with same acceleration; `MOUSEKEY_OVERLAP_RESET` + `MOUSEKEY_OVERLAP_MOVE/WHEEL_DELTA`, `MOUSEKEY_OVERLAP_INTERVAL` (kinetic only) reset acceleration per new direction; not applied in Inertia — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Encoders: `encoder_map[layer][index][direction]` with `ENCODER_CCW_CW(ccw,cw)` keycode pairs per layer, pumped through normal `process_record_*` as keydown/keyup with `ENCODER_MAP_KEY_DELAY` (default = tap code delay); classic callback `encoder_update_user(index,clockwise)` (return false at user level suppresses kb-level); **default CW=`KC_VOLU`, CCW=`KC_VOLD`** if nothing configured; resolution per encoder, `ENCODER_DIRECTION_FLIP`, `ENCODER_DEFAULT_POS` for 4× encoders, optional pin-sharing between encoders (≤2 sharing a pin turned simultaneously) — [Encoders](https://docs.qmk.fm/features/encoders)

### Inferences
- For a virtual keyboard, encoders map to a rotary/swipe control whose CW/CCW actions resolve through the same layer+keycode pipeline (including tap-hold/combo processing) — the "sensor" pattern. Mouse Keys transfer as "hold key = move cursor" with the five curves; Inertia (glide after release) is the most touch-like.

### Gaps
- Raw HID page was not fetched in this pass; its key-level semantics (arbitrary report payloads to host) are asserted only as "conceptually raw channel" per assignment — verify against [Raw HID](https://docs.qmk.fm/features/rawhid) before specifying. Custom `process_record_user` functions are the general escape hatch referenced throughout the pages above (arbitrary code on any key event) — [Mod-Tap](https://docs.qmk.fm/mod_tap).

## Anything notable added 2024–2026

### Takeaway
The headline 2025 additions are the home-row-mod tap-hold refinements (Chordal Hold, Flow Tap, and Speculative Hold — the latter released 2025-11-30) plus mouse-key Inertia mode; the docs present all of them as current core config options alongside the older permissive/hold-on-press modes.

### Cited Findings
- Tap-hold page now leads with a "Configuring Home Row Mods" recipe (`TAPPING_TERM 250`, `PERMISSIVE_HOLD`, `CHORDAL_HOLD`, optional `FLOW_TAP_TERM 150`) and Speculative Hold for Shift+click lag — [Tap-Hold Configuration](https://docs.qmk.fm/tap_hold)
- Speculative Hold: "just released on 2025-11-30"; originated as a community module analogous to ZMK hold-while-undecided (Getreuer), tested with Permissive+Chordal+Flow — [Speculative Hold (author announcement)](https://getreuer.info/posts/keyboards/speculative-hold); corroborated by search snippet summarizing same date/guidance — [Reddit r/ErgoMechKeyboards guide](https://www.reddit.com/r/ErgoMechKeyboards/comments/1q1jo3c/urobs_zmk_timeless_home_row_mods_ported_to_native)
- Flow Tap and Chordal Hold noted as having Vial v0.7.4 support (third-party configurator) alongside the QMK core docs — [Reddit r/ErgoMechKeyboards guide](https://www.reddit.com/r/ErgoMechKeyboards/comments/1q1jo3c/urobs_zmk_timeless_home_row_mods_ported_to_native)
- Mouse Keys docs include Inertia mode (glide-to-stop, per-axis velocity) presented as a current selectable mode mutually exclusive with Kinetic/Constant/Combined — [Mouse Keys](https://docs.qmk.fm/features/mouse_keys)
- Repeat Key and Layer Lock pages position those features (originally userspace/community concepts by the same author line) as built-in with default alternate tables and idle-timeout options — [Repeat Key](https://docs.qmk.fm/features/repeat_key); [Layer Lock](https://docs.qmk.fm/features/layer_lock)

### Inferences
- A 2026 virtual keyboard borrowing QMK ideas should treat {default, permissive, hold-on-press} + Flow Tap + Chordal Hold + Speculative Hold as one layered decision system (they compose: Flow settles tap instantly in fast typing, Chordal vetoes same-hand holds, Speculative applies mod early without changing the decision), rather than as mutually exclusive flavors.

### Gaps
- Exact release dates/versions for Chordal Hold, Flow Tap, Inertia mouse mode, and the per-combo combo options are **not stated on their QMK doc pages** (fetched pages give no changelog dates); only Speculative Hold's 2025-11-30 core release is externally dated (cited above). Flagged unverifiable beyond "present in current (2026) docs".
