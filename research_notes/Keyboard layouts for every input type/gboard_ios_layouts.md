# User-visible keyboard layout and interaction design: Gboard (Android/iOS) and stock Apple iOS keyboard

Source-quality note: Gboard's exact internals are not published, but it descends from AOSP LatinIME, whose layout XML is public and is used below as a close, explicitly-labelled proxy; where a claim is from Gboard-specific reporting or a screenshot rather than a Google doc, it is marked as such. Apple publishes the _input-trait contract_ (keyboard types, return-key labels, secure entry, content types) but not its key-grid data; exact iOS grids below come from community recreations of screenshots and are marked as such. The community sources disagree in small details; no claim here should be treated as an Apple/Google specification unless the URL is an official doc.

## 1. Exact QWERTY layer grid (US English)

### Takeaway

Both keyboards use a 4-row phone grid (10u wide in AOSP units): 10-letter top row, 9-letter row indented half a key, Shift + 7 letters + Backspace, and a functional bottom row with layer switch, punctuation, space and Enter. Gboard's AOSP lineage publishes exact widths (1u letters, 1.5u Shift/Backspace/layer-switch/Enter, 5u space); iOS keeps the same topology but uses a wider, labelled Return key and moves comma/period onto the Shift row on iPad-like layouts and into the bottom row on iPhone-like layouts.

### Cited Findings

- AOSP LatinIME `rows_qwerty.xml`: row 1 uses `latin:keyWidth="10%p"` (1u per key); row 2 also 1u per key but included with `latin:keyXPos="5%p"` (half-key indent); row 3 is a 15%-wide (`1.5u`) `shiftKeyStyle`, the 7 keys of `rowkeys_qwerty3`, and a `deleteKeyStyle` with `keyWidth="fillRight"` (also 1.5u over a 10u row); row 4 is `row_qwerty4`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_qwerty.xml)
- AOSP bottom row `row_qwerty4.xml`: `toSymbolKeyStyle` key at `15%p`, a comma key, `key_space_5kw` inserted at `keyXPos="25%p"` (a 5u spacebar), a period key, and `enterKeyStyle` with `keyWidth="fillRight"` (1.5u). So the row is `?123 (1.5u) , (1u) space (5u) . (1u) Enter (1.5u)`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/row_qwerty4.xml)
- AOSP `key_styles_common.xml`: Shift is `baseForShiftKeyStyle` with `noKeyPreview`, `preserveCase`, a sticky on/off background and a long-press alternate for caps lock; Delete is `isRepeatable|noKeyPreview`; the layer-switch keys `toSymbolKeyStyle` / `toAlphaKeyStyle` are functional-background, `noKeyPreview`, icon-or-label driven by string resources. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/key_styles_common.xml)
- Gboard-specific reporting: the dedicated number row is off by default, and with "long press for symbols" on, the top letter row carries digits and the other letter rows carry symbols as long-press hints; top-row digits are available by long-press even when the setting is off. [Source](https://www.androidauthority.com/gboard-settings-i-always-change-3723138); [Source](https://www.androidpolice.com/secret-android-keyboard-settings/)
- Gboard's `?123` is bottom-left and Enter is bottom-right on an accent-coloured "pill"; the pill is a **style tag**, not a drawable, and the shared bottom row is reused by about 97 layouts — evidence that the 1.5u/1u/5u/1u/1.5u proportions are a Gboard-wide convention. [Source](https://n810studios.com/gboard)
- iOS community recreation of the iPhone letters grid: functionality keys at ~0.13 of row width for Shift and Delete (≈1.3u), ~0.25 for the layer switch and Return, and a flexible spacebar; the switch key has an emoji alternate on long press, and there is an optional globe/language key. [Source](https://github.com/HeliBorg/HeliBoard/discussions/2180)
- A community iPad-style iOS layout expressed as rows: `q w e r t y u i o p {bksp}` / `a s d f g h j k l {enter}` / `{shift} z x c v b n m , . {shift}` / `{alt} {smileys} {space} {altright} {downkeyboard}` — note this variant puts Enter on row 2 and comma/period on row 3, unlike the phone variant. [Source](https://github.com/simple-keyboard/simple-keyboard-layouts/issues/23)
- The iPhone has no persistent number row; the iPad does. [Source](https://efkey.app/guides/ios-keyboard-with-number-row)
- A Gboard mod that emulates iOS widens Return to ~2 keys and shrinks it to ~1.5 keys in URL fields, keeping an arrow icon there; it also keeps Gboard's stock arrow/magnifier icons on non-letter keyboards. [Source](https://n810studios.com/gboard)
- Apple's official guide confirms tapping Shift or touching Shift and sliding to a letter for uppercase; double-tap/caps-lock is not documented on that page. [Source](https://support.apple.com/guide/iphone/type-with-the-onscreen-keyboard-iph3c50f96e/ios)

### Inferences

- A reproducible Gboard-like data table in 1u units is: row1 `q w e r t y u i o p` (10×1u); row2 `a s d f g h j k l` (9×1u, 0.5u left inset); row3 `Shift(1.5) z x c v b n m Backspace(1.5)`; row4 `?123(1.5) ,(1) space(5) .(1) Enter(1.5)`. The half-unit inset on row 2 is visible in AOSP's XML even though letter key labels live in included files.
- A phone-style iOS table is row1 `q…p` + Backspace on wide layouts; on the narrow phone layout: row2 `a…l`; row3 `Shift z…m Backspace`; row4 `123/emoji , space . Return`, with Return ~1.5–2u. Exact fractions are screenshot-derived, not official.
- The "primary key" is visually distinguished on both: Gboard by an accent pill, iOS by a wide blue Return key.

### Gaps

- No official Google or Apple document states the exact letter-key widths or the presence of a persistent number row per device class; the AOSP XML is the best primary evidence for Android, and the iOS figures are from a community recreation the author says is "not a 100% exact match".
- The exact iPhone letter-row key labels for punctuation on row 3 (comma/period positions by iOS version) were not confirmed by an official source.

## 2. First and second symbols layers, and layer toggling

### Takeaway

Both keyboards have exactly two symbols pages. Gboard's lineage (AOSP) has digits on page 1 plus `@ # $ % & - + ( )` and `* " ' : ; ! ?`, with `=\<` toggling page 2 (`~ \` | • √ π ÷ × ¶ ∆`, four currency keys, `^ ° = { }`, `\ © ® ™ ℃ [ ]`). iOS uses `123`→`#+=` with a different character order (`- / : ; ( ) $ & @ "`then`[ ] { } # % ^ * + =`…). Both return to letters with an`ABC` key in the same bottom-left position.

### Cited Findings

- AOSP `rows_symbols.xml`: symbols page 1 row 1 is 10 keys at 1u (`rowkeys_symbols1`); row 2 is indented 5%p (`rowkeys_symbols2`); row 3 starts with a 15%p `toMoreSymbolKeyStyle` key and ends with `deleteKeyStyle` `fillRight`; row 4 is a functional row: 15%p `toAlphaKeyStyle` ("ABC"), `row_symbols4`, `enterKeyStyle` `fillRight`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_symbols.xml)
- AOSP `rowkeys_symbols1.xml` keys reference `keyspec_symbols_1` … `keyspec_symbols_0`, i.e. digits `1 2 3 4 5 6 7 8 9 0`, each with `moreKeys`/`additionalMoreKeys`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols1.xml)
- AOSP symbols page 1 row 2 order: `@ #`, locale-selected currency key, `%`, `&`, `-` (popups `_ – — ·`), `+` (popup list), `(` `)`. Bottom row: `, _ space / .` with `.` having `…` as a long-press. Row 3: `*`, `"` (quote popups), `'` (quote popups), `:`, `;`, `!`, `?`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols2.xml); [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols3.xml); [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/row_symbols4.xml)
- AOSP `rows_symbols_shift.xml` mirrors the same geometry, with a 15%p `backFromMoreSymbolKeyStyle` key; `rowkeys_symbols_shift1` order is `~ \` | • √ π ÷ × ¶ ∆`(¶ has § as alternate, π has Π);`rowkeys_symbols_shift2`is four locale currency keys,`^`(arrow popups ↑↓←→),`°`(prime/double-prime),`=`(≠ ≈ ∞),`{ }`; `rowkeys_symbols_shift3`is`\ © ® ™ ℃ [ ]`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_symbols_shift.xml); [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols_shift1.xml); [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols_shift2.xml); [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols_shift3.xml)
- Gboard's second-page key is labelled `=\<` (other versions/locales show `=\~` or `=\&lt;`), and the first-page switch is `?123`; labels vary by version/language. [Source](https://symbolsaz.com/guides/special-characters-on-android); [Source](https://www.androidauthority.com/gboard-settings-i-always-change-3723138); [Source](https://wmkeyboard.pages.dev/typing/modes/)
- Gboard toggling loop reported by users: `?123` from letters → first symbols page → `=\<` → second page → `?123` back one page; `ABC` returns to letters; an additional `1234` key on page 1 opens a large number pad. [Source](https://www.maketecheasier.com/master-google-gboard-for-android); [Source](https://www.keyboardapps.net/gboard-symbols-access)
- iOS documented by third-party guides: tap `123` for numbers and common punctuation, then `#+=` for more symbols, then `ABC` to return; no third symbol page. [Source](https://www.simplymac.com/ios/iphone-keyboard-symbols-list); [Source](https://i5apps.com/iphone-keyboard-with-numbers-and-symbols-a-comprehensive-guide-2)
- iOS first symbols page recreated from screenshots (community, author says imperfect): row1 `1 2 3 4 5 6 7 8 9 0` (0 → °); row2 `- / : ; ( ) $ & @ "`; row3 `. , ? ! '` with popups `… ¿ ¡ ‘ ’ \``. Second page: row1 `[ ] { } # % ^ * + =`; row2 `_ \ | ~ < > € £ ¥ •`; row3 same `. , ? ! '`. Bottom row of both uses a wide layer key, optional emoji/globe, flexible space, and wide Return. [Source](https://github.com/HeliBorg/HeliBoard/discussions/2180)
- A Gboard mod that emulates iOS had to reorder the symbol pages, reflow the top row to a 5-key row, relabel `?123`→`123` and `=\<`→`#+=`, and keep the emoji key on the symbols page — direct evidence that the two products differ in symbol order and in key labels. [Source](https://n810studios.com/gboard)

### Inferences

- The universal pattern is a two-page cycle with the layer-switch key in the same physical corner: `letters → symbols-1 → symbols-2 → symbols-1`, plus a separate `ABC` key back to letters. Gboard's second-page key uses a _shift_ keycode to toggle (`toMoreSymbolKeyStyle` / `backFromMoreSymbolKeyStyle`), so its label can change while the physical key stays put.
- A reproduction should treat the symbol grids as per-layout data: digits are page-1 row 1 on both, but their long-press alternates and the order of the punctuation rows are product-specific.

### Gaps

- No official Apple page lists the exact iOS symbol rows; the order above is screenshot-derived and may differ across iOS versions/locales.
- The precise Gboard page-2 label (`=\<` vs `=\~`) and the currency keys chosen for a locale are not fixed across versions.

## 3. Numeric-only layouts vs number pads, and per-field changes

### Takeaway

Gboard has two numeric experiences: a large number pad reached from `?123` inside the full keyboard, and a field-selected numeric-only layout. iOS exposes a family of dedicated pads via `UIKeyboardType`: `numberPad`, `decimalPad`, `phonePad`, `namePhonePad`, `asciiCapableNumberPad`, `numbersAndPunctuation`, plus `emailAddress`, `URL`, `twitter` and `webSearch` variants that keep letters but retune keys.

### Cited Findings

- AOSP `rows_number_normal.xml` (Gboard-lineage numeric-only layout): row1 `1 2 3` + a functional `-` key with `+` popup; row2 `4 5 6` + `,` (`.` in date mode; `.` with AM/PM popup in time mode); row3 `7 8 9` + Delete; row4 `.` (or `/` for date, `:` for time, `/ :` for date-time) + `0` + a small space key + Enter. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_number_normal.xml)
- AOSP `rows_number_password.xml`: a centred 3-key arrangement — `1 2 3` / `4 5 6` / `7 8 9` / Delete, `0` (with `+` hint), Enter — with spacers on both sides and no spacebar. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_number_password.xml)
- AOSP `rows_number.xml` switches between the normal and password grids on `latin:passwordInput="true"`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_number.xml)
- AOSP `key_styles_number.xml` defines `numberKeyStyle` with `hasHintLabel`; digits 2–9 carry `ABC DEF GHI JKL MNO PQRS TUV WXYZ` hints and `0` has no letters — the classic phone-pad hint convention. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/key_styles_number.xml)
- AOSP `rows_phone.xml`: `1 2 3` + `-`/`+`; `4 5 6` + `.`; `7 8 9` + Delete; bottom row a phone-symbol switch key, `0` with `+` popup, space and Enter — comparable to, but not identical with, iOS's phone pad. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_phone.xml)
- Gboard's in-keyboard large number pad is reached by `?123` and then `1234`; a separate optional number row can be enabled in Preferences and is off by default. [Source](https://www.maketecheasier.com/master-google-gboard-for-android); [Source](https://www.androidauthority.com/gboard-settings-i-always-change-3723138)
- Apple's `UIKeyboardType` cases and their documented meanings: `default`, `asciiCapable` ("displays standard ASCII characters"), `numbersAndPunctuation`, `URL`, `numberPad` ("a numeric keypad for PIN entry"), `phonePad`, `namePhonePad`, `emailAddress`, `decimalPad` ("numbers and a decimal point"), `twitter` (easy `@` and `#`), `webSearch`, `asciiCapableNumberPad` ("number pad that outputs only ASCII digits"), deprecated `alphabet`. [Source](https://developer.apple.com/documentation/uikit/uikeyboardtype)
- iOS phone-pad keys observed in a bug report: `1`, `2 ABC`, `3 DEF` … `0+`; the standard numbers-and-punctuation page is described there as `1-0, - / : ; ( ) $ & @ ...`. The report also notes OS-version-dependent differences in which pad is chosen for `namePhonePad`. [Source](https://issuetracker.unity.com/issues/26120/namephonepad-keyboard-shows-the-standard-numbers-and-symbols-layout-instead-of-the-phone-pad-when-tapping-123-on-ios-272-beta)
- Gboard's numeric keyboards (number, PIN, phone-dial, password) reuse a shared Enter layout and keep their own icon; a Gboard mod restored the stock icon after an iOS-style relabel broke it. [Source](https://n810studios.com/gboard)
- Gboard adapts the comma/period keys by field: email moves `@` next to space; URL fields can force `/` into the comma slot; the period gains `.com`-style endings. [Source](https://n810studios.com/gboard); [Source](https://wmkeyboard.pages.dev/languages/custom-layouts)

### Inferences

- For a Flutter package, this implies at least five distinct keypad datasets: full letters, symbols-1, symbols-2, numeric/PIN, phone; plus field-driven key substitutions (email `@`, URL `/`, domain endings) rather than separate full layouts.
- On iOS pads, letters are not reachable from `numberPad`/`decimalPad`/`phonePad`; on Gboard's dedicated numeric layouts the same is essentially true, but the in-keyboard number pad is a layer of the full keyboard and can return to letters via `ABC`.
- `decimalPad` differs from `numberPad` only by the decimal point; `asciiCapableNumberPad` exists specifically to avoid locale-specific digits.

### Gaps

- Exact iOS `decimalPad`, `phonePad` and `asciiCapableNumberPad` grids (row/column counts and whether `*`/`#` appear) were not published in an Apple source found in this pass; the Unity bug gives partial labels only.
- No source confirmed whether Gboard's `?123` long-press (as opposed to tap-then-`1234`) opens the number pad on current stable builds.

## 4. Long-press alternate policy and corner hints

### Takeaway

Both keyboards use "touch and hold a related key, slide, release" as the universal gesture; alternates are ordered with the most likely/default first, and a small corner hint is shown when the keyboard wants to advertise it (digits on Gboard's top row, `+` on AOSP phone `0`, accents on many iOS keys in other locales). Gboard adds symbol alternates to letters only when a preference is enabled; iOS's English US letter long-presses are primarily accented letters and punctuation variants.

### Cited Findings

- Google's official help: "Find accents and more options: Touch and hold a key"; caps lock is double-tap Shift; cursor movement is swipe on the space bar. [Source](https://support.google.com/gboard/answer/2842292)
- Apple's official guide: "While using the keyboard, touch and hold the letter, number, or symbol related to the character" to enter accents/diacritics/special characters. [Source](https://support.apple.com/guide/iphone/type-with-the-onscreen-keyboard-iph3c50f96e/ios)
- iOS alternates reported from the on-screen popup (screenshot-based article): `a → à á ä æ ã å ā`; `e → è é ê ë ē ė ę`; `i/o/u/c/l/n/s/y/z` similar sets; `0 → °`; `- → – — •`; `/ → \`; `$ → € £ ¥ ₩ ₽`; `& → §`; `. → …`; `? → ¿`; `! → ¡`; `' → ‘ ’ \``; `% → ‰`. [Source](https://osxdaily.com/2021/04/09/how-type-accent-letters-iphone-ipad-keyboard)
- Gboard's "touch and hold keys for symbols" preference adds symbols to the second and third letter rows (e.g. `@` on `a`, `%` on `q`) while top-row letters carry digits; this is a user setting, not the default. [Source](https://www.androidauthority.com/gboard-settings-i-always-change-3723138); [Source](https://www.androidpolice.com/secret-android-keyboard-settings/)
- AOSP XML expresses hints explicitly: `keyHintLabel="+"` on phone `0`, `keyLabelFlags="hasPopupHint"` on `-`, and `keySpec="0 +|0"` meaning the first alternate (`+`) is the one typed by a no-slide long press. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_phone.xml)
- The AOSP more-keys panel orders alternates in columns around the key and has an explicit notion of a "default key" included in the right-hand keys; a single-more-key case even gets a normal key preview instead of a popup. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/src/com/android/inputmethod/keyboard/MoreKeysKeyboard.java)
- FlorisBoard's issue discussing AOSP/Gboard behaviour states the convention plainly: "Long press ===> hinted character", i.e. the hinted character is what a long-press-release inserts. [Source](https://github.com/florisboard/florisboard/issues/39)
- A detailed keyboard implementation's editor documents the same convention: the first popup entry is highlighted "because it's what a plain press and hold types", and the first entry doubles as the corner hint. [Source](https://wmkeyboard.pages.dev/languages/custom-layouts)
- iOS supports sliding directly from Shift onto a letter for uppercase and QuickPath sliding across letters for words; Gboard supports glide typing and spacebar cursor swipes. [Source](https://support.apple.com/guide/iphone/type-with-the-onscreen-keyboard-iph3c50f96e/ios); [Source](https://support.google.com/gboard/answer/2842292)

### Inferences

- The most likely alternate is conventionally first and often reflected by a small corner hint; a package can model alternates as an ordered list where index 0 is both the hint and the long-press-release result.
- Currency alternates on `$`, brackets on `( )`, dashes on `-`, inverted marks on `? !`, and domain endings on `.` are cross-platform conventions; the exact contents and ordering are locale-dependent.
- iOS English US letters generally do _not_ show a numeric/symbol corner hint; Gboard can be configured to. Treat hints as optional per key.

### Gaps

- No official source states "first alternate = most likely" as a design rule; the evidence is implementation/behavioural, not a published guideline.
- Exact Gboard accent popup contents for English US letters were not found in an official source.

## 5. Return / Enter key treatment

### Takeaway

iOS renders Return as a wide blue key whose _text label_ comes directly from `UIReturnKeyType`; Gboard's Enter is an icon-first, accent-coloured "pill" whose label/icon follows the app's IME action, with separate treatment for URL fields and numeric keyboards.

### Cited Findings

- Apple's `UIReturnKeyType` constants: `default`, `go`, `google`, `join`, `next`, `route`, `search`, `send`, `yahoo`, `done`, `emergencyCall`, `continue`, each described as the indication shown on the Return key (e.g. "perform a search", "proceed", "accept the user's input", "place an emergency phone call"). [Source](https://developer.apple.com/documentation/uikit/uireturnkeytype)
- `UITextInputTraits.returnKeyType` is "The visible indication of what the Return key does" — i.e. it changes the key's appearance, not just its behaviour. [Source](https://developer.apple.com/documentation/uikit/uitextinputtraits)
- Gboard's Enter key's own layout is icon-only; text labels require a different layout with a text slot. Search/Go/Send keep their own labels; Next/Previous/Done were relabelled "return" in an iOS-emulating mod. [Source](https://n810studios.com/gboard)
- Gboard return key is an accent-coloured rounded pill (a style tag); in URL fields it shrinks from ~2 keys to ~1.5 keys and shows the stock arrow icon; numeric keyboards use a shared icon-only Enter layout. [Source](https://n810studios.com/gboard)
- AOSP layouts give Enter `keyWidth="fillRight"` on letters and symbols (≈1.5u on a 10u row); `enterKeyStyle` is defined in `key_styles_enter.xml`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/row_qwerty4.xml); [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/key_styles_common.xml)

### Inferences

- A practical action enum should include: newline/return, search, send, go, next, previous, done, join, route, emergency call, continue. Primary-key rendering should be configurable as text label or icon.
- Both platforms treat the primary key as the visual accent: a wide blue Return on iOS, an accent pill on Gboard.
- URL fields are a special case on both: iOS replaces the comma slot with a period/`.com` shortcut and shows Go; Gboard shrinks Enter and may put `/` in the comma slot.

### Gaps

- Google does not publish the exact icon set per IME action; specific magnifier/paper-plane/check glyphs were not verified by an official source in this pass.
- Whether iOS ever uses an icon instead of a label for Search/Return was not confirmed.

## 6. Password and one-time-code fields

### Takeaway

iOS keeps letters but disables learning/suggestions for secure entry while offering credentials and one-time codes through the QuickType bar; Gboard keeps letters with a forced number row in password fields and may hide the suggestion strip. Neither platform switched to a numeric-only keyboard merely because a field is a password.

### Cited Findings

- Apple defines `textContentType` values `username`, `password`, `newPassword` and `oneTimeCode` for AutoFill, with sample code `securityCodeTextField.textContentType = .oneTimeCode` for single-factor SMS login flows. [Source](https://developer.apple.com/documentation/security/enabling-password-autofill-on-a-text-input-view)
- Apple platform security: on iPhone/iPad users tap a key affordance in the software keyboard's **QuickType bar** to fill saved credentials; the bar can directly suggest credentials for strongly associated apps, and nothing is exposed until user consent. [Source](https://support.apple.com/guide/security-pdf/password-autofill-security-sec7aefe77c3/web)
- WWDC20 "AutoFill everywhere" shows Security Code AutoFill implemented via `.oneTimeCode`. [Source](https://developer.apple.com/videos/play/wwdc2020/10115)
- Apple developer forum logs show the keyboard receiving verification codes from Messages, checking domain binding, and offering available one-time codes (or returning zero when domain-bound codes don't match the app) — evidence the code is surfaced in the keyboard's suggestion bar rather than by changing the key grid. [Source](https://developer.apple.com/forums/tags/autofill)
- Gboard force-enables a number row above the letters in password fields even when the global Number row setting is off; a Gboard mod disables this by zeroing `enable_number_row_in_password` in bytecode, with the global number-row path untouched. [Source](https://n810studios.com/gboard)
- AOSP switches to a dedicated centred numeric/password grid when `passwordInput="true"`, with the `+` hint on `0`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_number_password.xml)
- General Android behaviour: keyboards turn suggestions off in password fields, and apps can disable suggestions for their own text boxes. [Source](https://lazyboard.app/blog/android-keyboard-suggestions-not-showing)
- Gboard's autocorrect/capitalisation are separate user preferences ("Auto-correction", "Auto-capitalization") and its suggestion strip is separately toggleable; offensive words are suppressed by default. [Source](https://www.howtogeek.com/i-hated-gboard-until-i-changed-these-settings)

### Inferences

- For secure fields, a keyboard package should suppress learned-word suggestions and key previews, keep a normal (or number-row-augmented) letter grid, and expose a separate chip/autofill row for credentials and OTP codes.
- One-time-code autofill is a _suggestion-bar_ feature, not a distinct key layout; the app should set a content type/autofill hint rather than force `numberPad`.
- Password fields on Gboard are the one case where a number row appears without the user opting in.

### Gaps

- No authoritative source explicitly documents iOS suppressing press previews or autocorrect for `isSecureTextEntry`, nor a complete Gboard password-field policy; these are inferences from adjacent sources.
- No source was found for a Gboard-specific OTP keyboard behaviour distinct from Android's Autofill framework.

## 7. Toolbars/suggestion strips, shift state, gestures and accessibility

### Takeaway

The suggestion/toolbar strip is a sibling of the key grid: Gboard's strip hosts corrections plus a comma-long-press settings gesture; iOS's QuickType bar hosts predictions and autofill chips. Space-as-trackpad is universal (swipe on Gboard, long-press on iOS), Shift is sticky/double-tap-to-lock, and precise screen-reader conventions were the thinnest part of the evidence.

### Cited Findings

- Gboard help: swipe left/right on the space bar to move the cursor; double-tap Shift for caps lock and tap again to turn it off; touch-and-hold comma then drag to Settings. [Source](https://support.google.com/gboard/answer/2842292)
- iOS: long-press the space bar until the keys fade, then slide to move the cursor; a second finger enables text selection. Earlier iOS versions used 3D Touch press on the keyboard for the same trackpad. [Source](https://9to5mac.com/2018/09/17/how-to-use-keyboard-trackpad-mode-on-every-iphone-and-ipad-with-ios-12); [Source](https://pilcrowtype.com/blog/move-cursor-iphone-keyboard)
- Apple's guide confirms QuickPath sliding between letters and Shift-tap or Shift-slide for capitals. [Source](https://support.apple.com/guide/iphone/type-with-the-onscreen-keyboard-iph3c50f96e/ios)
- AOSP Shift uses `stickyOff` / `stickyOn` backgrounds and `preserveCase`; Delete is `isRepeatable`; the space key style carries `enableLongPress`. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/key_styles_common.xml)
- Gboard exposes independent settings for suggestion strip, gesture delete, gesture cursor control, glide typing, popup on keypress, number row and one-handed mode. [Source](https://www.hardreset.info/devices/apps/apps-gboard/show-suggestion-strip)
- iOS QuickType bar is where Password AutoFill affordances appear. [Source](https://support.apple.com/guide/security-pdf/password-autofill-security-sec7aefe77c3/web)
- Keyboard height/layout stability convention from a detailed keyboard implementation: the keyboard height stays fixed to the tallest reachable grid and the bottom row keeps its height across pages. [Source](https://wmkeyboard.pages.dev/typing/modes)

### Inferences

- Both platforms use a semi-transparent popup/long-press mechanism with dimmed surroundings; that is a safe convention for a new package.
- Gesture inventory worth supporting: spacebar swipe (Gboard) / spacebar long-press trackpad (iOS), glide across letters (both), swipe from Delete to delete a word (Gboard), long-press on layer keys for a number-pad shortcut.
- "Shift on/off/locked" needs three visual states; AOSP's sticky backgrounds are the Android precedent.

### Gaps

- No authoritative source was found for VoiceOver/TalkBack conventions specific to these keyboards (per-key labels, announcement order, focus movement); this needs a dedicated pass.
- The exact iOS long-press duration and Gboard long-press threshold were not documented in the sources consulted.

## 8. Tablet/landscape differences and dark mode

### Takeaway

iPad adds split, undocked and floating keyboard modes and a number row; iPhone lacks a persistent number row. Dark appearance is an explicit input trait on iOS (`keyboardAppearance` / `UIKeyboardAppearance`) and a theme setting on Gboard.

### Cited Findings

- Apple support: on supported iPad models the onscreen keyboard can be split at the bottom, undocked in the middle, or floating/movable; split/merge/undock/dock are reached by touching and holding the Hide Keyboard key and sliding. [Source](https://support.apple.com/guide/ipad/move-the-onscreen-keyboard-ipad02663f08/18.0/ipados/18.0)
- Another Apple support page says the split keyboard is available only on iPad mini and iPad (9th generation and earlier), which conflicts with the "supported models" wording above; this is likely model/iPadOS-version dependent. [Source](https://support.apple.com/en-us/102513)
- Landscape/split layouts in a community iOS layout put comma and period on the letter row with Shift, and Enter on the second row. [Source](https://github.com/simple-keyboard/simple-keyboard-layouts/issues/23)
- The iPad keyboard has a number row; the iPhone keyboard does not. [Source](https://efkey.app/guides/ios-keyboard-with-number-row)
- AOSP contains tablet-specific number-key styles (`tabletNumSpaceKeyStyle`) keyed by keyboard theme (`ICS|KLP`, `LXXLight|LXXDark`), evidence that larger form factors get a different space/number treatment. [Source](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/key_styles_number.xml)
- Gboard's layout set is shared across tablet/phone, with one-handed/floating modes exposed as preferences; an iOS-emulating mod adds a slider to lift the keyboard off the bottom edge and optionally square keys. [Source](https://n810studios.com/gboard); [Source](https://www.hardreset.info/devices/apps/apps-gboard/show-suggestion-strip)
- Apple exposes `keyboardAppearance` (`UIKeyboardAppearance`) alongside `keyboardType`, `returnKeyType` and `textContentType` in `UITextInputTraits`. [Source](https://developer.apple.com/documentation/uikit/uitextinputtraits); [Source](https://developer.apple.com/documentation/uikit/uikeyboardappearance)

### Inferences

- A package should treat "form factor" as a layout selector: phone (4 rows, no number row), tablet/landscape (optional number row, wider keys, split-capable), with the bottom functional row preserved across pages.
- Dark mode should be a theme dimension independent of layer data; iOS lets the app request light/dark, Gboard offers user themes.

### Gaps

- No official source confirmed whether iPhone landscape adds a number row, or the exact iPad split-key dimensions.
- No source was found for Gboard's exact tablet number-row default state across versions.
