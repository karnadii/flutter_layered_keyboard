# Built-in keyboards: design specification

Draft for the next set of built-in keymaps and the field-to-layout policy in
`LayeredKeyboardInput`. Research with citations is in
`reports/Keyboard layouts for every input type.md`. This version incorporates a
high-effort design review.

## Principles

- **Layout and action are separate.** A field's type chooses the key set; its
  action chooses the primary key. Capitalization, obscurity, autocorrect and
  suggestions modify a shared layout.
- **One source of truth for geometry.** Variants are canonical instances derived
  from the US English rows, with unique keymap names. They are created once, not
  per resolve. A positional test fails loudly if the base rows change.
- **Stable key positions.** Every row adds up to the same width and the edge
  keys keep their slots. Interior widths, including the spacebar's left edge,
  differ between layers; that is expected.
- **No invented platform promises.** Autofill hints are observable; autofill
  _values_, OS suggestion bars and SMS codes are not. A custom control cannot
  select the device keyboard from a configuration alone.

## Layout set

Seven built-in keymaps beyond the existing opt-in ones:

| Keymap                     | Field(s)                                               | Notes                                                                |
| -------------------------- | ------------------------------------------------------ | -------------------------------------------------------------------- |
| `UsEnKeymap` (existing)    | `text`, `name`, `streetAddress`, `webSearch`, fallback | Four layers                                                          |
| `EmailKeymap`              | `emailAddress`, `twitter`                              | `,` → `@`; `.` gains domain endings; `#` alternate on `@` for social |
| `UrlKeymap`                | `url`                                                  | `,` → `/`; `.` gains `.com/.org/.net`                                |
| `PasswordKeymap`           | obscured fields, `visiblePassword`                     | Number row added; five rows, fixed height                            |
| `PhoneKeymap`              | `phone`                                                | `+` is a long press on `0`; `*`/`#` have their own keys              |
| `DigitPadKeymap`           | unsigned `number`, numeric password, OTP               | Centred 3×4 digits, no spacebar, Enter follows the field action      |
| `NumericKeymap` (extended) | `number` + `decimal` / `signed`                        | Sign and decimal separator variants                                  |
| `DateTimeKeymap`           | `datetime`                                             | Digits with `:` and `-`                                              |

`CalculatorKeymap`, `ProgrammerKeymap` and `NavigationKeymap` stay opt-in. There
is no separate search or multiline keymap: search is an action key, and newline
is already the default action for multiline fields.

## Resolver

`LayeredKeyboardInput.defaultKeymap` delegates to a `DefaultKeymapResolver`
value class with overridable keymap slots, so an app can replace, for example,
the letters layout without rewriting the policy.

Order:

1. `TextInputType.none` is handled by the widget, not the resolver. No keyboard,
   no view insets, `show()` is a no-op, key events still route to the client, and
   the controller's keymap is untouched. `LayeredKeyboardInputOptions.keymap`
   overrides this.
2. Password signal, latched for the whole input connection: `obscureText` at
   attach, `visiblePassword`, or password/newPassword autofill hints.
   - Number type → `DigitPadKeymap`.
   - Otherwise → `PasswordKeymap`.
3. `oneTimeCode` hint **and** `number` type → `DigitPadKeymap`. A code field with
   a text type keeps letters; `emailOTPCode` is not numeric-only.
4. `inputType`: `number` (with `decimal`/`signed`/`password` flags) / `phone` /
   `datetime` / `emailAddress` / `twitter` / `url` / `webSearch` / otherwise
   letters.
5. The action key is independent: `search`, `send`, `go`, `next`, `previous`,
   `done`, `continueAction`, `join`, `route`, `emergencyCall`, `newline`,
   `unspecified` and `none` all get a label or icon. `actionLabel` wins when a
   custom client supplies one.

Because `obscureText` is latched, tapping a show-password button keeps the
current layer, Shift and keyboard height.

## Grids (flex units)

Letters frame:

```
q w e r t y u i o p
0.5 · a s d f g h j k l · 0.5
Shift(1.5) z x c v b n m Backspace(1.5)
?123(1.5) ,(1) space(5) .(1) Enter(1.5)
```

Symbols, more symbols and the large number pad keep their current contents.
Layer cycle:

```
letters --?123--> symbols --=\<--> symbolsAlt --?123--> symbols
symbols* --ABC--> letters
symbols --123--> numbers --ABC--> letters
```

Password: the digit row `1…0` with `! @ # $ % ^ & * ( )` alternates is prepended
to the letters layer; all layers use `rowCount = 5` so switching does not resize.

Digit pad: `1 2 3` / `4 5 6` / `7 8 9` / `Backspace(1.5) 0(3) Enter(1.5)`.

Phone: `1 2 3 Backspace` / `4 5 6 *` / `7 8 9 #` / `0(+) . space Enter`, with
`ABC`…`WXYZ` captions on `2`…`9`.

Numeric variants: `1 2 3 -` / `4 5 6 +` / `7 8 9 Backspace` / `spacer 0 . Enter`;
`spacer` becomes `±` for signed fields. The decimal separator defaults to `.`;
a custom resolver or keymap can supply a locale-specific one.

## Alternates and hints

- Keep the current digits-first top row and symbol-first punctuation alternates;
  long-press-release types the first alternate. Accents follow them.
- Hints stay visible for those keys. Where a hint is deliberately hidden with
  `hintLabel: ''`, set `releaseWithoutMovingTypesKey: true` so a long press
  releases the key itself rather than a hidden alternate.
- Do not put symbols in `shiftedAction` on digits: sentence capitalization would
  turn the first digit into a symbol. Use alternates.
- Use `KeyDefinition.caption` for phone letters and include the caption in
  `semanticLabel`.
- Icon-only and captioned keys get explicit semantic labels; special keys say
  "Letters keyboard", "Numbers and symbols keyboard", "More symbols keyboard",
  "Caps lock" and "Alternative characters available".

## API changes

- Add `DefaultKeymapResolver` with const slots and a `call` method; keep the
  resolver typedef, `defaultKeymap` static member and existing keymaps intact.
- Add `LayeredKeyboard.textInputActionLabel` and pass
  `TextInputConfiguration.actionLabel` from the default builder.
- Compute `rowCount` in the default builder from the current keymap's largest
  layer.
- Handle `TextInputType.none` in `LayeredKeyboardInput` rather than the resolver.
- Suppress double-space period for obscured, email, URL and other non-prose
  fields in `InputClientEditor`.
- Export the new keymaps and resolver from `flutter_layered_keyboard.dart`.

## Docs and compatibility notes

- README: number and phone fields now get a digit pad; obscured fields get a
  number row; `TextInputType.none` no longer shows the keyboard.
- README: if OS autofill matters, wrap password and OTP fields in
  `LayeredKeyboardInputOptions.system`. With a custom control installed, iOS
  Password AutoFill and SMS candidates live in the system keyboard's suggestion
  bar and are effectively absent; Android behaviour needs device verification.
- CHANGELOG: list the new built-in layouts, the number/phone layout change and
  the `none` behaviour change.

## Tests

- Resolver branch per type and flag; `identical` results for repeated resolves;
  unchanged keymap on an equal `updateConfig`.
- Show-password toggle while on a symbols layer keeps layer, Shift and height.
- Toolbar tab selection with variants; unique keymap names.
- Graph check: every layer target exists, every layer can return, no unreachable
  layer; every row has the same total flex width across layers.
- OTP inside `AutofillGroup`; `oneTimeCode` with `text` vs `number`.
- `none`: no keyboard and zero insets, `show()` no-op, shared controller keymap
  untouched, focus from a text field hides the keyboard.
- Sentence capitalization: first number-row digit stays a digit.
- Long-press-release on a letter with a hidden hint types the letter.
- No double-space period in obscured, email or URL fields.
- Enter labels/semantics for all 13 actions under iOS and Android overrides,
  with no overflow at 2× text scale.
- `public_api_test` covers the new exports.

## Out of scope

Suggestion strip, autocorrect, emoji and panels, voice, sound packs, user
remapping, one-handed/split layouts, and locale packs other than US English.
