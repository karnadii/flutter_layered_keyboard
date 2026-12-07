# Keyboard layouts for every input type

**Question.** What input types do text fields expose, what keyboard layouts do
real mobile keyboards use for each, and what built-in layouts should
`flutter_layered_keyboard` ship so a developer gets a good keyboard without
configuring anything?

**Method.** Three parallel research streams: input-type taxonomy across Flutter,
iOS, Android and the web; layout/interaction design of Gboard and the stock iOS
keyboard; and layout design of SwiftKey, FlorisBoard and HeliBoard. A fourth
stream audited the package source. Full notes are in
`research_notes/Keyboard layouts for every input type/`. Source quality varies:
Flutter/Android/Apple/MDN API docs and AOSP LatinIME XML are primary evidence;
exact iOS grids come from community recreations of screenshots and are labelled
as such.

## Executive summary

1. **Do not build thirteen layouts.** Flutter exposes 13 `TextInputType` values
   and 13 `TextInputAction` values, but only a handful genuinely change the key
   set. Action, capitalization, autocorrect, suggestions, obscurity and theme are
   _modifiers_ of a shared layout. This is also how iOS (`UIKeyboardType` vs
   `UIReturnKeyType`), Android (`InputType` vs `EditorInfo.imeOptions`) and the
   web (`inputmode` vs `enterkeyhint`) separate concerns
   ([Flutter source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart),
   [Apple UIKeyboardType](https://developer.apple.com/documentation/uikit/uikeyboardtype),
   [Apple UIReturnKeyType](https://developer.apple.com/documentation/uikit/uireturnkeytype),
   [Android InputType](https://developer.android.com/reference/android/text/InputType),
   [MDN inputmode](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/inputmode)).

2. **Ship one letter keymap with four layers, plus a small set of derived
   keymaps.** The consensus frame across real keyboards is: 10/9/7 QWERTY rows,
   Shift + 7 letters + Backspace, and a bottom row of layer switch / comma /
   space / Enter; two symbol pages; a large numeric pad reachable from the
   symbols page; optional number row
   ([AOSP rows_qwerty.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_qwerty.xml),
   [FlorisBoard qwerty.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/characters/qwerty.json),
   [HeliBoard layouts](https://github.com/HeliBorg/HeliBoard/wiki/2.-Layouts)).

3. **Use field-aware key overrides before new full layouts.** Email wants `@`
   where comma sits, URL wants `/`, social wants `@` and `#`; the rest of the
   grid stays QWERTY. SwiftKey, FlorisBoard and HeliBoard all do this with a
   single selector primitive
   ([FlorisBoard charactersMod/default.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/charactersMod/default.json),
   [HeliBoard functional_keys.json](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/functional/functional_keys.json)).

4. **Password, search and OTP deserve special treatment, but not the kind
   developers expect.** There is no platform "password keyboard" or "OTP
   keyboard" key grid. Password fields keep letters but suppress learning and
   often force a number row; OTP autofill arrives in the OS suggestion bar,
   which an in-app keyboard cannot render
   ([Gboard password number row](https://n810studios.com/gboard),
   [SwiftKey privacy](https://support.microsoft.com/en-us/swiftkey-keyboard/microsoft-swiftkey-keyboard-privacy-questions-and-your-data),
   [Apple Password AutoFill](https://support.apple.com/guide/security-pdf/password-autofill-security-sec7aefe77c3/web),
   [WWDC18](https://developer.apple.com/videos/play/wwdc2018/204)). A package can
   ship a password letters layout and a compact OTP digit pad, but must document
   that it cannot read SMS codes or force autofill.

5. **The package already has the machinery.** `KeyDefinition` supports ordered
   `alternates`, `hintLabel`, `caption`, icons, shifted keys, semantic labels and
   six layer-action kinds. `KeyboardKeymap.mapKeys` can derive field variants
   from one source of truth. Almost nothing new is needed in the model; the work
   is data plus a better `defaultKeymap` resolver.

---

## 1. What the framework actually provides

### 1.1 Flutter input types

All 13 values are present in the pinned SDK (Flutter 3.50.2): `text`,
`multiline`, `number`, `phone`, `datetime`, `emailAddress`, `url`,
`visiblePassword`, `name`, `streetAddress`, `none`, `webSearch`, `twitter`
([local SDK source, lines 140–243](/Users/karnadi/.asdf/installs/flutter/3.50.2-stable/packages/flutter/lib/src/services/text_input.dart:140)).
`TextInputType.numberWithOptions(signed:, decimal:, password:)` is the only way
to request the three number flags; `password` maps to Android's
`TYPE_NUMBER_VARIATION_PASSWORD` and has no effect on iOS/web/desktop.

Flutter documents which keys each type should make _ready accessible_:

| Type                  | Platform intent                             | Own key set?               |
| --------------------- | ------------------------------------------- | -------------------------- |
| `text`                | Default keyboard                            | No — letters               |
| `multiline`           | Default keyboard, Enter inserts newline     | No — action/modifier       |
| `number`              | Ready access to digits                      | Yes                        |
| `number` + `decimal`  | Digits + decimal point                      | Yes (variant)              |
| `number` + `signed`   | Digits + sign                               | Yes (variant)              |
| `number` + `password` | Android numeric password pad                | Yes (variant)              |
| `phone`               | Digits, `*`, `#`                            | Yes                        |
| `datetime`            | iOS default; Android digits + `:` + `-`     | Platform-dependent         |
| `emailAddress`        | `@` and `.`                                 | Override two keys          |
| `url`                 | `/` and `.`                                 | Override two keys          |
| `visiblePassword`     | Letters + digits                            | Yes (letters + number row) |
| `name`                | iOS name pad; Android person-name variation | No — letters               |
| `streetAddress`       | iOS default; Android postal variation       | No — letters               |
| `none`                | Suppress the OS keyboard                    | No keyboard                |
| `webSearch`           | iOS default with `.` + space; Android `url` | Letters + overrides        |
| `twitter`             | `@` and `#`                                 | Override two keys          |

### 1.2 Actions and modifiers

`TextInputAction` has 13 values: `none`, `unspecified`, `done`, `go`, `search`,
`send`, `next`, `previous`, `continueAction`, `join`, `route`, `emergencyCall`,
`newline`. Flutter explicitly says the action does not itself perform the
behavior — the app must implement it. It maps to `UIReturnKeyType` on iOS and
`IME_ACTION_*` on Android
([Flutter source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)).
iOS adds `google` and `yahoo` return keys with no Flutter equivalent.

`TextInputConfiguration` also exposes `obscureText`, `autocorrect`,
`enableSuggestions`, `textCapitalization`, `keyboardAppearance`, `readOnly`,
`actionLabel` and `autofillConfiguration`
([API docs](https://api.flutter.dev/flutter/services/TextInputConfiguration-class.html)).
Of these:

- `autocorrect` and `enableSuggestions` are policy flags for a future suggestion
  strip; iOS ties suggestions to `autocorrect`, Android separates them.
- `textCapitalization` drives Shift state, not geometry. Flutter notes it is
  ignored by non-text keyboards.
- `obscureText` should suppress press previews (already implemented) and any
  future learning/suggestion UI.
- `autofillConfiguration.autofillHints` is the only signal for OTP; it is a hint,
  not a type, and the platform service decides whether to offer a candidate
  ([Flutter autofill.dart](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/autofill.dart)).
- The configuration cannot reveal the OS keyboard language, hardware keyboard,
  QuickType candidates or SMS codes. Do not design layouts that assume them.

### 1.3 The web cross-check

HTML separates `type` (semantics/validation), `inputmode` (keyboard choice),
`enterkeyhint` (Enter label) and `autocomplete` (autofill). `inputmode` values
`text`, `decimal`, `numeric`, `tel`, `search`, `email`, `url`, `none` map almost
one-to-one to a sensible keyboard layout set
([MDN inputmode](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/inputmode),
[MDN enterkeyhint](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/enterkeyhint)).
`type="password"` obscures text but does not change the key set — further
evidence that a "password keyboard" is an app-level convention.

---

## 2. What real keyboards do

### 2.1 The common frame

AOSP LatinIME's XML publishes exact widths: letters are `1u`, Shift, Delete,
layer switch and Enter are `1.5u`, the spacebar is `5u`, and the home row is
inset by `0.5u`
([rows_qwerty.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_qwerty.xml),
[row_qwerty4.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/row_qwerty4.xml)).
FlorisBoard and HeliBoard independently use 10/9/7 letter rows and the same
functional positions: Shift and Backspace flanking the letter row, layer switch
bottom-left, space centre, Enter bottom-right
([FlorisBoard qwerty.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/characters/qwerty.json),
[HeliBoard functional_keys.json](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/functional/functional_keys.json)).
iOS follows the same topology but uses a wider labelled Return key and, on
iPad-like layouts, moves comma/period onto the Shift row
([community recreation](https://github.com/simple-keyboard/simple-keyboard-layouts/issues/23)).

Resulting data table in `flex` units, already close to `UsEnKeymap`:

| Row | Keys                                                  |
| --- | ----------------------------------------------------- |
| 1   | `q w e r t y u i o p` — 10 × 1                        |
| 2   | spacer 0.5 · `a s d f g h j k l` — 9 × 1 · spacer 0.5 |
| 3   | Shift 1.5 · `z x c v b n m` — 7 × 1 · Backspace 1.5   |
| 4   | `?123` 1.5 · `,` 1 · space 5 · `.` 1 · Enter 1.5      |

Stable positions matter more than exact glyphs: when the layer changes, the
bottom-left key changes _meaning and label_, not place. FlorisBoard's modifier
files encode exactly this
([charactersMod/default.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/charactersMod/default.json),
[symbolsMod/default.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbolsMod/default.json)).

### 2.2 Layers and toggles

The universal cycle is:

```
letters --?123--> symbols-1 --=\<--> symbols-2 --?123--> symbols-1
symbols-* --ABC--> letters
symbols-1 --1234--> numeric pad --ABC--> letters
```

Gboard/AOSP labels are `?123` and `=\<`; iOS uses `123` and `#+=`. Both have two
symbol pages and an `ABC` key that always sits bottom-left
([AOSP rows_symbols.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_symbols.xml),
[iOS symbol guide, community](https://www.simplymac.com/ios/iphone-keyboard-symbols-list)).
Two of the three open keyboards had a second symbol page; SwiftKey documents
one "number & symbols" pane
([Microsoft number row help](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-turn-the-number-row-on-off-in-microsoft-swiftkey-keyboard)).
The second page is therefore a strong convention, not a universal law.

AOSP symbol page 1: digits `1…0`; then `@ # $ % & - + ( )`; then `* " ' : ; ! ?`.
Page 2: `~ \` | • √ π ÷ × ¶ Δ`; four currency keys; `^ ° = { }`; `\ © ® ™ ℃ [ ]`([rowkeys_symbols1.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols1.xml),
[rowkeys_symbols_shift1.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols_shift1.xml)).
The package's existing`symbols`and`symbolsAlt` layers already match this
closely.

**Number row.** iPhone has no persistent number row; iPad does
([guide](https://efkey.app/guides/ios-keyboard-with-number-row)). SwiftKey,
FlorisBoard and HeliBoard all offer it as an opt-in decoration, and its Shift
state yields `! @ # $ % ^ & * ( )`
([FlorisBoard numberRow](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/numericRow/western_arabic.json),
[HeliBoard number_row](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/number_row/number_row.json)).
Because the current layout model is flat rows, the practical implementation is a
separate 5-row variant (`withNumberRow`) rather than an overlay; the roadmap's
layout tree would allow a true overlay later.

### 2.3 Numeric, phone and decimal

AOSP's numeric-only grid is `1 2 3 -` / `4 5 6 ,` / `7 8 9 Delete` / `. 0 space
Enter`, and its _password_ variant centres three digits per row with no
spacebar and `+` as a hint on `0`
([rows_number_normal.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_number_normal.xml),
[rows_number_password.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_number_password.xml)).
Phone pads add `*`, `#` and `+`, with `ABC`/`DEF`/… hints on `2`…`9`
([rows_phone.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_phone.xml),
[key_styles_number.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/key_styles_number.xml)).
iOS exposes the same family as `numberPad` ("for PIN entry"), `decimalPad`,
`phonePad`, `namePhonePad` and `asciiCapableNumberPad`
([Apple UIKeyboardType](https://developer.apple.com/documentation/uikit/uikeyboardtype)).
A custom decimal pad must supply its own Done key: iOS's decimal pad has no
built-in Return key
([Apple Developer Forums](https://developer.apple.com/forums/thread/104475)).

### 2.4 Long-press alternates and hints

The gesture is universal: touch and hold a related key, slide, release. Apple
and Google both document it
([Apple iPhone guide](https://support.apple.com/guide/iphone/type-with-the-onscreen-keyboard-iph3c50f96e/ios),
[Gboard help](https://support.google.com/gboard/answer/2842292)).
Evidence from AOSP and open-source keyboard data consistently puts the most
likely character first and uses it as the corner hint: AOSP encodes phone `0` as
`0 +|0` with `keyHintLabel="+"`
([rows_phone.xml](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rows_phone.xml));
FlorisBoard defines "Show hints — Displays each key's default long press key, if
any, as a hint"
([strings.xml](https://github.com/florisboard/florisboard/blob/main/app/src/main/res/values/strings.xml)).
No official guideline states "first alternate = most likely"; treat it as a
strong implementation convention.

Cross-platform alternate sets worth copying:

| Key            | Alternates (ordered)                                   | Evidence                                                                                                                                                                                                                                                          |
| -------------- | ------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `a`            | `à á ä æ ã å ā` (locale order varies)                  | [iOS popup report](https://osxdaily.com/2021/04/09/how-type-accent-letters-iphone-ipad-keyboard), [FlorisBoard en.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.localization/popupMappings/en.json) |
| `e i o u`      | respective accents; `n → ñ`, `c → ç`, `s → ß`, `l → ł` | same                                                                                                                                                                                                                                                              |
| top letter row | digits `1…0` on `q…p` when symbol hints enabled        | [Gboard setting](https://www.androidauthority.com/gboard-settings-i-always-change-3723138)                                                                                                                                                                        |
| `$`            | `€ £ ¥ ₩ ₽` / local currency first                     | [iOS popup report](https://osxdaily.com/2021/04/09/how-type-accent-letters-iphone-ipad-keyboard), [HeliBoard symbols.txt](https://github.com/HeliBorg/HeliBoard/blob/main/app/src/main/assets/layouts/symbols/symbols.txt)                                        |
| `-`            | `_ – — · ⁻`                                            | [AOSP keyspecs](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/rowkeys_symbols2.xml)                                                                                                                   |
| `(` `)`        | `[ { <` and `] } >`                                    | same, [FlorisBoard western.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western.json)                                                                                      |
| `?` `!`        | `¿ ‽` and `¡`                                          | [FlorisBoard western.json](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/symbols/western.json)                                                                                            |
| `.`            | `…` (and domain endings in URL fields)                 | [AOSP bottom row](https://android.googlesource.com/platform/packages/inputmethods/LatinIME/+/refs/heads/master/java/res/xml/row_symbols4.xml)                                                                                                                     |
| number row     | superscript/fraction alternates; Shift yields symbols  | [FlorisBoard numberRow](https://github.com/florisboard/florisboard/blob/main/app/src/main/assets/ime/keyboard/org.florisboard.layouts/layouts/numericRow/western_arabic.json)                                                                                     |

iOS US English generally does not show numeric hints on letters; Gboard can be
configured to. Hints should therefore stay per-key opt-in, which the package
already supports via `hintLabel` (empty string hides it).

### 2.5 Return key

iOS renders a wide blue Return with a text label straight from `UIReturnKeyType`
([Apple UITextInputTraits](https://developer.apple.com/documentation/uikit/uitextinputtraits));
Gboard uses an accent "pill" with icon-first labels
([Gboard internals write-up](https://n810studios.com/gboard)).
Both treat it as the single primary key. The package already relabels/reicons
Enter for `search`, `send`, `done`, `go`, `next`
([layered_keyboard_key.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/widgets/layered_keyboard_key.dart:245))
but leaves `previous`, `continueAction`, `join`, `route`, `emergencyCall`,
`newline`, `unspecified` and `none` unstyled. That gap is worth closing.

### 2.6 Password, OTP and search

- **Password.** SwiftKey states it never learns from or predicts in password
  fields, and that failures happen when apps mislabel fields or when "show
  password" drops the flag
  ([SwiftKey privacy](https://support.microsoft.com/en-us/swiftkey-keyboard/microsoft-swiftkey-keyboard-privacy-questions-and-your-data)).
  Gboard force-enables a number row in password fields
  ([write-up](https://n810studios.com/gboard)). Neither switches to a digit-only
  grid merely because a field is obscured. `visiblePassword` is a separate
  letters+digits type; `numberWithOptions(password: true)` is the only numeric
  password signal, and only on Android.
- **OTP.** Autofill is semantic (`oneTimeCode`), and iOS surfaces the code in the
  QuickType bar
  ([Apple Password AutoFill](https://support.apple.com/guide/security-pdf/password-autofill-security-sec7aefe77c3/web),
  [WWDC18](https://developer.apple.com/videos/play/wwdc2018/204)). An in-app
  keyboard cannot read SMS or render that bar. A dedicated digit pad is still
  useful, but auto-advance across six boxes belongs to the app; a single field
  with `AutofillHints.oneTimeCode` is more robust than splitting the code across
  fields ([developer report](https://developer.apple.com/forums/thread/807907)).
- **Search.** Search is an action (`search` / `IME_ACTION_SEARCH` /
  `enterkeyhint="search"`), not a distinct key grid. iOS can disable Return until
  text exists ([UITextInputTraits](https://developer.apple.com/documentation/uikit/uitextinputtraits));
  the web documents a magnifier replacing Enter
  ([MDN input](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/input#input_types)).
  `TextInputType.webSearch` is a separate type but still letters with `.` and
  space.

### 2.7 Form factor and accessibility

iPad has a number row and split/floating modes; iPhone does not
([Apple iPad guide](https://support.apple.com/guide/ipad/move-the-onscreen-keyboard-ipad02663f08/18.0/ipados/18.0),
[number row guide](https://efkey.app/guides/ios-keyboard-with-number-row)).
Touch-target guidance is generic rather than keyboard-specific: Android asks for
at least 48dp × 48dp and descriptions that convey purpose, Apple HIG gives
44pt default / 28pt minimum and asks for reduced motion
([Android accessibility](https://developer.android.com/guide/topics/ui/accessibility/apps.html),
[Apple HIG](https://developer.apple.com/design/human-interface-guidelines/accessibility.md)).
SwiftKey's TalkBack labels — "Caps lock enabled", "Symbols and Numbers",
"Alternative characters available" — are a useful vocabulary for special-key
semantics ([Microsoft accessibility](https://support.microsoft.com/en-us/swiftkey-keyboard/accessibility-in-microsoft-swiftkey-keyboard)).

---

## 3. What the package has today

- `UsEnKeymap`: `default`, `symbols`, `symbolsAlt`, `numbers`; 10/9/7 rows;
  alternates already populated on letters, digits and punctuation.
- `NumericKeymap`, `CalculatorKeymap`, `ProgrammerKeymap`, `NavigationKeymap`.
- `LayeredKeyboardInput.defaultKeymap` returns `NumericKeymap` for `number` and
  `phone` only; every other type gets `UsEnKeymap`
  ([input_types.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/input/input_types.dart:17),
  [layered_keyboard_input.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/input/layered_keyboard_input.dart:166)).
- No email, URL, social, password, OTP, decimal, date/time or multiline keymap.
- `KeyDefinition` already has everything needed: `alternates`, `hintLabel`,
  `caption`, icons, `shiftedAction/Label`, `semanticLabel`, `showPressPopup`,
  `role`, `themeOverride`
  ([key_definition.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/models/key_definition.dart:24)).
- `KeyboardKeymap.mapKeys` can derive variants by `(layer, row, col, key)`
  ([keyboard_keymap.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/models/keyboard_keymap.dart:76)).
- Enter already adopts action icons/labels for five actions
  ([layered_keyboard_key.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/widgets/layered_keyboard_key.dart:245)).
- `LayeredKeyboard` already respects `MediaQuery.disableAnimations` for its
  show/hide slide and has `showPressPopups`, `showKeyHints`, `showKeyCaptions`,
  `rowCount`, a toolbar and a modifier bar
  ([layered_keyboard.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/widgets/layered_keyboard.dart:47)).

No model change is required to build the layouts below. Two small behaviour
changes are: handle `TextInputType.none`, and extend the Enter action table.

---

## 4. Recommended built-in set

### 4.1 Core layouts

| Keymap                    | Layers                                                          | Used for                                     | Why it exists                                                    |
| ------------------------- | --------------------------------------------------------------- | -------------------------------------------- | ---------------------------------------------------------------- |
| `UsEnKeymap` (keep)       | `default`, `symbols`, `symbolsAlt`, `numbers`                   | `text`, `name`, `streetAddress`, fallback    | One good starting keyboard with two symbol pages and a large pad |
| `EmailKeymap`             | same four, derived via `mapKeys`                                | `emailAddress`                               | `@` in the comma slot; `.` with `.com/.org/.net` alternates      |
| `UrlKeymap`               | same four, derived                                              | `url`, `webSearch`                           | `/` in the comma slot; `.` with domain endings; Go action        |
| `SocialKeymap`            | same four, derived                                              | `twitter`                                    | `@` and `#` in the bottom row                                    |
| `PasswordKeymap`          | `default` (with number row), `symbols`, `symbolsAlt`, `numbers` | `obscureText == true`, `visiblePassword`     | Digits always reachable; no press previews for obscured fields   |
| `SearchKeymap`            | same four, derived                                              | `inputAction == search`, `webSearch`         | Search Enter, optional clear key, space for queries              |
| `MultilineKeymap`         | same four, derived                                              | `multiline`                                  | Newline Enter and a Tab key                                      |
| `NumericKeymap` (improve) | `default`                                                       | `number`                                     | 3×4 pad with sign/decimal variants                               |
| `PinKeymap`               | `default`                                                       | `numberWithOptions(password: true)`          | Centred digits, no spacebar, `+` hint on `0`                     |
| `PhoneKeymap`             | `default`, `symbols`                                            | `phone`                                      | Digits, `+ * #`, `ABC`… captions on `2`…`9`                      |
| `DateTimeKeymap`          | `default`                                                       | `datetime`                                   | Digits with `:` `-` `/` separators                               |
| `OtpKeymap`               | `default`                                                       | Autofill hint `oneTimeCode` / `emailOTPCode` | Compact digit pad, Done, no spacebar or suggestions              |

`CalculatorKeymap`, `ProgrammerKeymap` and `NavigationKeymap` stay as opt-in
examples; they are not defaults for any field.

Naming note: the current class names are fine for a 0.1 dev release. If a
renaming pass happens before 1.0, `QwertyKeymap` would describe the default
better than `UsEnKeymap`; keep a deprecated alias rather than a hard break.

### 4.2 Resolver policy

Apply in this order; first match wins:

1. `TextInputType.none` → **no keyboard** (unless `LayeredKeyboardInputOptions`
   supplies a keymap). Custom editors keep driving `LayeredKeyboard` directly.
2. `autofillConfiguration` hints contain `oneTimeCode` or `emailOTPCode` →
   `OtpKeymap`. This is convention-driven and should be overridable.
3. `obscureText == true` → `PasswordKeymap`; if the input type is `number`, use
   `PinKeymap`.
4. `inputType.index` → the table in §1.1: `number` (+ flags), `phone`,
   `datetime`, `emailAddress`, `url`, `visiblePassword`, `webSearch`, `twitter`,
   `multiline`, otherwise `UsEnKeymap`.
5. `inputAction == search` → use the `SearchKeymap` variant of whichever letters
   keymap was chosen, so the action key is always a magnifier.

Because `defaultKeymap` is a top-level typedef function, existing apps that
supply their own resolver keep working. The new policy is the default only.

### 4.3 Concrete data

**Functional frame** (all letters-derived layers, in flex units):

```
row 1:  q(1) w e r t y u i o p
row 2:  gap(0.5) a s d f g h j k l gap(0.5)
row 3:  Shift(1.5) z x c v b n m Backspace(1.5)
row 4:  layer(1.5) ,(1) space(5) .(1) Enter(1.5)
```

**Symbol page 1** (already in the package, with two additions):

```
row 1:  1…0 — each digit gains shiftedAction ! @ # $ % ^ & * ( )
row 2:  @ # $ % & - + ( )
row 3:  =\<(1.5) * " ' : ; ! ? Backspace(1.5)
row 4:  ABC(1.5) ,(1) 123(1.2) space(3.8) .(1) Enter(1.5)
```

**Symbol page 2** (already in the package): `~ \` | • √ π ÷ × ¶ Δ`/
currency +`^ ° = { } \` / `?123 _ © ® ™ ✓ [ ] Backspace` / `ABC < 123 space >
Enter`.

**Numeric pad** row widths: `1 2 3 −` / `4 5 6 +` / `7 8 9 Backspace` /
`( 0 . ) Enter`. Sign becomes a `±` toggle only with `signed: true`; decimal
separator appears only with `decimal: true`. Use a locale-aware separator
string rather than hard-coded `.` where possible.

**PIN / OTP**: centred 3×4 digits, no spacebar:

```
row 1:  gap(1) 1 2 3 gap(1)
row 2:  gap(1) 4 5 6 gap(1)
row 3:  gap(1) 7 8 9 gap(1)
row 4:  Backspace(1.5) 0(3) Enter(1.5)
```

OTP differs from PIN only in labelled semantics: Enter is "Done", letter hints
are absent, and no alternate popup is shown on digits.

**Phone**:

```
row 1:  1(1) 2 ABC(1) 3 DEF(1) +(1)
row 2:  4 GHI 5 JKL 6 MNO .(1)
row 3:  7 PQRS 8 TUV 9 WXYZ Backspace(1.5)
row 4:  *#(1.5) 0 +(1) space(3) Enter(1.5)
```

Use `KeyDefinition.caption` for `ABC`…`WXYZ` so the label stays digit-first, and
put the caption text in `semanticLabel` too.

**Email / URL / social / search / multiline variants** come from `mapKeys` on
the letters keymap:

| Variant   | Row-4 replacement               | Extra changes                                                                   |
| --------- | ------------------------------- | ------------------------------------------------------------------------------- |
| Email     | `,` → `@` (alternates `.`, `+`) | `.` alternates `.com .org .net .io`; Enter stays action-driven                  |
| URL       | `,` → `/`                       | `.` alternates `.com .org .net`; Shift-off preferred; Go action                 |
| Social    | `,` → `@`, `.` → `#`            | Press previews off when obscured                                                |
| Search    | keep `,`, `space`, `.`          | Enter icon = search; optional `clear` toolbar item using `KeyboardAction.clear` |
| Multiline | keep `,` and `.`                | add Tab in row 3; Enter label becomes "return"/newline                          |

**Password variant**: prepend the shifted number row to `default` and
`symbols`-derived layers; keep press popups off via the existing
`showPressPopups: !configuration.obscureText` rule. Do not add a corner hint
that reveals the typed character; hints only reveal alternates, so they are
safe, but the number row is the main win.

**Icons and labels** (use the existing `KeyboardIcons` constants):

- Layer switches: text `?123`, `=\<`, `ABC`, `123` on phones; text labels beat
  icons here because users look for them.
- Keyboard switch: `KeyboardIcons.language` (already used).
- Enter: `search`, `send`, `done`, `go`, `next` exist; add mappings for
  `previous` (chevron left), `join`/`route`/`continueAction` (arrow),
  `emergencyCall` (no good glyph — use label), `newline` (`enter` glyph).
- Clear/search toolbar: `KeyboardIcons.search`, `KeyboardIcons.hideKeyboard`.
- Semantic labels: "Numbers and symbols keyboard", "More symbols keyboard",
  "Letters keyboard", "Caps lock", "Alternative characters available", plus
  "Delete", "Space", "Return" from the action defaults.

### 4.4 Alternate policy

- Ordered list; index 0 is both the corner hint and the no-slide long-press
  result, matching `KeyDefinition`'s existing fallback
  ([key_definition.dart](/Users/karnadi/Developments/Projects/flutter_layered_keyboard/lib/src/models/key_definition.dart:478)).
- Letters: accents first (common before rare), then digit on top row; do not
  show an accent hint by default on US English unless the locale asks for one.
- Punctuation: always show the hint for currency, dashes, brackets, inverted
  marks and ellipsis; these are high-value and low-clutter.
- Digits: first alternate is the shifted symbol; show it as a hint only on the
  dedicated number row, not on the numeric pad.
- Emoji, clipboard and voice keys remain out of scope until the roadmap's panel
  system exists.

---

## 5. Changes required in the package

1. **Data only:** add keymap files for the derived layouts, using `mapKeys` and
   shared row constants so geometry has one source.
2. **`defaultKeymap`:** implement the resolver policy in §4.2, including
   `TextInputType.none`, autofill-hint OTP detection and obscured/password
   handling. Keep it a static function so user resolvers override it.
3. **Enter action table:** extend `_iconForTextInputAction` and
   `_semanticForTextInputAction` to all 13 actions; add `KeyboardIcons.previous`
   if a distinct glyph is wanted.
4. **Response to configuration changes:** `LayeredKeyboardInput._applyKeymap`
   already switches keymaps when the resolver result changes, so focus-time
   updates work. Check that an `obscureText` toggle while focused also updates
   `showPressPopups` (the builder reads configuration, so it does).
5. **Docs:** README quick-start table of "field type → layout"; public API docs
   for every new keymap; a note in the OTP docs that autofill is OS-owned.
6. **Tests:** one test per resolver branch; rectangle/hint snapshots for each
   built-in keymap (the roadmap's 0.2 item); long-press tests on the sample
   alternates from §2.4; a test that `TextInputType.none` shows no keyboard.
7. **Roadmap:** add "built-in layouts for every input type" as a done/next item
   and note that the number row is currently a variant, not an overlay.

## 6. Open questions

- Should OTP detection by autofill hint be automatic, or opt-in via
  `LayeredKeyboardInputOptions`? Automatic is friendlier; opt-in is more
  predictable when an app uses `oneTimeCode` on a non-OTP field.
- Is `visiblePassword` worth its own `PasswordKeymap`, or should it get plain
  letters + number row without the "password" name? The platform type is
  specifically letters+digits, so a shared number-row letters keymap may be more
  honest.
- Should a number row be a separate keymap variant or a future overlay? The
  roadmap's layout tree points to an overlay; doing a 5-row variant now doubles
  some data but works with today's model.
- Localization: only US English ships today. Accent sets should be data, not
  code, if more locales follow — the roadmap already notes this.
- Real-device checks: Android back handling and iOS/autofill behavior remain
  untested; OTP and password claims are design conventions, not verified on a
  device.
