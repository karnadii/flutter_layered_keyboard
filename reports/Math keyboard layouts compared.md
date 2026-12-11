# Math keyboard layouts compared — and what ours should change

Synthesis of the four research notes in `research_notes/Math keyboard layouts compared/`
(`desmos.md`, `geogebra.md`, `ti_calculators.md`, `solver_apps.md`), grounded against our
current layout in `example/lib/math_keymap.dart` (host behaviour in
`example/lib/math_example.dart`, snippets in `example/lib/math_labels.dart`).

**Our constraint, stated once:** our editor has no boxed-template field editor. Templates are
plain-text snippets (`sqrt()`, `()/()`, `sum(, )`) inserted with the cursor placed after or
inside (`example/lib/math_example.dart:33-60`, `_insertSnippet` with a per-snippet
`cursorBack`), and composing text is linear — the cursor moves by tap, arrows, or our
trackpoint sensor. Every recommendation below is implementable in that model, or is
explicitly marked **[needs a real template editor]**.

Citation URLs are carried over from the research notes; exact grid coordinates that the
notes could not verify from text sources are *not* invented here (see §6).

---

## 1. Executive summary: seven patterns every popular keyboard shares

1. **Digits and basic operators are pinned; everything else is transient.**
   TI-84 and TI-Nspire never hide digits/operators — layering is one-shot modifiers
   (2nd/ALPHA, ctrl) and transient overlays (menus, palettes) that never replace the
   number pad. Desmos *Graphing*'s main pane keeps x/y, `a²`, `a^b`, brackets,
   inequalities, `|a|`, √, π and operators on the default pane. GeoGebra's 123 panel
   carries a permanent right-hand numeric block. The counter-example proves the rule:
   Desmos *Scientific* replaces the whole key area per tab and its docs must reassure
   users that “the numeric buttons disappear when you switch over to the ABC or FUNC
   tabs” ([Khan Academy: How do I use the Desmos scientific calculator?](https://support.khanacademy.org/hc/en-us/articles/50149983278093-How-do-I-use-the-Desmos-scientific-calculator)).

2. **Switching is by visible tabs/menus, never by invisible latches.**
   GeoGebra: a switcher strip (123, f(x), ABC, #&¬, close, optional Commands).
   Desmos Scientific: a top-row tab bar (main/abc/func, ARIA tabs). TI-Nspire: labelled
   palette *keys* (trig, π, template, catalog, ?!). TI-84 layers are printed on the
   keycaps and mirrored in cursor/status glyphs. No product latches a function layer
   invisibly — the TI notes distil it as “one-shot for functions, latch only for text
   runs” (TI-84: 2nd one-shot, ALPHA latchable only; CX II: only Caps Lock latches).

3. **Templates are inserted, then filled — in the products that have a 2-D editor.**
   Desmos, GeoGebra (editor-base), TI-Nspire, WolframAlpha Math Input, Symbolab (pad
   buttons carry □ placeholders) and MathType all insert a structured template with
   slots/boxes and park the cursor in the first box; `→`/Tab exits, `↑`/`↓` move between
   numerator/denominator or limit boxes, tap places the cursor in a box. *Our model is
   the linear approximation of this pattern* (see §5.3 for what that costs).

4. **Type-the-name conversion is the expert path everywhere except TI-84.**
   Desmos rewrites typed `sqrt`, `frac`, `int`, `sum`, `abs`, `log_`, `pi`, `theta`,
   `infty`… into templates/symbols; GeoGebra's editor converts `/`, `^`, `_`, `|`, `√`
   triggers and its Input Bar has command autocomplete; TI-Nspire converts `theta`,
   `pi`, `infinity`, `abs(...)`, `sqrt(...)` on Enter; WolframAlpha autotransforms `/`,
   `^` and Wolfram Language into 2-D templates; MathType Autoformat does `a^b` and
   recognizes typed `tan`. TI-84 is the deliberate exception (“do not spell it out…
   L O G types the variables L·O·G”) — and it pays for that with printed legends, which
   do not exist on glass.

5. **Constants have a home; Greek is either typed, paneled, or paletted — never chorded.**
   π is a first-class key on Desmos (both calculators), GeoGebra 123, and TI-Nspire's π
   palette (π, i, ∞, θ, °). e/ℯ sits on GeoGebra 123 and as TI legends. Beyond that:
   Desmos = type `tau`, `theta`, `infinity`, `degrees`; GeoGebra = a hidden fifth
   *Greek panel* (α–ω + final sigma, uppercase via Shift/CapsLock) reached by an αβγ
   key inside ABC; TI-Nspire = Catalog ▸ Symbols / symbol palette; TI-84 = memorised
   chords (π = 2nd+^, e = 2nd+÷, i = 2nd+., θ = ALPHA+3) — the single most-taught
   “where is…” friction point in the TI notes.

6. **Cursor keys are always on the keyboard; history and Ans are first-class.**
   GeoGebra puts ←/→/⏎ on *every* panel's control row; Desmos added on-keypad arrows
   for touch (API v1.5); Photomath navigates with top-row arrows; TI/Nspire have arrow
   pads / touchpads. History: TI-84 and CX II scroll entry history with ▲/▼ and paste
   with ENTER; both have a dedicated last-answer key (Ans / `ans`); Desmos's expression
   list *is* the history (`ans` typed/clicked in Scientific). No solver keyboard
   documents a symbol-name **search box** except MathType's special-character picker
   (by Unicode value/category in the current Web editor) — search, where it exists, is
   *browse a headed list* + *type the name*.

7. **The long tail is duplicated, reachable two ways, with alphabetical backstop.**
   TI-84 duplicates every shortcut template in a full menu and keeps CATALOG (one
   alphabetical list of *every* command) behind everything; CX II globals give most
   templates three routes (ctrl chord, template palette, Catalog ▸ Templates).
   Desmos Graphing replaced categorized tabs with **one flat scrolling panel with
   section headings** (API v1.7.0) — browse-first, scroll to “Calculus”, tap. The
   Symbolab complaint cluster (hold-to-type `x`, π on another tab, forced tab return)
   is the documented cost of exiling everyday keys off the home tab.

---

## 2. Per-app layouts

### 2.1 Desmos Graphing Calculator

- **Organization.** Keypad hidden by default behind **Show Keypad** (bottom-left, or
  Alt/Ctrl+K). Three panes: `123` main pane (default), `ABC`, and a **functions panel**
  opened from the keypad's `functions` button. The panel is a single flat, scrolling,
  section-headed list — “Buttons appear in a single flat panel rather than in categorized
  tabs” (API v1.7.0) ([Desmos API Change Log](https://www.desmos.com/api/changelog);
  [Khan Academy: How do I use the Desmos graphing calculator?](https://support.khanacademy.org/hc/en-us/articles/50150090994701-How-do-I-use-the-Desmos-graphing-calculator)).
- **Always visible (on the main pane).** Indexed live-graph text lists, in traversal
  order: `x y a² a^b 7 8 9 ÷ functions ( ) < > 4 5 6 × |a| , ≤ ≥ 1 2 3 − ABC √ π 0 . = +`
  — row/column grouping is *not* stated in the source ([Desmos calculator graph pufslu6zxd](https://www.desmos.com/calculator/pufslu6zxd)).
  Corroborated by walkthroughs ([Desmos graphing calculator app overview (YouTube transcript)](https://www.youtube.com/watch?v=2eX0pdhbM6g)).
  The test-restricted variant describes the blue **Enter** key as confirming input ([Acely ACT Desmos Calculator Guide (2026)](https://junilearning.com/act/act-desmos-calculator)).
- **Switching.** ABC button swaps the pane (letters, θ “at the very bottom”, subscript,
  factorial, brackets/braces, tilde); the functions button opens the panel over the
  keypad. Physical typing works in every pane.
- **Template entry.** Boxed templates: `/` or ÷ builds a stacked fraction, `a^b` drops
  the cursor into the exponent, `sqrt`/`cbrt`/`nthroot` build radicals (index first,
  then → under the root), `int`/`sum`/`prod` build bound/integrand boxes (`int` then
  lower, upper, integrand, dx), `|a|` template, function menu picks insert `name(` with
  cursor inside ([Desmos Scientific Calculator User Guide](https://help.desmos.com/hc/en-us/articles/47067799244941-Desmos-Scientific-Calculator-User-Guide);
  [Desmos Graphing Calculator Keyboard Shortcuts](https://www.desmos.com/graphingshortcuts?lang=en);
  [Desmos Integrals](https://help.desmos.com/hc/en-us/articles/4406810279693-Integrals)).
- **Cursor movement.** ←/→ character-wise, ↑/↓ numerator↔denominator, Tab exits the
  current block, Home/End block/expression ends, Shift+arrows select; parentheses
  auto-close — type *past* the auto-inserted `)` with →, don't type your own
  ([Desmos Graphing Calculator Keyboard Shortcuts](https://www.desmos.com/graphingshortcuts?lang=en);
  [Khan Academy: How do I use the Desmos scientific calculator?](https://support.khanacademy.org/hc/en-us/articles/50149983278093-How-do-I-use-the-Desmos-scientific-calculator)).

### 2.2 Desmos Scientific Calculator

- **Organization.** Three peer **tabs** replacing the whole key area: **main** (classic
  numeric pad centre; exponents, roots, fractions, |·| and basic trig on the left),
  **abc** (full QWERTY + punctuation + π character + `!` at the bottom), **func**
  (logs, trig + inverse trig, stats).
- **Always visible.** Only the tab bar (main/abc/func at the top of the keypad) and the
  RAD/DEG toggle near it (DEG default in Scientific, radians default in Graphing).
  Digits **disappear** on abc/func ([Khan Academy: How do I use the Desmos scientific calculator?](https://support.khanacademy.org/hc/en-us/articles/50149983278093-How-do-I-use-the-Desmos-scientific-calculator);
  [Desmos Scientific Calculator User Guide](https://help.desmos.com/hc/en-us/articles/47067799244941-Desmos-Scientific-Calculator-User-Guide)).
- **Switching.** Tap the tab; the three mode buttons follow the ARIA tab pattern
  (only the selected button in tab order) ([Desmos API Change Log](https://www.desmos.com/api/changelog)).
- **Template entry / cursor.** Same boxed-template model and shortcut table as
  Graphing (`frac`, `sqrt`, `^`, `_`, `abs`…); on-keypad arrow keys were added for
  touch editing (API v1.5) ([Desmos API Change Log](https://www.desmos.com/api/changelog);
  [Desmos Scientific Calculator Keyboard Shortcuts](https://www.desmos.com/scientificshortcuts?lang=en)).
- **Constants/Ans.** π button on main (+ π char on abc); `e`, `τ`, `∞`, `°`, Greek by
  typing (`pi`, `theta`, `tau`, `infinity`, `degrees`); `i` appears only in Complex
  Mode, which also adds `real/imag/conj/arg`. `ans` is clickable/typed for the previous
  result; the expression list is the history; undo/redo stack is 100 states ([Desmos Scientific Calculator](https://help.desmos.com/hc/en-us/articles/4404602552205-Scientific-Calculator);
  [Desmos Scientific Calculator User Guide](https://help.desmos.com/hc/en-us/articles/47067799244941-Desmos-Scientific-Calculator-User-Guide);
  [Desmos Supported Functions](https://help.desmos.com/hc/en-us/articles/212235786-Supported-Functions)).

### 2.3 GeoGebra Classic (HTML5 `TabbedKeyboard`)

- **Organization.** One tabbed keyboard: switcher strip **123 | f(x) | ABC | #&¬**
  (special symbols) + close (✕ persists “keyboard not wanted”) + optional **Commands**
  “more” button. A **Greek panel has no tab** — reached by the αβγ key inside ABC, back
  via ABC. Opens on the 123 tab; the ANS variant of 123 (with an `ans` key, no `z`/`ℯ`
  in some slots) is selected instead when the focused field requests ANS. Total height
  is a constant 221px incl. switcher ([TabbedKeyboard.java](https://github.com/geogebra/geogebra/blob/main/source/web/keyboard-web/src/main/java/org/geogebra/keyboard/web/TabbedKeyboard.java);
  [KeyboardSwitcher.java](https://github.com/geogebra/geogebra/blob/main/source/web/keyboard-web/src/main/java/org/geogebra/keyboard/web/KeyboardSwitcher.java);
  [KeyboardType.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-base/src/main/java/org/geogebra/keyboard/base/KeyboardType.java)).
- **123 panel (4 rows; 4-key left block + spacer + 5-key numeric block).**
  R1 `x y z π | 7 8 9 × ÷`; R2 `x² ^ √ ℯ | 4 5 6 + −`;
  R3 `< > recurring-decimal mixed-number | 1 2 3 = ⌫`;
  R4 `( ) | , | 0 . ← → ⏎` ([DefaultKeyboardModelFactory.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-base/src/main/java/org/geogebra/keyboard/base/model/impl/factory/DefaultKeyboardModelFactory.java);
  [MathKeyboardFactory.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-base/src/main/java/org/geogebra/keyboard/base/model/impl/factory/MathKeyboardFactory.java)).
  Note: cursor ←/→ and ⏎ are *on the panel*, in the numeric block's bottom row.
- **f(x) panel (4 rows).** R1 `sin cos tan | % ! $ °`;
  R2 `sin⁻¹ cos⁻¹ tan⁻¹ | { } ≤ ≥`;
  R3 `ln log₁₀ log_b | Derivative Integral 𝒊 ⌫`;
  R4 `eˣ 10ˣ ⁿ√ | aₙ _ ← → ⏎` ([FunctionKeyboardFactory.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-base/src/main/java/org/geogebra/keyboard/base/model/impl/factory/FunctionKeyboardFactory.java)).
  The *Scientific* variant appends a return-to-123 action to most f(x) keys, so typing
  a function drops you back on the numeric panel ([ScientificFunctionKeyboardFactory.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-scientific/src/main/java/org/geogebra/keyboard/scientific/model/ScientificFunctionKeyboardFactory.java)).
- **ABC / Greek / Special.** ABC: locale QWERTY rows, bottom row led by Shift/CapsLock,
  control row `αβγ , ( ) ␣ ← → ⏎`. Greek: `φςερτυθιοπ / ασδϕγηξκλ / ζχψωβνμ` with
  Shift/CapsLock, control row led by ABC. Special (#&¬): ∞ ≟ ≠ ∧ ∨ ¬ ⊗ [ ] / ∥ ⟂ ∈ ⊂ ⊆ ∠
  → ⌈⌉ ⌊⌋ / point·vector·matrix templates \ & @ # currency ⌫ / ; : ' " ′ ″ ← → ⏎
  ([GreekKeyboardFactory.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-base/src/main/java/org/geogebra/keyboard/base/model/impl/factory/GreekKeyboardFactory.java);
  [SpecialSymbolsKeyboardFactory.java](https://github.com/geogebra/geogebra/blob/main/source/shared/keyboard-base/src/main/java/org/geogebra/keyboard/base/model/impl/factory/SpecialSymbolsKeyboardFactory.java)).
- **Template entry / cursor.** Mostly *not* dedicated keys: the editor converts trigger
  chars (`/`→fraction, `^`→superscript box, `_`→subscript, `√`→sqrt, `|`→abs) and
  command strings (Integral/Derivative/point/vector/matrix) into boxed templates.
  Panels provide only ←/→ (↑/↓ buttons exist but are placed only on the Vector/Matrix
  InputBox panel) ([InputController.java](https://github.com/geogebra/geogebra/blob/main/source/shared/editor-base/src/main/java/org/geogebra/editor/share/controller/InputController.java);
  [CursorController.java](https://github.com/geogebra/geogebra/blob/main/source/shared/editor-base/src/main/java/org/geogebra/editor/share/controller/CursorController.java)).
- **Command entry.** Input Bar autocomplete: type ≥2–3 letters, Enter accepts and parks
  the cursor inside the brackets, Tab cycles, matching is substring-based in current
  versions ([Changelog 6.0](https://geogebra.github.io/docs/reference/en/Changelog_6_0/);
  [Accessibility – Help Center](https://help.geogebra.org/hc/en-us/articles/20048444963869-Accessibility)).

### 2.4 TI-84 Plus CE

- **Organization.** Five-zone physical keypad, **no hidden home layer**: digits and
  `+ − × ÷ ( ) , .` are primary keycaps forever (even in menus, digit keys select menu
  items 1–9). Everything else is (a) a printed blue 2nd or green ALPHA legend, (b) a
  numbered menu from a dedicated key (MATH, CALC, STAT, VARS, MATRIX, LIST, TEST,
  ANGLE, CATALOG…), or (c) an ALPHA+F-key shortcut menu.
- **Switching/layering.** 2nd = one-shot (cursor glyph + status bar), ALPHA = one-shot,
  2nd+ALPHA **latches** ALPHA-lock only; there is no 2nd-lock. Letters are spread
  one-per-key across the whole keypad in reading order — optimized for single-letter
  variables, terrible for words ([TI-84 Plus CE Getting Started Guide](https://cadl.org/application/files/9915/3211/6400/TI84_Plus_CE_GettingStarted_EN.pdf);
  [Classic Graphing 84 keyboard table](https://sviewstudios.com/trident/app/help/manual/ti84/keyboard.html)).
- **Templates.** Fraction n/d (`ALPHA Y=` → FRAC, or MATH▸FRAC), √ is the *only*
  direct-key template (2nd+x²) plus `x²`, `x⁻¹`, `^`; ³√/ˣ√/Σ/logBASE/nDeriv/fnInt/abs
  live in MATH menu tabs (MATH/NUM/CMPLX/PROB/FRAC on CE), duplicated in the
  ALPHA+WINDOW (FUNC) shortcut menu; hyperbolics only in the alphabetical CATALOG.
  Fill boxes with ▶/▼, exit with ▶ ([TI-84 Plus Guidebook (APH mirror), Ch. 2](https://tech.aph.org/Orion%20TI-84%20Plus%20Documents/TI-84%20Plus%20Guidebook/HTML/TI-84%20Plus%20Guidebook.html);
  [TI-84 Plus CE Getting Started Guide](https://cadl.org/application/files/9915/3211/6400/TI84_Plus_CE_GettingStarted_EN.pdf)).
- **Constants/Greek.** π = 2nd+^, e = 2nd+÷, i = 2nd+., θ = ALPHA+3 (or Pol mode's
  mode-dependent `X,T,θ,n` key); °/′/″ in the ANGLE menu; spelling a function name
  types variables — there is **no type-the-name entry**.
- **Cursor/history.** 2-D cursor: arrows move box-to-box inside templates, ▶ exits
  level by level; default cursor *overwrites* (DEL deletes at cursor; 2nd+DEL = INS
  insert toggle). ▲/▼ scrolls entry history even after CLEAR, ENTER pastes; `Ans`
  (2nd+(−)) and ENTRY (2nd+ENTER) are dedicated ([TI-84 Plus Guidebook (APH mirror), Ch. 1](https://tech.aph.org/Orion%20TI-84%20Plus%20Documents/TI-84%20Plus%20Guidebook/HTML/TI-84%20Plus%20Guidebook.html)).

### 2.5 TI-Nspire CX II

- **Organization.** Computer-like model: always-letter keys (A–Z *alphabetical*, not
  QWERTY — exam rules), digits centre-keypad flanked by math keys, one-shot `ctrl`,
  Touchpad, and labelled **palette keys**: `trig`, `π`, `?!` (marks), a **template
  palette key** (24 templates), and a **Catalog key** (6 tabs: commands A–Z, functions,
  symbols, templates, library, help). Work lives in Documents → Problems → Pages;
  `menu` trees are per-app ([TI-Nspire CX II Reference (Geocam)](https://geocam.cloud/cheatsheets/ti-nspire-cx-ii-reference.html);
  [TI-Nspire Keypad's Three Zones (Dummies)](https://www.dummies.com/article/technology/electronics/graphing-calculators/ti-nspire-keypads-three-zones-183497/)).
- **Always visible.** Digits/operators and letters simultaneously — there is no alpha
  layer to exit; `ctrl` chords (printed blue) give fraction (ctrl+÷), √ (ctrl+x²),
  ⁿ√ (ctrl+^), log-base and e^ templates on the very keys you'd expect.
- **Template entry.** Template-first: insert shape, dashed boxes, arrows/Tab between
  boxes, ▶ back to baseline (esp. from exponent box). Trig needs `trig` ▸ palette ▸
  enter; π/i/θ/∞/° need the π key ▸ palette ▸ enter; any other Greek via
  Catalog ▸ Symbols or ctrl+catalog symbol palette ([TI-Nspire CX Reference Guide](https://www.wcu.edu/WebFiles/PDFs/hunter-library/circulating-hardware/TI-Nspire_ReferenceGuide_EN.pdf)).
- **Cursor/history.** As TI-84 box navigation, but `del` *backspaces* and insertion is
  default (modern text-field convention); ▲/▼ history scroll + ENTER copies the entry;
  `ans` = ctrl+(−) ([TI-Nspire CX II Reference (Geocam)](https://geocam.cloud/cheatsheets/ti-nspire-cx-ii-reference.html)).
- **Typed shortcuts.** Typing `theta`, `pi`, `infinity`, `abs(...)`, `sqrt(...)`,
  `arcsin(...)` on the entry line converts to symbol/form on Enter — the CX II, unlike
  the TI-84, *does* accept typed names ([TI-Nspire CX Reference Guide, p. 214](https://www.wcu.edu/WebFiles/PDFs/hunter-library/circulating-hardware/TI-Nspire_ReferenceGuide_EN.pdf)).

### 2.6 WolframAlpha

- **Organization (web).** A **Math Input** tab beside Natural Language under the query
  box: topic-tabbed **templates** (basic math, calculus and sums, vectors/matrices,
  trigonometry…) with fill-in “pads”, plus a symbols pane kept for π, ∞, θ-type glyphs.
- **Always visible.** Nothing pad-like on web — physical keyboard is assumed; on touch,
  on-screen arrows navigate pads. The mobile app *historically* (2010) used four
  shift-switched keyboards (default / math / Greek / symbol) derived from server-log
  frequency; the current app's layers are not textually documented (see §6) ([WolframAlpha Blog (2010)](https://blog.wolframalpha.com/2010/02/05/a-new-way-to-type-on-the-wolframalpha-app);
  [Wolfram, Math Input resources](https://www.wolframalpha.com/math/math-input)).
- **Template entry.** Template-first, linear-as-shortcut: type `/` or `^`, or full
  Wolfram Language (`Integrate[Sin[xy],x,y]`), and it autotransforms to the same 2-D
  template; templates nest; mismatched brackets are highlighted in place ([Wolfram Blog, Math Input (2021)](https://blog.wolfram.com/2021/08/26/a-new-way-to-ask-wolframalpha-questions-with-math-input/)).
- **Cursor.** Tab/arrows between pads; touch arrows provided. Natural-language/action
  words substitute for command search.

### 2.7 Symbolab

- **Organization.** Keyboard-first solver: type directly, use the built-in **Scientific
  Pad** (“easily enter in your problem”), photo upload, or examples. Help documents the
  pad only by video; Symbolab's own legacy `full_pad.html` enumerates nine tabs —
  Basic, αβγ, ABΓ, sin cos, ≥÷→, x̄ℂ∀, ∑∫∏, matrix, H₂O — plus a trailing numeric
  mini-pad ([Symbolab Help](https://www.symbolab.com/help);
  [Symbolab, full_pad.html](https://www.symbolab.com/full_pad.html);
  [Symbolab, Calculus Calculator](https://www.symbolab.com/solver/calculus-calculator)).
- **Templates.** Boxed at the button level: `□/□`, `√□`, `∫_▭^▭`, and *separate
  buttons* for ∬, ∭, double/triple definite integrals, `lim_{x→∞}`, `d²/dx²`, `(□)''`,
  fixed-size matrices — variants are distinct template buttons, not holds
  ([Symbolab, full_pad.html](https://www.symbolab.com/full_pad.html)).
- **Constants/Greek/cursor.** π/e/θ/∞ on the pad tabs (θ in the lowercase-Greek tab);
  cursor mechanics for boxes on touch are not textually documented. User reviews
  cluster on tab-hopping: hold-to-type `x`, π exiled to another tab with forced return
  ([Symbolab App Store reviews](https://apps.apple.com/us/app/symbolab-ai-math-solver-app/id876942533?see-all=reviews)).

### 2.8 Briefly: Photomath, MathType, MyScript

- **Photomath** is camera-first; the manual keyboard is a bottom-anchored calculator
  pad on the Calculator screen: tap to enter a sign, **top-row arrows** to move, `↵`
  for a new line (systems), advanced functions under **chips at the top**, further
  variants by **holding dotted buttons**; ° is reached via the trig button; all
  grouping is forced to parentheses ([Photomath Help, Use Math keyboard](https://support.google.com/photomath/answer/14335006?hl=en)).
  It is a *repair tool for scans* (pen-edit reopens the pad), which explains the
  flattened pad ([Photomath Help, Scan and edit](https://support.google.com/photomath/answer/14333327?hl=en)).
- **MathType Web (Wiris)** is the fullest structured editor: a 10-tab toolbar
  (General, Symbols, Arrows, Greek/letters/numbers, Matrices, Scripts, Decorations,
  Big operators, Calculus, Contextual) of symbols and slot-templates, type-directly
  with Autoformat (`a^b`, `/`, `(`), click/arrow slot navigation with “smart deleting”
  (first ⌫ at a boundary highlights, second deletes — vendor-documented cursor-trapping
  is the main complaint). Symbol search = a Unicode-value/category picker, *not* name
  search in the current Web editor. Handwriting mode converts to Classic with a
  documented round-trip loss ([Wiris, Toolbar and icons](https://docs.wiris.com/en_US/interface-and-controls-mathtype-web/toolbar-and-icons);
  [Wiris, Create and edit equations](https://docs.wiris.com/en_US/creating-and-editing-equations-mathtype-web/creating-equations-with-mathtype-web);
  [Wiris, Insert special characters](https://docs.wiris.com/en_US/creating-and-editing-equations-mathtype-web/insert-special-characters)).
- **MyScript Math** has no keyboard model to copy: pen-first ink on an expandable
  canvas, `=` triggers solving, editing is tap/lasso/scratch/resize — the canvas *is*
  the keyboard ([MyScript Help, Handwriting experience](https://help.myscript.com/math/overview/handwriting-experience);
  [MyScript Help, Editing your content](https://help.myscript.com/math/create-and-manage-your-content/edit-equations/)).
  (Its blog's “handwriting up to 3× faster” claim rests on a vendor-cited study not
  independently verified in the notes.)

---

## 3. Comparison table

| App | Switching model | Always-visible keys | Template style | Greek access | Constants access | Cursor navigation | Command search / typed names |
|---|---|---|---|---|---|---|---|
| **Desmos Graphing** | 123 pane + ABC pane + functions *panel* (flat scroll, sections) | x, y, a², a^b, digits, ÷, ( ), < >, ×, \|a\|, ≤ ≥, −, √, π, 0 . = + on main pane; blue Enter confirms | Boxed templates (`frac`, `sqrt`, `int`, `sum`…) | θ on ABC pane; rest by typing (`theta`, `tau`…) | π key on main pane; e/τ/∞/° by typing; i only in Complex Mode | ←→, ↑↓ in/out of boxes, Tab exits block, tap-to-place, touch arrows (Scientific) | No search box documented; type-the-name conversion is the mechanism; panel is browse-only |
| **Desmos Scientific** | 3 peer tabs main/abc/func, ARIA tab bar | Tab bar + RAD/DEG only; digits vanish on abc/func | Same boxed templates as Graphing | Alphabet on abc (θ placement unverified); typing works | π button (main) + π char (abc); `ans` click/typed; i in Complex Mode | As Graphing; on-keypad arrows (v1.5) | No search; typed names (`sqrt`, `ans`, `frac`…) |
| **GeoGebra Classic** | Switcher tabs 123 / f(x) / ABC / #&¬ + hidden Greek panel (αβγ key), + Commands button | Full 123 panel incl. ← → ⏎; f(x)/ABC/#¬ replace it (Scientific f(x) returns to 123 on pick) | Editor converts trigger chars/commands to boxed templates; point/vector/matrix template keys on #&¬ only | Own panel: α–ω+ς, φ/ϕ; uppercase via Shift/CapsLock | π, ℯ on 123; 𝒊, ° on f(x); ∞, ∠ on #&¬; `ans` key on ANS variant | ←/→ on every panel; ↑/↓ only on Vector/Matrix InputBox panel; editor handles vertical box moves | Input Bar autocomplete (≥2–3 chars, substring match current); Commands button opens command list |
| **TI-84 Plus CE** | Printed legends: 2nd one-shot, ALPHA one-shot + A-Lock latch; numbered menus + CATALOG | Digits, +−×÷(),^,x²,x⁻¹ **never hide** | Menu-pasted templates (MATH tabs, FRAC/FUNC shortcuts, duplicated); only √ direct | θ = ALPHA+3; no other Greek letters needed by name set | π=2nd^, e=2nd÷, i=2nd. (memorised chords); Ans=2nd+(−), ENTRY=2nd+ENTER | 2-D box arrows, ▶ exits; overwrite default (DEL at cursor, INS toggle); ▲▼ history + ENTER paste | No typed names (spelling = variables); CATALOG alphabetical backstop + Catalog Help |
| **TI-Nspire CX II** | Palette keys (trig, π, ?!, template, catalog) + ctrl one-shot; Documents▸Problems▸Pages | Digits + letters simultaneously; ctrl chords on expected keys | Template-first: palette/catalog/ctrl-chord inserts dashed boxes | Symbol palette / Catalog▸Symbols; θ also in π palette | π key palette (π,i,∞,θ,°); e/i are letter keys; `ans`=ctrl+(−) | Box-to-box arrows/Tab, ▶ to baseline; backspace-delete; ▲▼ history + ENTER copy | Typed shortcuts convert (`theta`, `pi`, `abs(`, `sqrt(`… on Enter); Catalog tabs incl. symbols/templates |
| **WolframAlpha** | Math Input tab beside Natural Language; topic-tabbed templates (web); 2010 app: shift-switched keyboards | Web: none (physical keyboard assumed); symbols pane for π/∞ | Pads with slots, nestable; `/`,`^`, Wolfram Language autotransform to 2-D | Symbols pane (θ, π in vendor example); app Greek keyboard (2010) | π, ∞ kept as symbols; e insertion undocumented in fetched text | Tab/arrows between pads; on-screen arrows on touch | No symbol search; natural language + action words are the “search” |
| **Symbolab** | Scientific Pad tabs (legacy: 9 tabs incl. Basic, αβγ, ABΓ, sin cos, ≥÷→, ∑∫∏, matrix) | Trailing numeric mini-pad in legacy pad source; current pad video-only (§6) | Boxed-placeholder buttons (□/▭); ∬∭/limits/matrices as separate buttons | Full lowercase + uppercase Greek tabs (legacy pad) | π, θ, ∞, e on pad tabs | Not textually documented for touch boxes | Search icon finds calculators/topics, not glyphs; examples teach syntax |
| **Photomath** | Bottom calculator pad; advanced **chips** on top; hold dotted keys for variants | Base pad (digits/operators) always at bottom of Calculator screen | Linear rendered-expression entry; screenshot-only key map for integrals etc. | Not documented in fetched help text | ° via trig button/chip; radians default | Top-row arrows over rendered expression; ↵ = new line | None documented; camera/scan is the alternative entry |
| **MathType Web** | 10-tab toolbar (General…Contextual), tabs jumpable Alt/Ctrl+1…0 | Editing area + toolbar; physical keyboard assumed | Slot templates; wrap-selection and nest; scaling fences | Greek/letters/numbers tab (lowercase, expanded uppercase, double-struck…) | Symbols tab (π ∞ ∂ ∆ ∇, degree, primes…) + named functions in Calculus tab | Click slot, ↑/↓ between slots, Home/End per context; smart deleting | Special-char picker by category/Unicode (legacy: name search); Autoformat typing |
| **MyScript Math** | Pen-first; no keyboard documented | Canvas only | Ink recognition → typed/calculated expression | Handwritten | Handwritten | Tap object, lasso, scratch-erase, corner-resize | None; `=` solves |

---

## 4. Critique of our current layout

Current state (`example/lib/math_keymap.dart`, read in full): three layers × 5 rows —
`123` home (variables/templates left block, numeric block right, relations row, control
row with `fx`/`ABC`), `fx` (trig/logs/calculus/sets), `abc` (digit row + QWERTY + wide
Shift/space/Enter). Greek = lowercase-glyph corner hints + long-press alternates on ABC
keys (`_greekForLetter`). Two floating sensors at four-key corners, sized 0.65: a
trackpoint (direction arrows) and an 8-item radial quick-functions menu (`ƒ`), anchored
on every layer between rows 0–2, columns 2–3. Enter is a regular 1-wide key on home/fx
(1.5-wide on ABC), unaccented in the example. Templates are host snippets
(`example/lib/math_example.dart:33-60`).

**W1 — Digits disappear on the fx layer (the Desmos Scientific anti-pattern).**
The fx layer's five rows contain no digit keys at all: entering `sin`, then the argument
`2`, costs fx → (pick sin) → `123` → type → possibly fx again. Every hardware design
(TI-84, CX II) and Desmos Graphing keep digits pinned; even GeoGebra's Scientific f(x)
panel auto-returns to 123 after a pick. Our ABC layer already proves the fix is cheap —
it carries a full 1–0 row. The fx layer is the only surface that breaks the rule, and it
is the layer used mid-expression most often.

**W2 — Functions hide behind a layer key + long-press alternates, not one visible panel.**
`sin/cos/tan/ln/log/√/∫/∑` are reachable three ways on home — fx layer key, radial drag,
or alternates on other keys (`mod`/`!` hide on the fraction key; `x³/x⁻¹` on `x²`;
`∛/ⁿ√` on `√`) — none of them discoverable without holding a key or dragging a 0.65-size
corner button. Desmos Graphing's settlement (one flat scrolling panel, headed sections,
tap to insert) and TI's “duplicate the daily tier, catalogue the rest” both beat
singleton alternates for learnability. Inverse trig (`sin⁻¹` etc.) exists only as
alternates on the fx layer; hyperbolics only there too.

**W3 — No command-name typing, although our composer architecture supports it.**
Typing `s-i-n` on ABC inserts the literal letters `sin` into the field; nothing converts
them. Desmos, GeoGebra, CX II, WolframAlpha and MathType all convert typed names
(`sin(`, `sqrt`, `pi`, `theta`, `frac`…). This is the expert path in every modern product
except TI-84 — whose no-typing design depends on printed keycap legends we don't have.
Note: the fix is *not* the suggestion strip as-is — picking a `Suggestion` replaces the
word and appends a trailing space (`_selectSuggestion`, `layered_keyboard.dart`), so the
cursor can never land inside `sin()`. The right hook is a `WordComposer`
(`TextInputHandler(wordComposer:)` → `InputComposer` word stage), specified in §5.1.

**W4 — The radial menu is undiscoverable and sits on our most valuable keys.**
The `ƒ` sensor floats at the shared corner of π/θ/xⁿ/√ (rows 0–1, cols 2–3) and the
trackpoint immediately below it (rows 1–2) — i.e. both sensors cut keycaps in the
primary template cluster; the code comments acknowledge floating regions “cut the
keycaps around it”. No researched product uses a radial for primary functions: the
closest mechanisms are Photomath's visible chips + hold-for-variant, TI-Nspire's
labelled trig/π palette keys, and Desmos's visible `functions` button. A 0.65-size
unlabeled corner glyph that must be drag-discovered fails that bar.

**W5 — No discrete cursor keys on home or fx; the sensor is the only affordance.**
Home and fx have no ←/→ keys (ABC's bottom row has none either — `123 fx ( ) ␣ ⏎`).
GeoGebra puts ←/→/⏎ on *every* panel; Desmos added touch arrows; Photomath's arrows are
top-row. Our trackpoint is a genuine differentiator (4-direction, vs GeoGebra's
left/right only) and fits the CX II touchpad lineage — but as the *sole* cursor
affordance it is undiscoverable, hard for switch/D-pad users (a project invariant), and
its floating anchor obscures labels (W4). Tap-to-place in the host field partially
compensates, but mid-template navigation in our linear model (numerator → tapping the
second `()` of `()/()`) is exactly where a visible → earns its place.

**W6 — Frequency tiers are inverted on home.**
Row 4 of home is a dedicated relations row (`< > ≤ ≥`, then `≠ ! ∞ e`) — five rows means
relations outrank `sin/cos/ln/log` (absent from home entirely), the arrow keys (absent),
and `0`/`.` (demoted to the bottom row beside the layer keys, far from the numeric
block's 1-2-3). Research consensus puts relations one tier down: Desmos Graphing has
`< > ≤ ≥` on the main pane but *interleaved with operators*; GeoGebra puts `< >` on 123
and `≤ ≥` on f(x), `≠` on Special; TI-84 exiles all relations to the TEST menu; CX II
to menus. Meanwhile our variables are tiered oddly too: `x` primary with `y/z/t` as
long-press alternates, `y` primary with `a/b/c` as alternates — Desmos Graphing gives
`x` *and* `y` primary keys; `a`, `b`, `z` should not require a hold.

**W7 — Duplication without a rule; snippet cursor offsets are inconsistent.**
`!` appears three times on home alone paths (fraction alternate, row-4 primary, fx
primary); `∞`, `≠`, `≤` are primary on both home and fx; `√` is home primary, fx
alternate, and radial item; `eⁿ/10ⁿ` are both home alternates and fx primaries.
Worse, the host snippet table's `cursorBack` values don't consistently land where
intended (`math_example.dart:33-60`): `sum(, )` (back 4) lands *before* the `(`;
`prod(, )` (back 5) lands between `o` and `d` of `prod`; `diff(, )` (back 4) lands
before its `(`; `matrix` (back 9) lands after the first cell's comma, not at its start —
while `sqrt()`/`abs()`/`()/()` land correctly inside. In a boxed editor this class of
error cannot exist; in our linear model the table *is* the template system and must be
audited as one (recomputed values in §5.1).

**W8 — Constants are present but buried; `ans`/CLR and ° need the recorded nuance.**
To be precise against the brief's examples: we *do* have `ans` (primary on home and fx)
and `°` (π alternate on home, primary on fx row 4) — the weakness is placement, not
absence. `°` on home requires long-pressing π; `e` is primary but `τ` is only a π
alternate and `i` only a θ alternate on home (primary on fx). `CLR` exists only as a
long-press alternate *on the ans key* — an undiscoverable and dangerous place for a
destructive action (TI's Ans is a chord, GeoGebra's `ans` is a labelled key, Desmos's
is a click/typed word; none hide Clear inside it). Typed `a-n-s` on ABC inserts literal
text (fine for a parser-backed host, dead text otherwise) — see W3.

**W9 — No history pattern anywhere.**
TI-84/CX II: ▲/▼ scrolls past entries, ENTER pastes; dedicated Ans/ENTRY. Desmos:
persistent expression list you can re-reference by name. Ours: the host field keeps its
text and the toolbar has undo/redo, but there is no way to re-insert a previous
expression or a previous *snippet* (Symbolab's Notebook is the solver-side equivalent).
In a linear text field this is host-owned data — the keyboard can only offer the surface
(§5.1 puts History in the functions panel, fed by the host).

**W10 — Enter doesn't confirm; mode has no visible state.**
Enter is a regular square key on home/fx (the `withTonalStyles(accentTheme:)` support
exists in `math_keymap.dart` but the example passes only `numpadTheme`, so nothing is
accented). Desmos's test variant calls out its *blue* Enter; GeoGebra's ⏎ is a bottom-row
control on every panel; TI ENTER is oversized. Our own design invariant says a fill on a
bar button means prominent — Enter is the one prominent action and doesn't use it.
Relatedly there is no RAD/DEG (or any mode) affordance: Desmos Scientific (toggle by the
keypad), TI MODE row, and CX II (always-visible document setting) all surface angle mode;
ours would have to be host state, but the keyboard should at least reserve the concept
(§5.1) rather than burying ° as an alternate.

Also noted, minor: ABC spends a full row on digits (1–0) inside a 5-row layer — the
“full QWERTY cost in height” — while GeoGebra's ABC is 4 rows with *no* digit row and
Desmos Scientific's abc likewise drops digits. Our digit row is defensible (W1's fix
logic) but should be a conscious trade, costed in §5.2. Greek-by-alternate with corner
hints is, by contrast, genuinely good: it covers all 24 lowercase letters (+ς, χ) in
zero extra rows, vs GeoGebra's entire hidden panel — keep it.

---

## 5. Redesign proposal

### 5.1 Primary recommendation — Desmos-Graphing-style: pinned home, functions *panel*, typed names

**Structure (3 surfaces, 2 layers):**

| Surface | Mechanism | Notes |
|---|---|---|
| `123` home layer (default) | Keymap layer, **4 rows** | Always returns here; digits never leave it |
| `abc` letters layer | Keymap layer, 5 rows (unchanged except bottom row, §below) | Greek stays as corner-hint alternates on Latin keys |
| `math-functions` | **`KeyboardPanel`** (`openPanel`), whole key area, toolbar kept | One scrolling headed list + search; closing returns to the *same layer and cursor* — the panel never changes the layer stack, so digits are never “lost” |
| Switcher | **Toolbar tabs** `KeyboardToolbarTab.layer('123')` / `.layer('abc')` + a Functions toolbar item (`openPanel`) | Mode is always legible (selected-tab tint = TI status-glyph lesson); layer keys deleted from layer bottom rows. Toolbar already carries undo/redo in `MathKeyboard` — extend it, add Clear there (W8) |

The panel widget is host/example code modelled on the existing `EmojiSearchPanel`:
search box at the bottom of the panel header area, keys below it redirected into the
search target via `KeyboardPanelContext.redirectTextTo`, `keyLayerName: 'abc'` so the
letters layer shows under the panel, Field/Panel caret toggle copied from the emoji
panel. Picking an item must dispatch the *custom action* through the controller
(`controller.tapKey(...)`, the `MenuPanel._dispatch` pattern) — **not** `commitText`,
which would drop the cursor at the end of the inserted text instead of inside `()` —
then close the panel. The host's existing `_insertSnippet` then handles cursor placement
exactly as today. `KeyboardPanel` with no `keyLayerName` fills the key area at the same
height, so opening Functions doesn't resize the keyboard.

**Home layer, row by row** (4 rows; left block of 4 + spacer gap + 5-key numeric/control
block — the GeoGebra 123 geometry, which our current grid already uses):

| Row | Left block (variables / templates / relations) | | | | Numeric + control block | | | | |
|---|---|---|---|---|---|---|---|---|---|
| 1 | `x` | `y` | `π` (alt: τ, °, ∞) | `θ` (alt: φ, i) | gap | `7` | `8` | `9` | `×` | `÷` (alt: /, %) |
| 2 | `x²` (alt: x³, x⁻¹) | `xⁿ` (alt: xₙ, 10ⁿ, eⁿ) | `√` (alt: ∛, ⁿ√) | `a/b` (alt: !, mod) | gap | `4` | `5` | `6` | `+` (alt: ±) | `−` |
| 3 | `(` (alt: [, {) | `)` (alt: ], }) | `\|x\|` (alt: ‖x‖, ⌊x⌋, ⌈x⌉) | `=` (alt: ≈, :=, ≠, ≤, ≥) | gap | `1` | `2` | `3` | `,` | `⌫` |
| 4 | `ƒ⋯` Functions (panel) | `ABC` | `e` | `ans` | gap | `0` | `.` | `←` | `→` | `⏎` **accent-filled** |

What moved and why:

- **Relations demoted** (W6): `< > ≤ ≥ ≠` leave their row; `≠ ≤ ≥` become alternates on
  `=` and primary entries in the panel's Relations section. `<`/`>` are in the panel too;
  if the team disagrees, `<`/`>` can swap with the `(` alternates — but one tier must give
  to buy W5's arrows and the `0 . ← → ⏎` control row.
- **`y` promoted, `a/b/c/z/t` demoted honestly:** `x`,`y` primary (Desmos); `z`,`t` move
  to the panel's Constants section as single-char inserts ($z$, $t$ are one tap in the
  panel or typed on ABC); `a`,`b`,`c` remain available on ABC. (Current `y`-key alternates
  `a b c` are deleted — ABC already types them.)
- **`0` joins the numeric block** (GeoGebra row 4), ending the bottom-row exile; `ans`
  moves to row 4 left block beside `e` (GeoGebra's ANS variant also puts `ans` in the
  bottom-left control area). `CLR` alternate deleted from `ans`; Clear becomes a toolbar
  item next to undo/redo.
- **Enter is accent-filled and a first-class control-row key** (W10): pass `accentTheme`
  to the existing `MathKeymap.withTonalStyles(...)` when building the example/host theme
  (support already exists — `math_keymap.dart:195-234`); keep Enter 1-wide here (the
  5-wide control row `0 . ← → ⏎` is GeoGebra's exact arrangement) and 1.5-wide accent on
  ABC as today.
- **Cursor (W5): discrete ←/→ on home (and ABC bottom row) *plus* retained trackpoint.**
  The trackpoint is our differentiator and the CX II touchpad lineage — keep the sensor
  (`DirectionBinding.arrows()`, same binding on every layer), but **re-anchor it astride
  the spacer gap** (the four-key corner spanning the gap column between the left block
  and the numeric block, rows 3–4), so it cuts the inner corners of `=`/`1`/`e`/`0`
  rather than sitting on π/θ/√. Verify the exact `KeyId`s and cutout with goldens before
  committing — the principle (anchor on the gutter, not on templates) is the
  recommendation. ↑/↓ on the trackpoint keep their host meaning in linear text
  (line movement in a multiline field); they do **not** fake numerator/denominator jumps
  **[needs a real template editor — §5.3]**.

**ABC layer changes (only these):** bottom row becomes
`␣(wide) , ( ) ← → ⏎(wide, accent)` mirroring GeoGebra's ABC control row — i.e. delete
the `123`/`fx` layer keys (toolbar tabs replace them), add ←/→. Digit row, QWERTY rows,
Shift/⌫ widths, Greek hints/alternates: unchanged. Height grows 4→5 rows on ABC only;
`LayeredKeyboard.bodyUnits` exists precisely for layers of differing height — test both
and screenshot.

**Functions panel contents** (one scroll, headed sections; every item dispatches the
existing custom actions / snippets, so `math_labels.dart` KaTeX faces carry over):

1. **Frequent** — sin, cos, tan, ln, log, √, ∫, ∑, π, ans *(the old radial eight, now visible)*
2. **Trig** — sin cos tan csc sec cot · sin⁻¹ cos⁻¹ tan⁻¹ csc⁻¹ sec⁻¹ cot⁻¹ · sinh cosh tanh csch sech coth
3. **Logs & powers** — ln, log, log₂, log₁₀, exp, eⁿ, 10ⁿ, 2ⁿ, xⁿ, xₙ, ⁿ√
4. **Calculus & big operators** — ∫, ∬, ∮, d/dx, ∂/∂x, lim, ∑, ∏ *(with corrected snippets, below)*
5. **Number** — |x|, ‖x‖, ⌊x⌋, ⌈x⌉, abs, floor, ceil, min, max, mod, gcd, lcm, round, !
6. **Constants & Greek** — π, τ, e, i, ∞, °, θ, φ, α…ω (single-char inserts; the common
   Greek stay one long-press away on ABC/home alternates)
7. **Relations, sets & logic** — < > ≤ ≥ ≠ ≈ ∈ ∉ ⊂ ⊆ ∪ ∩ ∀ ∃ ¬ ∧ ∨ ⇔ → ⇒ ℝ ℤ ℕ
8. **Matrices** — 2×2, 3×3 (snippet per size, cursor in first cell)
9. **History** — host-supplied previous expressions; tap re-inserts at cursor (W9)

Search filters the same list by name (`sin`, `sqrt`, `theta`, `int`, `pi`…) — this is
the MathType-picker lesson applied with names instead of Unicode, and it costs nothing
beyond the emoji-search pattern we already ship.

**Typed function names in the field (W3) — `MathWordComposer` host stage.**
Implement as a `WordComposer` plugged into `TextInputHandler(wordComposer:)` (the
pipeline already routes through it; `math_example.dart` currently uses the default).
Behaviour, in our linear model:

- Read the word run before the cursor (letters/digits, same rule as
  `SuggestionQuery.wordRange`).
- Triggers: typing `(` after a known name, or a delimiter (space, `+ − × ÷ , =`…) after
  a known constant/template word, **consumes** the trigger and replaces the word range
  with the existing host snippet, cursor inside per the audited `cursorBack` table.
  `(` is swallowed (snippet already contains it); a delimiter after a constant is then
  inserted after the snippet (`pi`+`+` → `π+`); a delimiter after a template word is
  swallowed (cursor is inside the `()`).
- Trigger table (reusing `math_example.dart` snippets): `sin cos tan asin acos atan sinh
  cosh tanh csc sec cot exp ln log log2 log10` → `name()` · `sqrt` → `sqrt()` ·
  `cbrt` → `cbrt()` · `nthroot`/`root` → `root(, )` · `abs norm floor ceil` → `name()` ·
  `frac` → `()/()` · `sum` → `sum(, , )`, `prod` → `prod(, , )`, `int` → `int(, , )`,
  `iint` → `iint(, , )`, `diff` → `diff(, )`, `partial` → `partial(, )` (new two-slot
  forms; cursor in the *first* slot) · `lim` → `lim()` · constants: `pi`→π, `theta`→θ,
  `tau`→τ, `phi`→φ, `infty`/`infinity`→∞, `degrees`→°, `ans`→`ans` (text no-op; only
  meaningful for a parser-backed host).
- Auto-closed `)`: if the trigger-inserted snippet ends with `)` and the next char typed
  is `)` while the cursor sits before that inserted `)`, overtype it (move past, insert
  nothing) — the linear equivalent of Desmos's “arrow past the auto-inserted paren”.
  This is a small, testable rule in the same stage.
- Caveats to verify in implementation: the word stage only runs when
  `allowsWordWork(hints)` holds (autocorrect-enabled, prose input type — the math
  field's `TextInputType.none` is not in the excluded list, but confirm the example
  field's hints pass; if a host field sets autocorrect off, conversion silently stops —
  document it). Backspace after a converted snippet deletes one linear character, *not*
  the whole template **[needs a real template editor — §5.3]**.

**Snippet audit (W7)** — recompute every `cursorBack` as “characters from insertion
point to end of snippet” and lock with tests: `sum(, , )` → 5, `prod(, , )` → 5,
`int(, , )` → 5, `diff(, )` → 3, `partial(, )` → 3, `lim` → `lim()` back 1 (was `lim(`
back 0), `matrix 2×2` → `[[, ], [, ]]` back 10 (first cell, offset 2; was 9). Keep the already-
correct ones (`sqrt()`, `abs()`, `()/()` back 4, `root(, )` back 4).

**Deletes:** the entire `fx` layer and its keys (contents redistributed above); the
radial sensor, `_quickFunctions`, and its floating region (W4); trackpoint's old anchor;
bottom-row layer keys in all layers (toolbar tabs replace them); home relations row;
`%` primary (survives as ÷ alternate); `00`/`000` alternates on `0` (digits are one tap;
the popup slots are worth more — flag as the one judgment call to revisit if hosts
disagree); `ans`→CLR alternate; duplicate `! ∞ ≠ ≤` primaries; `a/b/c` alternates on
`y`; `f(x)=` macro key (moves to panel §9-adjacent “Algebra” or typed `f(x)=` on ABC —
host's choice, one line in the panel list).

**Files touched:** `example/lib/math_keymap.dart` (home rows, panel-open key, sensor
anchors, `MathLayerIds` drops `fx`), `example/lib/math_keyboard.dart` (toolbar tabs +
Functions/Clear items, `panels:` registration), new `example/lib/math_functions_panel.dart`
(emoji-search pattern), `example/lib/math_example.dart` (snippet audit + `wordComposer`),
`example/lib/math_labels.dart` (unchanged — faces reuse). Goldens: home/abc/panel.

### 5.2 Alternative — GeoGebra-style tabs (pure keymap, no panel widget)

Four toolbar tabs — **123 / f(x) / ABC / #&¬** — each a full layer at uniform 4-row
height: 123 as §5.1's home; f(x) = GeoGebra's f(x) rows verbatim (sin/cos/tan,
inverses, ln/log₁₀/log_b, °, 𝒊, eˣ/10ˣ/ⁿ√, aₙ, ←/→/⏎); #&¬ = relations/sets/logic +
∞/∠/∈/⊂… + matrix templates; Greek either stays as our ABC alternates (recommended —
GeoGebra's hidden fifth panel is its least discoverable surface) or becomes GeoGebra's
αβγ panel verbatim. Copy GeoGebra Scientific's trick: host returns to the 123 layer
after handling an f(x) function action (one-shot feel without a latch).

| | Primary (panel) | Alternative (tabs) |
|---|---|---|
| Digits while entering `sin(2)` | Never leave home (panel is transient) | Leave f(x) → 123 (auto-return softens, still 2 surfaces) |
| Discoverability | Panel list is self-describing; search by name | Every key visible in its tab — best for screenshots/docs |
| Height | Home 4 rows, ABC 5 (jump or `bodyUnits`) | Uniform 4 rows everywhere |
| Typed names | Included (`MathWordComposer`) | GeoGebra relies on Input-Bar autocomplete we don't have — would need the same composer work anyway |
| Host coupling | Host must register the panel (keymap alone is incomplete; unregistered `openPanel` no-ops) | Pure keymap — portable to any host with zero widgets |
| Long tail | Scroll + search (Desmos Graphing settlement) | Tab-hopping (Symbolab complaint pattern) for anything off-tab |

Choose the alternative only if the keymap must ship widget-free to arbitrary hosts, or
if the team prefers visible grids over scroll/search. Everything in §5.1 except the
panel mechanism (home rows, toolbar tabs, typed names, snippet audit, sensor moves,
accent Enter) applies unchanged to the alternative.

### 5.3 What would need a real template editor (explicit non-goals)

Do not promise these in the linear model: stacked fraction with ↑/↓ box navigation;
exit-template semantics for → (ours moves one character — from `()/()` numerator you
*type/tap* into the denominator, you don't arrow a box); Backspace deleting a whole
template at its boundary (MathType's smart-deleting) instead of one character;
wrap-selection-in-√/|x| (a host *could* wrap the current selection linearly — cheap,
worth doing, but it is not slot semantics); integral bounds rendered above/below the
∫ sign (ours are `int(, , )` slots in reading order); tap-into-matrix-cell-3 precision
(tap/cursor placement in plain text is approximate near commas). RAD/DEG mode state,
`ans` resolution, and History contents are host/parser data — the keyboard inserts the
text (`°`, `ans`, a pasted expression); evaluating or resolving it is the host's job.

---

## 6. Open questions / unverified gaps (carried over from the notes — not guessed)

**Desmos.** Exact row/column coordinates of Graphing's main pane, ABC pane, and each
functions-panel section (and section order): no citable text source enumerates them —
the indexed key *sequence* in §2.1 is traversal order, not grid geometry. `functions`
button top-right (Khan/web) vs “at the bottom” (app video): unresolved. Whether the
2026 functions panel has a search/filter field or a recents strip: no source mentions
either. `ans` in Graphing: Supported Functions lists it only under Four-Function —
treat as unverified. Long-press alternates on keypad keys: no official text source.
Web vs iOS/Android keypad differences, portrait-only and no-key-repeat claims:
anecdotal and conflicting with staff statements — unverified.

**GeoGebra.** Autocomplete trigger length (2 vs 3 chars), ranking, and whether it is
identical in Algebra/CAS/Graphing inputs: implementation not read; changelog lines are
the strongest current evidence. Whether Σ/Π template *keys* exist on Solver/InputBox
panels: not checked row-by-row. Classic 5 Java virtual keyboard contents and whether
Classic 6 *desktop* reuses the GWT `TabbedKeyboard` verbatim: unverified. Whether the
last-used panel persists across sessions: no persistence found in the keyboard module;
app-shell persistence not ruled out.

**TI-84 / CX II.** CE menu item *numbering* beyond verified items (abs = NUM 1;
MATH-tab list) and PRB positions: taken from pre-CE guidebook mirrors — verify on a
current CE before hard-coding. ALPHA-letter assignments (e.g. ln = S) rest on a
clean-room manual + guidebook lists, not a photographed CE keycap. CE F5 shortcut
scope, matrix row-separator keystroke, CX II palette *contents/order* (trig, π, ?!),
CAS vs non-CAS menu differences, per-app `tab` behaviour inside templates, history
lengths, and whether CX II OS 6.x (2025) changed palette/ctrl assignments: all
unverified in the notes (TI's own PDFs were bot-blocked; mirrors used).

**WolframAlpha / Symbolab / Photomath / MathType / MyScript.** WolframAlpha's current
app keyboard layers and Math Input tab/pad inventory (incl. ∫/∬/∭ forms and how `e` is
inserted) are screenshot-only in vendor pages; the only fully described app layering is
the 2010 post. Symbolab's current (2025–26) pad tabs/order: Help explains the pad by
video only — the nine-tab list in §2.7 is the legacy `full_pad.html`, not confirmed
current; its keyboard settings and touch box-cursor mechanics are likewise undocumented
in text. Photomath's chip names/order and hold-variants: screenshot-carried; Greek
access unverified. MathType's simplified WirisQuizzes student toolbar: no citable
enumeration exists. MyScript's “no keyboard” is argued from its help structure + one
review, not an explicit vendor statement for every build. Across all solvers: absence
of documented swipe-cursor gestures, scrollable strips, or in-keyboard recents in
fetched text is *absence in docs*, not proof of absence in UI.

**Implementation checks for §5.1 (ours, not the research's):** the astride-the-gap
trackpoint anchor's KeyIds/cutout; `bodyUnits` behaviour for 4-row home vs 5-row ABC;
`allowsWordWork` hints on the example math field (word-composer conversion depends on
it); panel-open behaviour when a host hasn't registered `math-functions`. Each is a
golden/test question, resolvable in an afternoon — unlike the gaps above.

---

*Sources: the four notes in `research_notes/Math keyboard layouts compared/` (`desmos.md`,
`geogebra.md`, `ti_calculators.md`, `solver_apps.md`), which cite Desmos Help/API/Khan
Academy, the GeoGebra open-source codebase (`geogebra/geogebra`) and Manual, TI
guidebooks via mirrors (TI PDFs were fetch-blocked during research), Wolfram/Wiris/
Symbolab/Photomath/MyScript vendor docs, and dated community sources flagged as such
inline. Our layout: `example/lib/math_keymap.dart`, `example/lib/math_example.dart`,
`example/lib/math_labels.dart`, `example/lib/math_keyboard.dart`.*
