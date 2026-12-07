# Taxonomy of text-field input types and actions across Flutter, iOS, Android and the web

Scope note for the report writer: this research was done against Flutter `main` in Dec 2026 (source links below point at `main`). The workspace under study declares `sdk: ^3.14.0` (`/Users/karnadi/Developments/Projects/tale-haven/pubspec.yaml`), so the newest Flutter fields described here are plausibly available, but the exact stable SDK pinned by the client should be checked before relying on the `numberWithOptions(password: true)` flag (see Gap in Q1). All "Inferences" blocks are reasoning from cited facts, not documented guarantees.

## Q1. Flutter: what a custom `TextInputControl` can actually observe from `TextInputConfiguration`

### Takeaway

A Flutter custom text-input control receives one immutable `TextInputConfiguration` per focused field; its `toJson()` exposes `inputType` (including `signed`/`decimal`/`password` flags), `inputAction`, `keyboardAppearance`, `obscureText`, `autocorrect`, `enableSuggestions`, `actionLabel`, `textCapitalization`, `readOnly`, `autofillConfiguration` and several other flags. Anything the platform keyboard itself knows (IME subtype/language, QuickType suggestions, SMS/password autofill candidates, hardware keyboard state) is _not_ in this configuration.

### Cited Findings

- `TextInputType` is an immutable enum-like class with an `index`, `values`, and flags `signed`, `decimal`, `password`. The `values` list is exactly: `text, multiline, number, phone, datetime, emailAddress, url, visiblePassword, name, streetAddress, none, webSearch, twitter`. `toJson()` serializes `name`, `signed`, `decimal`, `password`. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart), [API docs](https://api.flutter.dev/flutter/services/TextInputType-class.html)
- `TextInputType.numberWithOptions({signed = false, decimal = false, password = false})` has index 2 and is the only way to request sign/decimal flags; `TextInputType.number` is just `numberWithOptions()` with all flags false. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- Per-value documented behavior: `text` = default keyboard; `multiline` = default keyboard but Enter inserts newline; `number` = ready access to number keys; `phone` = number keys plus `*` and `#`; `datetime` = iOS default keyboard, Android number keys plus `:` and `-`; `emailAddress` = ready access to `@` and `.`; `url` = ready access to `/` and `.`; `visiblePassword` = letters and numbers; `name` = iOS `UIKeyboardType.namePhonePad` (no auto-capitalization) / Android `TYPE_TEXT_VARIATION_PERSON_NAME`; `streetAddress` = iOS default / Android `TYPE_TEXT_VARIATION_POSTAL_ADDRESS`; `none` = suppress the OS on-screen keyboard; `webSearch` = iOS default with `.` and a space bar, remapped to `url` on Android; `twitter` = iOS `@`/`#`, remapped to `emailAddress` on Android. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart), [API docs](https://api.flutter.dev/flutter/services/TextInputType-class.html)
- `password` flag docs: "On Android, this adds `TYPE_NUMBER_VARIATION_PASSWORD` to the input type. It has no effect on iOS, web, or desktop platforms." — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- `TextInputAction` values (13): `none, unspecified, done, go, search, send, next, previous, continueAction, join, route, emergencyCall, newline`. Docs explicitly say an action does _not_ itself cause the logical behavior (focus change, search, send) — the app must implement it. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- Action-to-platform mapping documented in the same source: `none`→Android `IME_ACTION_NONE` (OS decides, likely return key; inappropriate on iOS); `unspecified`→`IME_ACTION_UNSPECIFIED` / iOS `UIReturnKeyDefault` ("return"); `done`→`IME_ACTION_DONE` (checkmark) / `UIReturnKeyDone` ("Done"); `go`→`IME_ACTION_GO` (right arrow) / `UIReturnKeyGo`; `search`→`IME_ACTION_SEARCH` (magnifier) / `UIReturnKeySearch`; `send`→`IME_ACTION_SEND` (paper plane) / `UIReturnKeySend`; `next`→`IME_ACTION_NEXT` / `UIReturnKeyNext` and moves focus to next item in the same `FocusScope`; `previous`→`IME_ACTION_PREVIOUS` (inappropriate on iOS) and moves focus back; `continueAction`/`join`/`route`/`emergencyCall` are iOS-only return keys; `newline` is a Flutter convenience term (Android `IME_ACTION_NONE`, iOS `UIReturnKeyDefault`) meaning insert a newline. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- Platform-incompatible actions throw in debug mode when attached; in release they are replaced by `unspecified` (Android) or `default` (iOS). — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart), [TextInputConfiguration docs](https://api.flutter.dev/flutter/services/TextInputConfiguration-class.html)
- `TextCapitalization` values `words, sentences, characters, none`, mapped in source to Android `TYPE_TEXT_FLAG_CAP_WORDS/SENTENCES/CHARACTERS` and iOS `UITextAutocapitalizationTypeWords/Sentences/AllCharacters`; "only supports text keyboards, other keyboard types will ignore this configuration. Capitalization is locale-aware." — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- `TextInputConfiguration` constructor defaults: `inputType = text`, `readOnly = false`, `obscureText = false`, `autocorrect = true`, `enableSuggestions = true`, `enableInteractiveSelection = true`, `actionLabel = null`, `inputAction = done`, `keyboardAppearance = Brightness.light`, `textCapitalization = none`, `autofillConfiguration = disabled`, `enableIMEPersonalizedLearning = true`, `allowedMimeTypes = []`, `enableDeltaModel = false`, `hintLocales = []`, `enableInlinePrediction = null`. `smartDashesType`/`smartQuotesType` default to `disabled` when `obscureText` is true, otherwise `enabled`. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart), [API docs](https://api.flutter.dev/flutter/services/TextInputConfiguration-class.html)
- Platform scope of the boolean flags: `enableSuggestions` only affects Android (on iOS suggestions are tied to `autocorrect`); `keyboardAppearance` only honored on iOS; `enableIMEPersonalizedLearning` only Android; `hintLocales` only Android API 24+; `enableInlinePrediction` only iOS 17+; `enableInteractiveSelection` iOS VoiceOver/TalkBack; `allowedMimeTypes` Android image insertion. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart), [API docs](https://api.flutter.dev/flutter/services/TextInputConfiguration-class.html)
- `TextInputConfiguration.toJson()` includes all of: `viewId`, `inputType`, `readOnly`, `obscureText`, `autocorrect`, `smartDashesType`, `smartQuotesType`, `enableSuggestions`, `enableInteractiveSelection`, `actionLabel`, `inputAction`, `textCapitalization`, `keyboardAppearance`, `enableIMEPersonalizedLearning`, `contentCommitMimeTypes`, `autofill`, `enableDeltaModel`, `hintLocales`, `enableInlinePrediction`. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- `AutofillConfiguration` carries `enabled`, `uniqueIdentifier`, `autofillHints`, `currentEditingValue`, `hintText`. Flutter passes only the first hint on iOS and web, all hints on Android; "it comes down to the autofill service currently in charge to determine whether an input field is suitable for autofill and what the autofill candidates are." — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/autofill.dart)

### Inferences

- A layout selector can be implemented purely from `inputType.index` + the three number flags + `obscureText` + `inputAction`; `autocorrect`, `enableSuggestions` and `textCapitalization` are modifiers of a shared layout, not distinct layouts.
- `viewId`, `enableDeltaModel`, `allowedMimeTypes`, `hintLocales`, `enableIMEPersonalizedLearning`, `enableInteractiveSelection` are observable but irrelevant to key arrangement; they matter for engine plumbing, accessibility or IME policy.
- Nothing in the configuration reports the OS keyboard language/IME, the hardware keyboard, the contents of the QuickType/suggestion bar, or whether an autofill candidate exists. A custom in-app keyboard must not assume it can render these.

### Gaps

- Whether the pinned Flutter stable SDK in this repo includes `TextInputType.numberWithOptions(password: true)` was not verified against a local SDK install; only Flutter `main` was fetched. `TextInputAction` docs URL `api.flutter.dev/flutter/services/TextInputAction-class.html` returned 404 at research time (the class is documented inline in source and via the enum page inside `services`); cite the source instead.
- No primary source found that enumerates which configuration changes are delivered to an in-app `TextInputControl` at runtime versus which are only converted to platform values by the engine; the `toJson()` field list is the best available proxy.

## Q2. iOS: `UIKeyboardType` and `UIReturnKeyType` values and what they change

### Takeaway

`UIKeyboardType` has 13 constants (one deprecated) that choose the key arrangement; `UIReturnKeyType` has 12 constants that only change the Return key's label/icon. Capitalization, autocorrection, suggestions, secure entry and semantic autofill are separate `UITextInputTraits` properties, not keyboard types.

### Cited Findings

- `UIKeyboardType` constants (Apple's own one-line descriptions): `default` ("default keyboard for the current input method"), `asciiCapable` ("standard ASCII characters"), `numbersAndPunctuation`, `URL` ("URL entry"), `numberPad` ("numeric keypad for PIN entry"), `phonePad` ("telephone numbers"), `namePhonePad` ("person's name or phone number"), `emailAddress`, `decimalPad` ("numbers and a decimal point"), `twitter` ("easy access to @ and #"), `webSearch` ("web search terms and URL entry"), `asciiCapableNumberPad` ("number pad that outputs only ASCII digits"), `alphabet` (deprecated, "alphabetic entry"). — [Apple: UIKeyboardType](https://developer.apple.com/documentation/uikit/uikeyboardtype)
- `UIReturnKeyType` constants: `default`, `go`, `google`, `join`, `next`, `route`, `search`, `send`, `yahoo`, `done`, `emergencyCall`, `continue`. Apple descriptions: `search` = "indication to perform a search"; `go` = "indication to proceed"; `send` = "send something, such as an email"; `join` = "join something, such as a meeting"; `done`/`default` = "accept the user's input"; `next` = "proceed forward"; `route` = "plan a route"; `google`/`yahoo` = search using those engines; `emergencyCall` = place an emergency call; `continue` = continue what the user is doing. `google` and `yahoo` have no Flutter `TextInputAction` equivalent. — [Apple: UIReturnKeyType](https://developer.apple.com/documentation/uikit/uireturnkeytype)
- `UITextInputTraits` separates concerns into: keyboard appearance (`keyboardType`, `keyboardAppearance`, `returnKeyType`, `textContentType`), keyboard behavior (`isSecureTextEntry`, `enablesReturnKeyAutomatically`), spelling/autocorrection (`autocapitalizationType`, `autocorrectionType`, `spellCheckingType`, `inlinePredictionType`), smart quotes/dashes, and Password AutoFill (`passwordRules`). — [Apple: UITextInputTraits](https://developer.apple.com/documentation/uikit/uitextinputtraits)
- `isSecureTextEntry`: "indicates whether a text object disables copying, and in some cases, prevents recording/broadcasting and also hides the text." `enablesReturnKeyAutomatically`: "whether the system automatically enables the Return key when the user enters text" (common search-field convention). — [Apple: UITextInputTraits](https://developer.apple.com/documentation/uikit/uitextinputtraits)
- `UITextContentType` is semantic metadata only ("constants that identify the semantic meaning for a text-entry area"), with cases including `oneTimeCode`, `password`, `newPassword`, `username`, `emailAddress`, `telephoneNumber`, `URL`, `dateTime`, `fullStreetAddress`, `creditCardNumber`. — [Apple: UITextContentType](https://developer.apple.com/documentation/uikit/uitextcontenttype)
- Real-world convention (not an Apple guarantee): `numberPad`/`decimalPad` have no built-in Return key, so `returnKeyType` has no visible effect there and apps add an `inputAccessoryView` toolbar with Done. — [Apple Developer Forums thread 104475](https://developer.apple.com/forums/thread/104475); [Stack Overflow answer](https://stackoverflow.com/questions/584538/how-to-show-done-button-on-ios-number-pad-keyboard/28707555)
- Flutter's own mapping confirms the practical differences: `name` requests `namePhonePad` and "does not support auto-capitalization"; `datetime` and `streetAddress` request the iOS default keyboard; `webSearch` is default-with-`.`-and-space; `twitter` adds `@`/`#`. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)

### Inferences

- Distinct iOS key arrangements exist for: letters/default, ASCII letters, numbers+punctuation, URL, numeric PIN pad, phone pad, name/phone pad, email, decimal pad, social (@/#), web search. `asciiCapableNumberPad` is a narrow variant of the numeric pad (ASCII-only digits) and rarely needs its own custom design.
- `UIReturnKeyType` values (including `google`, `yahoo`, `join`, `route`) are pure action-key chrome: no key arrangement changes. A custom keyboard can implement all of them by changing one button's label/icon.
- Because Apple documents `numberPad` as "for PIN entry" and `decimalPad` as "numbers and a decimal point" but does not document a decimal pad with a Return key, a custom decimal layout must supply its own Done/submit key if it replaces the system pad.

### Gaps

- Apple's API reference provides only one-line abstracts per keyboard type; exact key-by-key layouts (e.g. whether `phonePad` shows `+`/`*` on a given iOS version, or precise autocapitalization applied by `emailAddress`) are UI implementation details documented in HIG/screenshots, not in the symbol reference. Not fully verified here.
- Apple's HIG "keyboards" page was not fetched; no primary source was found stating that `numberPad` suppresses autocorrect/suggestions (likely true in practice, but should be presented as convention).

## Q3. Android: `InputType` flags and `EditorInfo` imeOptions/actions

### Takeaway

Android describes a field with a bitmask: class (`TYPE_CLASS_TEXT/NUMBER/PHONE/DATETIME`), variation (email, URI, password, visible password, person name, postal address, etc.) and flags (decimal, signed, multiline, no-suggestions, capitalization). The Enter key is a separate `imeOptions` action mask (`IME_ACTION_*`).

### Cited Findings

- Classes: `TYPE_CLASS_TEXT = 1`, `TYPE_CLASS_NUMBER = 2`, `TYPE_CLASS_PHONE = 3`, `TYPE_CLASS_DATETIME = 4`. Masks: `TYPE_MASK_CLASS = 15`, `TYPE_MASK_VARIATION = 4080`, `TYPE_MASK_FLAGS = 16773120`. `TYPE_NULL = 0` means a non-rich target where the IME must use a limited key-event mode. — [Android: InputType](https://developer.android.com/reference/android/text/InputType)
- Number flags/variations: `TYPE_NUMBER_FLAG_SIGNED = 4096`, `TYPE_NUMBER_FLAG_DECIMAL = 8192`, `TYPE_NUMBER_VARIATION_NORMAL = 0`, `TYPE_NUMBER_VARIATION_PASSWORD = 16` (API 11+). — [Android: InputType](https://developer.android.com/reference/android/text/InputType)
- Text variations include `TYPE_TEXT_VARIATION_URI = 16`, `EMAIL_ADDRESS = 32`, `SHORT_MESSAGE = 64`, `LONG_MESSAGE = 80`, `PERSON_NAME = 96`, `POSTAL_ADDRESS = 112`, `PASSWORD = 128`, `VISIBLE_PASSWORD = 144`, `WEB_EDIT_TEXT = 160`, `PHONETIC = 192`, `WEB_EMAIL_ADDRESS = 208`, `WEB_PASSWORD = 224`, `FILTER = 176`. — [Android: InputType](https://developer.android.com/reference/android/text/InputType)
- Text flags: `CAP_CHARACTERS = 4096`, `CAP_WORDS = 8192`, `CAP_SENTENCES = 16384`, `AUTO_CORRECT = 32768`, `AUTO_COMPLETE = 65536`, `MULTI_LINE = 131072`, `IME_MULTI_LINE = 262144`, `NO_SUGGESTIONS = 524288`. Docs note only one capitalization flag should be set, `NO_SUGGESTIONS` overrides `AUTO_CORRECT`, and IMEs relying on gesture typing need suggestions. — [Android: InputType](https://developer.android.com/reference/android/text/InputType)
- Datetime variations: `TYPE_DATETIME_VARIATION_NORMAL = 0`, `DATE = 16`, `TIME = 32`. The API's own example for a time field is `TYPE_CLASS_DATETIME | TYPE_DATETIME_VARIATION_TIME`. — [Android: InputType](https://developer.android.com/reference/android/text/InputType)
- `EditorInfo` actions: `IME_ACTION_UNSPECIFIED = 0`, `NONE = 1`, `GO = 2` ("typically used when entering a URL"), `SEARCH = 3`, `SEND = 4` ("IM or SMS"), `NEXT = 5`, `DONE = 6`, `PREVIOUS = 7`. `IME_MASK_ACTION = 255`. — [Android: EditorInfo](https://developer.android.com/reference/android/view/inputmethod/EditorInfo)
- `imeOptions` flags: `IME_FLAG_NO_ENTER_ACTION` (action should not replace Enter; "TextView will automatically set this flag for you on multi-line text views"), `IME_FLAG_FORCE_ASCII` ("typically used for an account ID or password input"; not a guarantee), `IME_FLAG_NAVIGATE_NEXT/PREVIOUS`, `IME_FLAG_NO_FULLSCREEN`, `IME_FLAG_NO_EXTRACT_UI`, `IME_FLAG_NO_ACCESSORY_ACTION`, `IME_FLAG_NO_PERSONALIZED_LEARNING`. — [Android: EditorInfo](https://developer.android.com/reference/android/view/inputmethod/EditorInfo)
- `EditorInfo` also exposes `actionLabel` / `actionId` (custom action button text and id), `inputType`, `imeOptions`, `initialCapsMode`, `hintText`, `hintLocales`, `fieldId/fieldName`, `contentMimeTypes`, `privateImeOptions`. — [Android: EditorInfo](https://developer.android.com/reference/android/view/inputmethod/EditorInfo)
- Flutter docs warn "On Android, behavior may vary across device and keyboard provider". — [Flutter: TextInputType](https://api.flutter.dev/flutter/services/TextInputType-class.html)

### Inferences

- Android's model is exactly the two-axis split a keyboard package needs: class/variation/flags select the layout and behaviors; `IME_ACTION_*` selects only the Enter/action key. This mirrors Flutter's `inputType` vs `inputAction` split.
- `TYPE_TEXT_VARIATION_FILTER` and `SHORT_MESSAGE`/`LONG_MESSAGE` have no Flutter `TextInputType` counterpart; a Flutter-side package can only infer them from app-level metadata, not from `TextInputConfiguration`.
- `IME_FLAG_NO_ENTER_ACTION` explains why multiline fields conventionally keep a newline Enter key rather than a Done/Search action even when an action is requested.

### Gaps

- No primary source enumerated exact Gboard/Samsung key layouts for each variation; Android docs deliberately leave rendering to IME vendors.

## Q4. Web: `<input type>`, `inputmode`, `autocomplete` and `enterkeyhint`

### Takeaway

On the web, `type` is the semantic/validation type, `inputmode` is the explicit virtual-keyboard hint, `enterkeyhint` is the Enter-key label/icon, and `autocomplete` drives autofill. `inputmode` does not enforce validity, so native `type` and `inputmode` are often combined.

### Cited Findings

- Text-entry-relevant `<input>` types: `text` (default), `search` ("may include a delete icon… displays a search icon instead of enter key on some devices with dynamic keypads"), `tel` ("displays a telephone keypad in some devices"), `email` ("relevant keyboard"), `url` ("relevant keyboard"), `number` ("displays a numeric keypad in some devices"), `password` (obscured), plus picker-style `date`, `datetime-local`, `month`, `time`, `week`; `datetime` is obsolete. — [MDN: `<input>` types](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/input#input_types)
- `inputmode` values and descriptions: `none` (no virtual keyboard), `text` (default standard keyboard), `decimal` (digits plus locale decimal separator; minus key optional), `numeric` (digits 0–9; minus optional), `tel` (0–9 plus `*` and `#`), `search` (search-optimized keyboard, return key may be labelled "Search"), `email` (typically includes `@`), `url` (e.g. more prominent `/`). It may be used on any `contenteditable` element, and "doesn't cause any validity requirements to be enforced". — [MDN: inputmode](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/inputmode)
- `enterkeyhint` values: `enter`, `done`, `go`, `next`, `previous`, `search`, `send`; example labels/icons include `↵`, `✅`, `🡢`, `⇥`, `⇤`, `🔍`. If omitted, the UA may infer a label from `inputmode`, `type` or `pattern`. — [MDN: enterkeyhint](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/enterkeyhint)
- `autocomplete` relevant tokens: `one-time-code` ("one-time password (OTP) for verifying user identity… out-of-channel, such as SMS, email, or authenticator app"), `current-password`, `new-password`, `username`, `email`, `tel` (and `tel-*` components), `url`, `name`/`given-name`/`family-name`, `street-address`, `postal-code`, `cc-*`, `bday*`, `webauthn`. — [MDN: autocomplete](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Attributes/autocomplete)
- `autocomplete="off"` does not stop password managers: "In most modern browsers, setting autocomplete to 'off' will not prevent a password manager from asking the user if they would like to save username and password information, or from automatically filling in those values." — [MDN: autocomplete](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Attributes/autocomplete)
- Web equivalents are also reachable from Flutter hints: `AutofillHints.oneTimeCode` → web `one-time-code`, `password` → `current-password`, `newPassword` → `new-password`. — [Flutter autofill.dart](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/autofill.dart)

### Inferences

- The web's `inputmode` set maps nearly 1:1 to a custom keyboard's layout choices (`text`, `decimal`, `numeric`, `tel`, `search`, `email`, `url`, `none`), and `enterkeyhint` maps to the action key. A Flutter package's layout enum can be expressed in those terms even when the source is Flutter's `TextInputType`.
- `type="password"` alone does not change the on-screen keys; it obscures the value. Any distinct "password layout" is app convention, not a web platform layout.

### Gaps

- MDN notes keyboard rendering varies "in supporting browsers and devices"; no normalized per-type key layout exists across browsers.

## Q5. Which types deserve a distinct layout vs. a shared layout with a different action key / capitalization / suggestions

### Takeaway

Only a minority of input types genuinely change the key set (numeric, decimal, phone, email, URL, social, no-keyboard). Most other types share the letters layout and differ only in Return-key label, capitalization, secure rendering, suggestion policy or autofill hints — so a keyboard package should key its layout selection off `inputType` and treat `inputAction`, `textCapitalization`, `autocorrect`, `enableSuggestions`, `obscureText` and `keyboardAppearance` as modifiers.

### Cited Findings

- Flutter's per-type key descriptions (which keys are made "ready accessible") are listed in Q1 and show six genuinely different key sets: default letters, multiline letters, numbers, phone (`*`/`#`), email (`@`/`.`), URL (`/`/`.`), visible password (letters+numbers), datetime (Android `:`/`-`), social (`@`/`#`). — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- iOS `UIKeyboardType` provides distinct enums for each of default/ASCII/numbers+punctuation/URL/numberPad/phonePad/namePhonePad/emailAddress/decimalPad/twitter/webSearch/asciiCapableNumberPad; `UIReturnKeyType` is separate and affects only the Return key. — [Apple: UIKeyboardType](https://developer.apple.com/documentation/uikit/uikeyboardtype), [Apple: UIReturnKeyType](https://developer.apple.com/documentation/uikit/uireturnkeytype)
- Android separates `InputType` layout bits from `imeOptions` action bits; `IME_MASK_ACTION` "helps the IME provide better feedback about what the enter key will do". — [Android: EditorInfo](https://developer.android.com/reference/android/view/inputmethod/EditorInfo)
- Web separates `inputmode` (keyboard) from `enterkeyhint` (Enter label) and `autocomplete` (autofill). — [MDN: inputmode](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/inputmode), [MDN: enterkeyhint](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/enterkeyhint)
- Flutter explicitly says choosing a `TextInputAction` does not cause the behavior, and that most actions are shared across platforms except the iOS-only and Android-only ones. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- Flutter says `TextCapitalization` "only supports text keyboards, other keyboard types will ignore this configuration". — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)

### Inferences (proposed layout policy for the package)

- **Distinct built-in layouts justified:**
  - `letters` — `text`, `name`, `streetAddress`, `visiblePassword` (letters+numbers variant), with `textCapitalization` applied.
  - `digits` — `number` and `numberWithOptions(signed: true)`; `signed` adds a `−`/`+` key but not a new layout family.
  - `decimal/calculator` — `numberWithOptions(decimal: true)` (and signed+decimal), with a decimal separator key and optional sign.
  - `phone` — `phone` (`*`, `#`, `+`).
  - `email` — `emailAddress` (`@`, `.`).
  - `url` — `url` (`/`, `.`), plus `webSearch` treated as letters+`.`+space with a Search action.
  - `social` — `twitter` (`@`, `#`); can share a letters layout with two extra keys if a dedicated layout is too costly.
  - `dateTime` — `datetime`: Android has `:`/`-` keys, iOS uses default keyboard, so a distinct layout is platform-dependent; if the package ships one, gate it on platform.
  - `none` — suppress the keyboard entirely (no layout).
  - `multiline` — letters layout with a newline Return key and a text toolbar; distinct mainly for its action key and toolbar treatment.
  - `otpNumeric` — convention-driven distinct numeric layout with auto-advance (see Q6); there is no `TextInputType` for it.
- **Shared layout, different action key only:** `done`, `go`, `search`, `send`, `next`, `previous`, `continueAction`, `join`, `route`, `emergencyCall`, `unspecified`, `none`, `newline`. These are `inputAction` values; implement as one configurable action button (label/icon/callback), not new layouts. Unsupported action/platform combinations should fall back per Flutter's documented debug/release behavior.
- **Modifiers, not layouts:** `textCapitalization` (shift state), `autocorrect`/`enableSuggestions` (suggestion display policy — note iOS ties suggestions to `autocorrect`, Android separates them), `obscureText` (masking), `keyboardAppearance` (theme; iOS only), `readOnly`, `actionLabel`, `autofillConfiguration`.
- Documented-vs-convention caveat: real platform keyboards also add predictive text, dictation, clipboard, language switch keys and a QuickType bar — none of which are described by `TextInputConfiguration`. A custom in-app keyboard is responsible for its own equivalents; it cannot render OS-managed prediction/autofill suggestions.

### Gaps

- No official source defines a canonical "calculator layout"; its key arrangement (operators, `%`, parentheses) is a design convention to be decided by the package.
- No primary source states precisely which of `name`/`streetAddress` should get a distinct layout; platform docs say iOS uses the default keyboard for addresses and a name/phone pad for names.

## Q6. OTP / one-time-code specifics

### Takeaway

OTP autofill is a _semantic autofill_ feature (`oneTimeCode`), not an input type: iOS puts the code in the system QuickType bar, Android exposes SMS/email OTP autofill hints, and the web uses `autocomplete="one-time-code"`. A custom in-app keyboard can implement a numeric auto-advance layout, but it cannot itself read the SMS or display the OS QuickType candidate.

### Cited Findings

- Flutter `AutofillHints.oneTimeCode` translates to Android `AUTOFILL_HINT_SMS_OTP`, iOS `oneTimeCode`, web `one-time-code`; `emailOTPCode` maps to Android `AUTOFILL_HINT_EMAIL_OTP` only. — [Flutter autofill.dart](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/autofill.dart)
- Apple's `UITextContentType.oneTimeCode` exists "to define the content in a text input area as a one-time code"; it lives in the "Securing accounts" group alongside password and newPassword. — [Apple: UITextContentType](https://developer.apple.com/documentation/uikit/uitextcontenttype)
- Apple's Password AutoFill doc table maps credential `oneTimeCode` to `UITextContentType.oneTimeCode` and demonstrates `singleFactorCodeTextField.textContentType = .oneTimeCode` for single-factor SMS login flows. — [Apple: Enabling Password AutoFill on a text input view](https://developer.apple.com/documentation/security/enabling-password-autofill-on-a-text-input-view)
- WWDC18: iOS 12 introduced `UITextContentType.oneTimeCode` and web `autocomplete="one-time-code"`; one-time codes are "brought… to the QuickType bar so users can fill them with one tap." — [Apple: Automatic Strong Passwords and Security Code AutoFill (WWDC18)](https://developer.apple.com/videos/play/wwdc2018/204)
- MDN defines `autocomplete="one-time-code"` as an OTP used as an additional sign-in factor, received out-of-channel (SMS, email, authenticator app); it also advises reserving `autocomplete="off"` for genuinely necessary cases such as one-time token fields. — [MDN: autocomplete](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Attributes/autocomplete)
- Flutter warns that providing a hint does not guarantee autofill: the platform service decides eligibility and candidates. — [Flutter autofill.dart](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/autofill.dart)
- Real-world caveat: developers report multi-field (6-box) OTP UIs where setting `.oneTimeCode` on the first field alone was insufficient and autofill regressed on iOS 26.x; manual distribution via delegate callbacks was unreliable. — [Apple Developer Forums thread 807907](https://developer.apple.com/forums/thread/807907) (developer report, not Apple guidance)

### Inferences

- Why a dedicated numeric layout with auto-advance is common: OTP codes are short digit strings; a 6-box UI gives visual progress and focus management, auto-advance after each digit reduces taps, and backspace should step back. These are UX conventions; none of the cited platform docs mandate them.
- OS autofill writes the _whole_ code into a field (QuickType bar one-tap fill), so a robust implementation should keep a single dedicated field with `AutofillHints.oneTimeCode` and handle distribution into boxes itself, or explicitly listen for autofill updates — the forum report shows splitting across fields is fragile.
- A custom in-app keyboard _can_: render a 0–9 pad, insert digits via the text-input connection, manage focus/auto-advance/backspace, render its own Done key, and pass autofill hints in the configuration so the OS may offer a candidate when the system keyboard is used. It _cannot_: read incoming SMS, access the password manager/QuickType candidate list, or force the OS to autofill a field.
- If the app displaces the system keyboard with its own layout, the platform QuickType bar that carries the OTP candidate is not part of the custom keyboard's UI — so OTP autofill and a custom numeric pad are in tension. This is an architectural inference from the WWDC18 description of the QuickType bar; no primary source directly addresses in-app keyboards.

### Gaps

- No authoritative source found describing the exact limits of an _in-app_ Flutter custom keyboard with respect to iOS/Android OS autofill UI (as opposed to a system keyboard extension or a native `UITextField`).
- No verified primary source on iOS `UITextInputTraits` behavior for auto-advance across multiple text fields; the only evidence is a developer forum thread.

## Q7. Password specifics

### Takeaway

"Password" is split across three independent signals: `obscureText`/`isSecureTextEntry` (hide text and disable copying), `TextInputType.visiblePassword` (letters+numbers key set, unobscured), and semantic content types (`password`, `newPassword`, `oneTimeCode`) for autofill. Autocorrect/suggestions are suppressed by convention and partly by defaults; there is no distinct "password keyboard layout" in any platform.

### Cited Findings

- Flutter `obscureText` hides text (e.g. passwords), defaults to false; when true, `smartDashesType` and `smartQuotesType` default to `disabled` "to avoid the problem where password fields receive autoformatted characters". — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- Flutter `visiblePassword` requests "a keyboard with ready access to both letters and numbers"; it does not obscure text. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- `numberWithOptions(password: true)` adds Android `TYPE_NUMBER_VARIATION_PASSWORD` and "has no effect on iOS, web, or desktop platforms". — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- Flutter `AutofillHints.password` → Android `AUTOFILL_HINT_PASSWORD`, iOS `password`, web `current-password`; `newPassword` → Android `AUTOFILL_HINT_NEW_PASSWORD`, iOS `newPassword`, web `new-password`. — [Flutter autofill.dart](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/autofill.dart)
- iOS `isSecureTextEntry` hides text, disables copying and in some cases prevents recording/broadcasting; `UITextContentType` has `password` and `newPassword`; `passwordRules`/`UITextInputPasswordRules` configure strong-password generation. — [Apple: UITextInputTraits](https://developer.apple.com/documentation/uikit/uitextinputtraits), [Apple: UITextContentType](https://developer.apple.com/documentation/uikit/uitextcontenttype)
- Android has `TYPE_TEXT_VARIATION_PASSWORD`, `TYPE_TEXT_VARIATION_VISIBLE_PASSWORD` and `TYPE_TEXT_VARIATION_WEB_PASSWORD`; the SDK's own example of a visible password field is `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_VISIBLE_PASSWORD`. `TYPE_TEXT_FLAG_NO_SUGGESTIONS` suppresses dictionary candidates but docs warn many IMEs need suggestions (e.g. gesture typing) and recommend clearing `AUTO_CORRECT` instead when only typo correction is unwanted. `IME_FLAG_FORCE_ASCII` is "typically used for an account ID or password input" but not guaranteed. — [Android: InputType](https://developer.android.com/reference/android/text/InputType), [Android: EditorInfo](https://developer.android.com/reference/android/view/inputmethod/EditorInfo)
- Web `type="password"` is "a single-line text field whose value is obscured"; `autocomplete="off"` does not prevent password managers from offering to save/fill credentials. — [MDN: `<input>`](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/input#input_types), [MDN: autocomplete](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Attributes/autocomplete)
- On iOS, Flutter's suggestions are tied to `autocorrect`; on Android `enableSuggestions` maps to `TYPE_TEXT_FLAG_NO_SUGGESTIONS` independently. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)

### Inferences

- For a custom keyboard, `obscureText` only affects how the _field_ renders; the keyboard must suppress its own suggestion strip/candidate preview and should avoid leaking the typed characters in its own UI if a secure field is active.
- `visiblePassword` should get the ordinary letters+digits layout (plus required symbols), with autocorrect/suggestions typically off and a Done/Go return key — this is convention, not a documented platform layout rule.
- Password autofill UI (credential provider, generated strong passwords) is OS-owned; the custom keyboard cannot render it. Publishing `AutofillHints.password`/`newPassword` in the configuration is the only lever available.

### Gaps

- No primary source found that formally states "autocorrect is always off for password fields"; the suppression is inferred from `obscureText` smart-dash/quote defaults, `NO_SUGGESTIONS` docs, and common practice.

## Q8. Search specifics

### Takeaway

Search is primarily an _action-key_ distinction (`TextInputAction.search` / `UIReturnKeySearch` / `IME_ACTION_SEARCH` / `enterkeyhint="search"` / `inputmode="search"`), not a unique key arrangement; the web additionally documents a search icon replacing the Enter key on some virtual keyboards.

### Cited Findings

- Flutter `TextInputAction.search`: Android `IME_ACTION_SEARCH` displays "a button that represents a search, e.g. a magnifying glass button"; iOS `UIReturnKeySearch` title "Search". — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)
- iOS `UIReturnKeyType.search`: "indication to perform a search"; `enablesReturnKeyAutomatically` can disable the Return key until text is entered (common in search fields). — [Apple: UIReturnKeyType](https://developer.apple.com/documentation/uikit/uireturnkeytype), [Apple: UITextInputTraits](https://developer.apple.com/documentation/uikit/uitextinputtraits)
- Android `IME_ACTION_SEARCH`: "action key performs a 'search' operation, taking the user to the results of searching for the text they have typed". — [Android: EditorInfo](https://developer.android.com/reference/android/view/inputmethod/EditorInfo)
- Web: `type="search"` "displays a search icon instead of enter key on some devices with dynamic keypads" and may include a clear/delete icon; `inputmode="search"` may label the return key "Search"; `enterkeyhint="search"` gives a "search" label / 🔍 icon. — [MDN: `<input>`](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/input#input_types), [MDN: inputmode](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/inputmode), [MDN: enterkeyhint](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/enterkeyhint)
- Flutter also has `TextInputType.webSearch` (distinct from the `search` action): iOS default keyboard with `.` and a space bar; Android remaps it to `url`. `twitter` adds `@`/`#`. — [Flutter SDK source](https://github.com/flutter/flutter/blob/main/packages/flutter/lib/src/services/text_input.dart)

### Inferences

- Recommended keyboard treatment: keep the letters layout, render the action key as a magnifier/Search button, optionally disable it while the query is empty (iOS `enablesReturnKeyAutomatically` convention), and provide an explicit clear (×) affordance in the field rather than the keyboard.
- If the app wants URL-inclusive search (`webSearch`), use a letters+`.`+space layout rather than a separate layout; the search action key still comes from `inputAction`.
- No primary source specifies autocorrect policy for search; apps commonly leave autocorrect on for natural-language queries and turn it off for codes/filters — treat as convention only.

### Gaps

- No official HIG/Android guidance on search toolbar treatment was fetched; the clear-icon and disabled-search-key behaviors are conventions inferred from MDN/iOS trait docs.
