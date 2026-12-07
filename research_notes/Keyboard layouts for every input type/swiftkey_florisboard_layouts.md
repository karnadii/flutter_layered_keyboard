# Microsoft SwiftKey, FlorisBoard and HeliBoard keyboard layout design — transferable rules for a Flutter virtual keyboard

**Scope note.** Product names appear only as evidence. The design rules at the end are deliberately product-neutral. Source quality: Microsoft support pages and project GitHub source/wiki are primary; the FlorisBoard "Layout Definition & Switching" page at `bramburn.github.io` mirrors the project docs but is not on the project's own domain, so every concrete claim from that page was independently checked against the repository's raw JSON (linked below). HeliBoard's wiki/repo has moved from `Helium314/HeliBoard` to `HeliBorg/HeliBoard`; both URLs are used where they appeared.

---

## Key Question 1 — SwiftKey: layout structure, number/symbol access, long-press hints, toolbar, themes, panels, password/OTP fields

### Takeaway

SwiftKey makes number access a _user choice_ (optional number row, plus a configurable number/numeral pane) rather than a fixed layer stack, and treats secondary characters as an optional visual hint overlaid on the letter keys. Its distinguishing features — prediction bar, expandable toolbar, cloud themes, GIF/sticker/translation panels — are product-level shells around, not part of, the key matrix.

### Cited Findings

- SwiftKey's "Layout & keys" settings expose a **Number Row** toggle; when enabled the row is shown at the top of the letter keyboard **and** on the second "number & symbols" pane. On that pane its position can be **Top / Left (Numpad) / Right (Numpad)** — i.e. a single number-row asset is reused across two layers in three positions. — [Microsoft: turn number row on/off](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-the-number-row-on-off-in-microsoft-swiftkey-keyboard)
- The same settings page offers **arrow keys**, **additional accented characters**, keyboard resize, and a **long-keypress duration selectable down to the millisecond**; voice input is a separate "Rich input" option. — [Microsoft: set up SwiftKey](https://support.microsoft.com/en-us/swiftkey-keyboard/how-to-set-up-microsoft-swiftkey-keyboard)
- **"Long-press symbols"** is an explicit toggle under Layout & keys. When on, secondary characters are printed on the tops of keys; Microsoft states it works **only on "non-minimal" themes**, so hint visibility is theme-coupled. — [Microsoft: long-press symbols](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-on-off-symbols-on-my-keyboard)
- The **Toolbar** opens from the icon to the **left of the prediction bar**. Its documented items include Search, Tone, Chat, GIFs, Stickers, Settings, Themes, Clipboard, Layouts, one-handed / Float / Thumb (split) modes, Translator, Customizer, Account, Resize, Emoji, Incognito, Autocorrect, Voice to text and Messaging Center. The order is user-customizable ("Customizer"). — [Microsoft: access Toolbar](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard)
- **Clipboard** is a toolbar panel holding copied clips plus named shortcuts; **Emoji** is reachable from the toolbar, from a dedicated emoji key, and by **long-pressing the Enter/return key** (the accessibility page describes the emoji key at the lower right and the `abc` key at the lower left returning to letters). — [Microsoft: Toolbar](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard); [Microsoft: accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)
- TalkBack announcements documented by Microsoft give the de-facto semantic labels for special keys: shift → **"Caps lock enabled"**; `123` (below shift, lower left) → **"Symbols and Numbers, showing Microsoft SwiftKey symbols and number keyboard"**; emoji → **"emoji, showing SwiftKey emoji keyboard"**; `abc` (lower left) → **"showing SwiftKey letters keyboard"**. TalkBack also announces **"Alternative characters available"** when exploring a key with secondary characters. — [Microsoft: accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)
- Accessibility also includes a **High Contrast theme stated to meet WCAG 2.0 AAA**, keyboard resizing, and an Explore-by-Touch mode that swaps swipe gestures for a long-press-on-spacebar language switch and disables Flow/swipe-to-delete while active. — [Microsoft: accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)
- Password handling: SwiftKey states it **never learns from or predicts in fields marked as password fields** and does not remember long numbers such as card numbers; failures happen when an app mislabels the field or when "show password" removes the password flag. Flow is also disabled in such fields. — [Microsoft: privacy questions](https://support.microsoft.com/en-us/swiftkey-keyboard/microsoft-swiftkey-keyboard-privacy-questions-and-your-data); [Microsoft: learned language data](https://support.microsoft.com/en-us/swiftkey-keyboard/what-do-i-do-if-i-ve-lost-my-learned-language-data)
- For OTP/autofill, SwiftKey delegates to the platform: Android 11 **inline autofill suggestions appear above the keyboard** for passwords, payment cards and multi-factor authentication; the user can change/disable the autofill service in system settings. — [Microsoft: inline autofill](https://support.microsoft.com/en-us/swiftkey-keyboard/how-to-use-inline-autofill-suggestion-on-microsoft-swiftkey-keyboard)
- Themes are a first-class, store-backed product feature (gallery, photo themes, non-minimal vs minimal rendering). — [Microsoft: Toolbar](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard); [Microsoft: set up](https://support.microsoft.com/en-us/swiftkey-keyboard/how-to-set-up-microsoft-swiftkey-keyboard)

### Inferences

- The reusable convention here is **layer reuse**: one number row can be attached to the letters layer or moved to the symbol layer, and one symbol pane can host a vertical numpad or a horizontal number row.
- Hint badges are an **opt-in presentation layer over an existing alternates model**, not a separate data model; making them theme-dependent is product-specific and not worth copying.
- A small package should treat "password/numeric field" as an input-type signal that suppresses learning/prediction and can choose a special layout, while leaving password autofill to the platform UI above the keyboard, as SwiftKey does.
- Reading the accessibility text gives a concrete label vocabulary for Flutter `Semantics` labels on layer-switch and special keys (see Key Question 5).

### Gaps

- Microsoft's help centre does **not publish an ordered list of long-press alternates per key**, nor the exact QWERTY row widths. The help pages show screenshots only, so no citable numeric layout data exists for SwiftKey here.
- No official page details an "OTP-specific" keyboard layout; OTP support is described only as platform inline autofill above the keyboard.
- No official statement about reduced-motion behaviour in SwiftKey.

---

## Key Question 2 — FlorisBoard: open-source layout system (rows, keys, hints, layers, modifiers, selectors)

### Takeaway

FlorisBoard has the most explicit data model of the three: a keyboard is a **2D array of key definitions**, assembled at runtime from a _main_ layout, a _modifier_ (bottom functional rows), and an optional _extension_ (number row), with long-press alternates either inline on keys or supplied by a separate locale popup-mapping file.

### Cited Findings

- Layout types are enumerated as `CHARACTERS`, `CHARACTERS_MOD`, `EXTENSION`, `NUMERIC`, `NUMERIC_ADVANCED`, `NUMERIC_ROW`, `PHONE`, `PHONE2`, `SYMBOLS`, `SYMBOLS_MOD`, `SYMBOLS2`, `SYMBOLS2_MOD`. Arrangement is `List<List<AbstractKeyData>>` (rows of keys); the `LayoutManager` loads/caches layouts and popup mappings asynchronously and merges the three components. — [FlorisBoard layout docs (community mirror)](https://bramburn.github.io/florisboard/docs/technical/layout-system)
- The same source documents how layer choice is driven by mode: `CHARACTERS` → `NUMERIC_ROW` (if enabled) + `CHARACTERS` + `CHARACTERS_MOD`; `SYMBOLS` → `NUMERIC_ROW` + `SYMBOLS` + `SYMBOLS_MOD`. Input type selects special modes in code: `TYPE_CLASS_NUMBER → NUMERIC`, `TYPE_CLASS_PHONE → PHONE`, otherwise `CHARACTERS`. — [FlorisBoard layout docs (community mirror)](https://bramburn.github.io/florisboard/docs/technical/layout-system)
- **QWERTY main layout**, verbatim rows — [FlorisBoard `characters/qwerty.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/characters/qwerty.json):
  - Row 1: `q w e r t y u i o p`
  - Row 2: `a s d f g h j k l`
  - Row 3: `z x c v b n m`
- **Default character modifier layout**, verbatim — [FlorisBoard `charactersMod/default.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/charactersMod/default.json):
  - Row 1: `shift` (code -11, type modifier) | _placeholder_ (code 0, expands) | `delete` (code -7, type enter_editing)
  - Row 2: `view_symbols` (-202, system_gui) | `variation_selector`: `default → ,`, `email → @`, `uri → /` | `language_switch` (-227) | `ime_ui_mode_media` (-212) | `space` | `.` | `enter` (10, groupId 3). `groupId` controls which extra popups are merged in; placeholders expand to fill remaining width.
- **Symbols layout `western`**, verbatim rows — [FlorisBoard `symbols/western.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western.json):
  - Row 1: `@`, `#` (alternate `№`), currency slot 1 (alternates `currency_slot_2`, then `6 3 4 5`), `%` (`‰`, `℅`), `&`, `-` (`_`, `⁻`, `—`, `–`, `·`), `+` (`±`, `⁺`), `(` (`<`, `[`, `{`), `)` (`>`, `]`, `}`), `/`
  - Row 2: `*` (`†`, `★`, `‡`), `"` (`”`, `„`, `“`, `«`, `»`), `'` (`’`, `‚`, `‘`, `‹`, `›`), `:` (`⋮`), `;`, `!` (`¡`), `?` (`¿`, `‽`)
  - Popups are structured as `main` (the long-press central choice) plus `relevant` (ordered side choices); bracket keys use `layout_direction_selector` to mirror for RTL.
- **Second symbols layout `western_additional_symbols`** — [FlorisBoard file](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western_additional_symbols.json):
  - Row 1: `%` `\\` `|` `=` `[` `]` `<` `>` `{` `}`
  - Row 2: `@` `#` currency `_` `&` `-` `+` `(` `)` `/`
  - Row 3: `*` `"` `'` `:` `;` `!` `?`
  - So there are **two symbol layers**, and the first row holds the rarer ASCII set.
- **Symbols modifier** — [FlorisBoard `symbolsMod/default.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbolsMod/default.json):
  - Row 1: `view_symbols2` | placeholder | `delete`
  - Row 2: `view_characters` | `,` | `view_numeric_advanced` | `space` | `.` (alternate `…`) | `enter`
  - This is the concrete implementation of "layer switch stays in the same physical position across layers": the bottom-left key changes meaning from `view_symbols` to `view_characters` while delete/space/enter stay put.
- **Numeric keypad layout** — [FlorisBoard `numeric/western_arabic.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/numeric/western_arabic.json):
  - `1 2 3 -` / `4 5 6 space` / `7 8 9 delete` / `, 0(+) . enter`. `0`'s long-press `main` is `+`.
- **Number row** — [FlorisBoard `numericRow/western_arabic.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/numericRow/western_arabic.json): each digit has `shift_state_selector` with `shiftedManual` producing `! @ # $ % ^ & * ( )` for keys `1…0`; e.g. `1` alternates `¹` (main), then `₁ ⅐ ⅛ ⅑ ⅒ ⅟ ½ ⅓ ¼ ⅕ ⅙`.
- **Long-press popups are locale-scoped and separately indexed.** [FlorisBoard `org.florisboard.localization/popupMappings/en.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.localization/popupMappings/en.json) gives, for example: `a → [æ, ã, å, ā, à, á, â, ä]`; `e → [ē, ê, é, è, ë]`; `o → [õ, ō, œ, ø, ò, ö, ó, ô]`; `s → [ß]`; punctuation key `~right` has `main: ","` and ordered `relevant: [&, %, +, ", -, :, ', @, ;, /, (, ), #, !, ?]`. The `uri` and `email` sections of the same file override the punctuation alternates.
- Functional long-press alternates are defined too: [FlorisBoard `popupMappings/default.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.localization/popupMappings/default.json) assigns Enter `main: ime_ui_mode_media` with alternates `compact_layout_to_right`, `ime_ui_mode_clipboard`; the left key has `ime_ui_mode_media` with `compact_layout_to_left`, `settings`. In other words **Enter and the layer-switch edge double as panel/tool launchers**.
- **Hints and settings** are explicit strings in [FlorisBoard `strings.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml): "Show hints" / "Displays each key's default long press key, if any, as a hint", "Hint placement" with six positions (`top_start`, `top_center`, `top_end`, `bottom_start`, `bottom_center`, `bottom_end`), "Long press timeout", "Multi tap highlight". Number-row preference text: "Show a number row above the character layout".
- **One-handed mode** exists as a toggle with movable keyboard, labeled buttons "Move keyboard to the left/right" and "Close one-handed mode" ([`strings.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml); preference key `keyboard__one_handed_mode` in [`prefs_keyboard.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/xml/prefs_keyboard.xml)).
- **Theming** is data-driven: separate day/night theme groups, accent colour (Material You), sunrise/sunset switching for automatic theme mode, and a named "one-handed panel" styleable element ([`strings.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml)).
- **Media panels**: emoji/clipboard are implemented as IME UI modes (`ime_ui_mode_media`, `ime_ui_mode_clipboard`) reachable from key popups ([`popupMappings/default.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.localization/popupMappings/default.json)); strings show emoji history, preferred skin tone/hair style, and clipboard copy/cut/paste quick actions ([`strings.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml)).

### Inferences

- The cleanest transferable shape is: `Layout = rows<Key>`, `Key = {label, action, width, modifiers?, alternates?, hint?}`, plus a `LayerSet` linking `letters ↔ symbols ↔ symbols2 ↔ numeric`, with a separate "functional row" composition unit.
- `variation_selector` (field type overrides a single key's label/action) and `shift_state_selector` (a key's shifted form) are two orthogonal concerns and should be modelled separately.
- Keeping alternates in a locale mapping file means the same geometry can serve many languages; a small package can ship the same idea as a simple `Map<String, List<KeySpec>>` overlay.
- Character alternates are **ordered by relevance**, not by keyboard position: e.g. `a` begins with rarer `æ ã å` and ends with common accents. A package should preserve order rather than sort alphabetically.

### Gaps

- The FlorisBoard docs mirror does not fully document the popup-merger algorithm (how `main`/`relevant` positions map to swipe directions); GitHub PRs/issues discuss it, but no definitive spec was found.
- No official statement was found that FlorisBoard suppresses predictions in password fields; its layout system supports `password` as an input type only via selectors in the HeliBoard-derived format, not in FlorisBoard's own JSON examples reviewed here.
- The docs mirror is not on the project's own domain; official docs at `docs.florisboard.org` were not reachable for the layout-system page during this research.

---

## Key Question 3 — HeliBoard: does the same convention hold in a third keyboard?

### Takeaway

Yes. HeliBoard (an open-source AOSP-keyboard derivative) independently uses the same core conventions — three-row QWERTY, a separate two-row symbol layer plus a second symbol layer, an optional number row whose Shift state yields symbols, a dedicated numeric layout for numeric fields, and long-press popups — while adding explicit field-type selectors including `password`.

### Cited Findings

- HeliBoard defines these secondary layout types: **functional** (shift/space/comma/action around the main layout), **Symbols** (from `?123`), **More symbols** (from `=\<`, `~ [<` on tablets), **Numbers** (when the field requests numeric but not phone), **Numpad** (from the symbols layout's `12/34` key), **Phone** and **Phone symbols**, **Number row**, and **Emoji bottom row / Clipboard bottom row** single-row layouts. — [HeliBoard wiki: Layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)
- When the number row setting is off, **the top line of the Symbols layout is replaced by the number row** — the same reuse trick as SwiftKey, implemented differently. — [HeliBoard wiki: Layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)
- **QWERTY simple-format layout** — [HeliBoard `main/qwerty.txt`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/main/qwerty.txt): rows `q w e r t y u i o p` / `a s d f g h j k l` / `z x c v b n m`.
- **Symbols simple-format layout** (first token is the key, later tokens are its ordered popup alternates) — [HeliBoard `symbols/symbols.txt`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/symbols/symbols.txt):
  - Row 1: `%`→[‰], `\`, `|`, `=`, `[`, `]`, `<`, `>`, `{`, `}`
  - Row 2: `@`, `#`, `$$$` (local currency, with four currency popups), `_`→[%, ‰], `&`, `-`→[–, ⁻, —, ·], `+`→[±, ⁺], `(`→[⁽, <, {, []], `)`→[⁾, >, }, ]], `/`
  - Row 3: `*`→[†, ‡, ★], `"`, `'`, `:`, `;`, `!`, `?`→[¿]
  - `$$$` is explicitly documented as a currency placeholder that substitutes the local currency and supplies the first four extra currencies as popups. — [HeliBoard wiki: Layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)
- **Functional row** — [HeliBoard `functional/functional_keys.json`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/functional/functional_keys.json): row 1 `shift` (width 0.15) | placeholder | `delete` (0.15). Row 2: `symbol_alpha` (0.15) | `variation_selector` `default: comma`, `email: @`, `uri: /` | language switch (if enabled) | emoji key (if enabled) | numpad key (symbols layer) | space | D-pad / symbol switch | `period` | `action` (0.15).
- **Numeric layout** — [HeliBoard `number/number.json`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/number/number.json): `1 2 3 -` / `4 5 6 space` / `7 8 9 delete` / bottom row `variation_selector` comma-or-`.` (date/time/datetime), `0`, separator selector (`.` default, `/` date, `:` time), `enter`. The time/datetime separator supplies AM/PM popups in a fixed two-column order. This is a near-exact match to FlorisBoard's numeric grid.
- **Number row** — [HeliBoard `number_row/number_row.json`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/number_row/number_row.json): each key is a `shift_state_selector`; unshifted `1…0` with fraction/superscript popups, `manualOrLocked` gives `! @ # $ % ^ & * ( )`. Identical shifted-symbol mapping to FlorisBoard's number row.
- **Key widths** are fractions of screen width: `width: 0.1` means 10%; default is `0` interpreted as `-1` (expand) for space, `0.17` for number layouts, `0.1` phones and `0.09` tablets; if a row's widths exceed 1 they are rescaled. — [HeliBoard wiki: Layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)
- **Field-type conditional keys**: `variation_selector` supports `datetime`, `time`, `date`, `password`, `normal`, `uri`, `email`, `default`; `case_selector`, `shift_state_selector`, `keyboard_state_selector` and `layout_direction_selector` also exist. — [HeliBoard `layouts.md`](https://github.com/HeliBorg/HeliBoard/blob/main/layouts.md)
- Popups support explicit ordering aids: `!autoColumnOrder!N`, `!fixedColumnOrder!N`, `!hasLabels!`, `!needsDividers!`, `!noPanelAutoPopupKey!`; a code can be hidden from hints with `labelFlags: 1073741824`. — [HeliBoard wiki: Layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)
- Emoji and clipboard are separate views with their own bottom rows; emoji long-press can show the emoji's description; toolbar keys (undo etc.) can be placed in layouts. — [HeliBoard wiki: Preferences](https://github.com/HeliBorg/HeliBoard/wiki/3.-Preferences); [HeliBoard wiki: Layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)

### Inferences

- Three independent products agree on the "functional frame": Shift and Backspace in the top functional row, layer switch at bottom-left, space in the middle of the bottom row, action/Enter at bottom-right. This is a safe default for a package.
- The fact that HeliBoard exposes `password` as a selector case (not a wholly separate layout) suggests a small package can implement field-aware labels/actions with one selector primitive rather than many special layouts.
- Offering both a numeric-pane layout and a number row is a convention, not a redundancy: the pane is used for explicit numeric fields and the row for quick numeric entry in text.

### Gaps

- No primary source was found describing how HeliBoard decides _which_ layout to auto-open for an OTP field specifically (as opposed to generic numeric/password types).
- HeliBoard's exact long-press gesture geometry (radial vs row) is documented only through popup-order flags, not a formal spec.

---

## Key Question 4 — What the keyboards agree on, and what is product-specific

### Takeaway

There is strong agreement on geometry and layer topology, moderate agreement on long-press hints, and wide divergence on shells (toolbars, predictions, themes, panels) and on how password fields are handled.

### Cited Findings

- **Three-row QWERTY:** FlorisBoard `10 / 9 / 7` keys ([`qwerty.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/characters/qwerty.json)) and HeliBoard the same ([`qwerty.txt`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/main/qwerty.txt)); SwiftKey's help screenshots show a QWERTY letters pane ([Microsoft setup page](https://support.microsoft.com/en-us/swiftkey-keyboard/how-to-set-up-microsoft-swiftkey-keyboard)).
- **Functional frame:** FlorisBoard and HeliBoard both put `shift | placeholder | delete` on a row above the bottom row, and `view_symbols/symbol_alpha` bottom-left, space centre, Enter bottom-right ([FlorisBoard `charactersMod/default.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/charactersMod/default.json); [HeliBoard `functional_keys.json`](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/functional/functional_keys.json)). SwiftKey independently places shift at the lower left with `123` below it, and emoji at the lower right ([Microsoft accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)).
- **Number access:** all three offer both a number row and a symbol/number pane. SwiftKey: row toggle plus top/left/right placement on pane ([Microsoft](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-the-number-row-on-off-in-microsoft-swiftkey-keyboard)); FlorisBoard: `NUMERIC_ROW` extension plus `NUMERIC`/`NUMERIC_ADVANCED` modes ([FlorisBoard docs mirror](https://bramburn.github.io/florisboard/docs/technical/layout-system)); HeliBoard: number row plus Numbers/Numpad panes and top-line replacement ([HeliBoard wiki](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)).
- **Two symbol layers:** FlorisBoard `symbols` + `symbols2` ([`western.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western.json), [`western_additional_symbols.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western_additional_symbols.json)); HeliBoard `Symbols` + `More symbols` ([HeliBoard wiki](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)). SwiftKey documents a single "number & symbols" pane, not a second one ([Microsoft](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-the-number-row-on-off-in-microsoft-swiftkey-keyboard)).
- **Shifted number row = symbols `! @ # $ % ^ & * ( )`:** FlorisBoard and HeliBoard both encode this exactly ([FlorisBoard row](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/numericRow/western_arabic.json); [HeliBoard row](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/number_row/number_row.json)).
- **Long-press hints:** all three expose secondary characters via long press; badges are optional in SwiftKey ([Microsoft](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-on-off-symbols-on-my-keyboard)) and FlorisBoard ([`strings.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml)); HeliBoard supports per-key hint suppression ([HeliBoard wiki](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)).
- **Password fields:** SwiftKey suppresses prediction and learning in password fields ([Microsoft privacy](https://support.microsoft.com/en-us/swiftkey-keyboard/microsoft-swiftkey-keyboard-privacy-questions-and-your-data)); HeliBoard has a `password` variation-selector case ([HeliBoard `layouts.md`](https://github.com/HeliBorg/HeliBoard/blob/main/layouts.md)); no equivalent statement was found for FlorisBoard in the reviewed sources. No keyboard in this sample defines a dedicated OTP layout.
- **Accessibility labels:** Microsoft documents exact spoken labels for layer switches, emoji and "alternative characters available" ([Microsoft accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)); FlorisBoard defines content descriptions for one-handed controls ([`strings.xml`](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml)); Android guidance requires per-element descriptions ([Android accessibility](https://developer.android.com/guide/topics/ui/accessibility/apps.html)).
- **Product-specific:** SwiftKey's prediction bar, Flow gesture typing, cloud account/themes, Toolbar Customizer, Bing/Tone/Chat/GIF/Sticker/Translator panels and Incognito mode ([Microsoft Toolbar](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard)) have no analogue in the two open-source projects' layout data. Conversely, fully user-editable JSON/TXT layouts, `width` fractions, selectors and placeholder mechanics ([HeliBoard wiki](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts); [FlorisBoard docs mirror](https://bramburn.github.io/florisboard/docs/technical/layout-system)) are engineering mechanisms rather than user-visible conventions.

### Inferences

- Consensus set worth treating as "the convention": 10/9/7 letter rows; Shift + Backspace above the bottom row; layer switch bottom-left; space centre; Enter bottom-right; two symbol panes; optional top number row; long-press alternates with optional hint badge; field-type overrides for email/URI/number/password.
- Divergence set: where the `123` key sits (SwiftKey below Shift vs others bottom-left in a functional row); number-pad position; whether hints are theme-dependent; whether there is a prediction bar or toolbar at all; how much of the layout is user-editable.

### Gaps

- No reliable source gave the exact pixel/dp key dimensions of SwiftKey; only the resize feature is documented.
- The three sources disagree on whether a second symbol pane is universal (two of three have one), so "two symbol layers" is a strong but not unanimous convention.

---

## Key Question 5 — Material Design / Android / Apple HIG guidance on keyboard accessibility, touch targets, minimum key size, reduced motion and screen-reader labels

### Takeaway

Platform guidance sets minimum _control_ target sizes (48dp Android, 44pt iOS default / 28pt minimum) and screen-reader labelling rules, but does not prescribe a virtual-keyboard-specific key size; reduced motion is an explicit OS setting that custom UI should respect.

### Cited Findings

- Android: every interactive element should have a focusable/touch target of **at least 48dp × 48dp**; larger is better; custom interactive elements must set this themselves. — [Android: Make apps more accessible](https://developer.android.com/guide/topics/ui/accessibility/apps.html)
- Android: supply a `contentDescription` conveying **purpose and result, not visual detail**; use `Role` semantics so screen readers announce the element type; keep descriptions unique; avoid redundant "button" suffixes; mark decorative elements as hidden. — [Android: Make apps more accessible](https://developer.android.com/guide/topics/ui/accessibility/apps.html)
- Android: text contrast minimum **4.5:1** below 18sp (or bold below 14sp) and **3:1** otherwise. — [Android: Make apps more accessible](https://developer.android.com/guide/topics/ui/accessibility/apps.html)
- Material Design 3: recommends touchscreen targets of **7–10 mm**, and says accessible targets should retain a minimum **48 × 48 dp** even when the visual icon is smaller. — [M3: Accessibility designing](https://m3.material.io/foundations/designing/structure); [M3: Grids & spacing / density](https://m3.material.io/foundations/layout/grids-spacing/density)
- Apple HIG: iOS/iPadOS default control size **44 × 44 pt**, minimum **28 × 28 pt**; spacing counts as much as size (about 12 pt padding with a bezel, 24 pt around bezel-less visible edges); support simpler gestures, provide on-screen alternatives to gestures, and label elements for Voice Control/VoiceOver/Switch Control. — [Apple HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility.md)
- Apple HIG: when **Reduce Motion** is on, reduce automatic/repetitive animations (zoom, scaling, peripheral motion), tighten springs, track animations to gestures, prefer fades over axis transitions. — [Apple HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility.md)
- Apple HIG: check contrast in both light and dark appearances; WCAG AA guidance cited is 4.5:1 for text up to 17pt, 3:1 for 18pt or bold text; system-defined colours adapt to Increase Contrast and dark mode. — [Apple HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility.md)
- SwiftKey's own implementation satisfies part of this with a high-contrast theme claimed to meet WCAG 2.0 AAA and TalkBack announcements for layer switches, shift state and alternate-character availability. — [Microsoft accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)

### Inferences

- A Flutter keyboard should set explicit `Semantics` labels on **special keys only** (letters are self-labelling), mirroring SwiftKey's spoken strings: e.g. "symbols and numbers keyboard", "letters keyboard", "caps lock enabled", "alternative characters available", "emoji keyboard".
- Reduced-motion behaviour matters most for the layer cross-fade/slide and long-press popup animation; a fade or instant swap when `MediaQuery.disableAnimations` is true follows Apple's advice.
- Aim key hit targets at 48×48dp-equivalent where the layout allows; on a phone, a row of ten keys at ~40dp wide is below that, so the practical compromise is the platform keyboards' approach: fill the row width, keep vertical key height generous, and avoid shrinking for cosmetics. (This is an inference, not a published keyboard-specific standard.)

### Gaps

- No platform guidance specific to **virtual keyboard** key size was found; the numbers above are generic control guidance.
- Material Design's reduced-motion wording was not retrieved verbatim from an official page; the reduced-motion bullet list above is from Apple HIG only.

---

## Key Question 6 — Adopt vs. avoid for a small Flutter keyboard package

### Takeaway

Adopt the shared geometry and a small declarative layer model; avoid prediction, cloud theming, user-editable layout files and gesture/AI panels unless they become explicit product requirements.

### Cited Findings

- All three products use some form of declarative rows/keys data with separators for special keys and placeholders: FlorisBoard JSON ([`qwerty.json`](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/characters/qwerty.json)), HeliBoard JSON/TXT ([HeliBoard wiki](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)), SwiftKey's settings-driven add/remove of row options ([Microsoft setup](https://support.microsoft.com/en-us/swiftkey-keyboard/how-to-set-up-microsoft-swiftkey-keyboard)).
- Ordered alternates are a documented, inspectable part of two open-source projects' data ([FlorisBoard en.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.localization/popupMappings/en.json); [HeliBoard symbols.txt](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/symbols/symbols.txt)); SwiftKey exposes only the _visibility_ of the hint, not editing of the set ([Microsoft](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-on-off-symbols-on-my-keyboard)).
- Field-aware single-key overrides (email `@`, URI `/`, numeric layouts, password suppression) are present in all three ecosystems ([FlorisBoard docs mirror](https://bramburn.github.io/florisboard/docs/technical/layout-system); [HeliBoard layouts.md](https://github.com/HeliBorg/HeliBoard/blob/main/layouts.md); [Microsoft privacy](https://support.microsoft.com/en-us/swiftkey-keyboard/microsoft-swiftkey-keyboard-privacy-questions-and-your-data)).
- Touch-target and semantics requirements are platform-level, not product-level ([Android accessibility](https://developer.android.com/guide/topics/ui/accessibility/apps.html); [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/accessibility.md)).

### Inferences

**Worth adopting (small, high-value):**

1. A baked-in set of 4–6 layouts built from the same row model: letters (10/9/7), symbols (two rows), more-symbols (three rows), numeric keypad (3×4), number row, and optionally phone. This matches the union of FlorisBoard and HeliBoard data.
2. A stable functional frame across layers: Shift / placeholder / Backspace row; layer-switch / comma / language-or-emoji / space / period / action bottom row. Swap _labels and actions_, not positions, when changing layer — FlorisBoard's modifier files demonstrate this directly.
3. Ordered alternates as data (`main` + ordered `relevant`), with optional hint badge placement and configurable long-press timeout. This is the one mechanism all three share.
4. A single field-type selector primitive (normal/email/uri/numeric/phone/password/date/time) that can (a) pick a layout and (b) relabel one key — comma → `@` or `/` is the canonical example in both open-source projects.
5. Semantics labels for special keys and reduced-motion-aware layer transitions; platform-driven light/dark colours rather than a theme store.
6. Expose the number row as an opt-in _decoration_ applied to any layer, as SwiftKey and FlorisBoard do, instead of hard-coding it into every layout.

**Too complex or product-specific for a small package:**

1. Prediction, autocorrect, gesture typing, learned dictionaries, account/cloud sync and Incognito — SwiftKey's core differentiators ([Microsoft setup](https://support.microsoft.com/en-us/swiftkey-keyboard/how-to-set-up-microsoft-swiftkey-keyboard)).
2. The expandable toolbar, AI panels (Tone/Chat/Search/Translator), GIF/sticker marketplaces, photo themes — [Microsoft Toolbar](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard).
3. A general runtime layout editor / external JSON/TXT loading with width fractions, placeholder expansion, groupId popup merging, and five selector classes — powerful but a product in itself ([HeliBoard wiki](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts); [FlorisBoard docs mirror](https://bramburn.github.io/florisboard/docs/technical/layout-system)).
4. One-handed/float/thumb/split modes as first-class features — useful later, but they multiply layout geometry ([Microsoft Toolbar](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard); [FlorisBoard one-handed strings](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml)).
5. Locale-specific popup-mapping extension systems; a small package can ship a handful of built-in alternate sets instead of an extension package.

### Gaps

- No evidence was found about how much of this a Flutter package can inherit from platform IME APIs versus reimplementing; that is an implementation question outside this research scope.
- Cost/benefit of supporting RTL layouts was not estimated, though both open-source projects encode `layout_direction_selector` for it ([FlorisBoard symbols](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western.json); [HeliBoard layouts.md](https://github.com/HeliBorg/HeliBoard/blob/main/layouts.md)).
