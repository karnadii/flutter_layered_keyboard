## 0.8.0-dev.1

Breaking changes since 0.7.0-dev.1, with what to do about each:

- **Enums and sealed types may gain members in a minor release.** Each one
  says so in its docs, or says that it is closed. A `switch` over a sealed type
  (`KeyboardAction`, `LayoutNode`, `KeyShape`, `KeyGroupOutline`, `RowItem`,
  `KeyboardSensor`, `ValueSensor`, `SensorBinding`, `MotionBinding`,
  `SensorEvent`, `TouchpadZoom`, `KeyboardSizing`, `KeycapStyle`) now needs a
  default case to compile. Give a `switch` over an enum one too, and leave one
  of today's values to it, or the analyzer calls it unreachable.

- **Classes are closed unless they are there to be extended.** Values, themes,
  events, controllers and widgets are `final`: keep one in a field instead of
  extending or implementing it. A key's own data goes in `KeyBinding.data`.

- **Classes you fill in are `abstract base`:** `InputStage`, `KeyBehavior`,
  `KeyBehaviorState`, `DeviceOutput`, `SensorEngine` and
  `KeyboardThemeExtension`. Extend them, and mark your class `final` or `base`.
  `KeyBehaviorContext` and `SensorEngineContext`, which only a test fakes, are
  the same: write `extends` where you had `implements`.

- **`RowItem` is sealed.** A row of your own kind compiled before, but its key
  was missing from the keyboard. Use `RowSpan`, `RowSplit`, `RowSensor` and
  `RowGap`.

- **`TextTarget` and `TextTargetEditing` are one type.** Write
  `final class MyTarget with TextTarget` and keep your members;
  `externalChanges` and `performAction` now have defaults, so drop empty ones. A
  class that had `implements TextTarget` replaces its editing methods with
  `readValue`, `writeValue` and `isDisposed`. Every target now gets cursor
  movement and select all. Override the new `undo`, `redo` and `insertContent`
  when your field can do them: the Undo and Redo keys call them.
  `TextEditingControllerTarget.undo` and `redo` return whether there is a
  history.

- **`SuggestionProvider.learn` takes a `SuggestionCommit`** in place of a
  `String`: read its `word`. Write `with SuggestionProvider` where you had
  `implements`. `learn` is now also called for each word the user types and ends
  with a space, punctuation or Enter. Check `isPicked` to learn picked words
  only, as before.

- **`KeymapResolver` takes one `KeymapRequest`:**
  `resolveKeymap: (request) => ...`, with the `configuration` and `language` it
  had as parameters. `LayeredKeyboardInput.standard` and
  `DefaultKeymapResolver.call` take it too. `request.kind` says which keyboard
  the field asks for, so a resolver no longer has to compare keymaps or input
  types.

- **`LayeredKeyboardSwitchBarBuilder` takes details:** call
  `details.switchToAppKeyboard`. `details.strings` has the keyboard's words.

- **`KeyBuilder` takes details:** `(context, details)`, with the `binding` and
  `child` it had as parameters. `details.slotId` is what `pressKey` and
  `showPressed` take, so a key of your own can press itself. Pass
  `details.showHint` on to a `LayeredKeyboardKey` you build yourself.

- **`KeySemanticLabelBuilder` takes details and may return null** to keep
  `details.defaultLabel`. Return a label only for the keys you rename.

- **`HardwareKeyMirror.onKey` takes a `HardwareKeyMirrorEvent`,** and `keyIdFor`
  a `HardwareKeyRequest`: read `event.slotId` and `event.isDown`,
  `request.event` and `request.keymap`. `event.isRepeat` tells a repeat from a
  press.

- **`KeyMotionBuilder` in `panel_kit.dart` takes details:** `(context, details)`,
  with `details.slide` and `details.press`. `KeyMotion` no longer needs a
  `binding` or a `slide`.

- **Null means one thing in every `copyWith`: it clears the field.** Leave a
  field out to keep it. `KeyBinding`, `KeyLegend`, `KeyAlternate`,
  `KeyboardLayer`, `KeyboardLayout`, `Keymap`, `KeyStyle`, `Suggestion`,
  `SuggestionQuery`, `KeyboardFeedbackEvent`, `FlatKeycap.shadowColor` and the
  popup, focus, sensor, group, suggestion and motion themes ignored a null
  before. This one compiles and then behaves differently: where you pass a
  value that may be null and mean "keep", write `value ?? key.style`. Fields
  that are never null no longer take one, and the compiler says so.

- **Every `copyWith` checks its arguments' types again.** It is a getter that
  returns a function, called as before. `KeyboardTheme`, `KeyboardLanguage` and
  others took `Object?` and threw a `TypeError` for a wrong type.

- **Every angle a host sets is in degrees.** `RadialMenuSensor.sweepAngle` and
  `DPadSensor.diagonalAngle` were in radians: write `180` for `math.pi` and
  `30` for `math.pi / 6`. The sweep goes from 15 to 360 and the diagonal from 1
  to 45, so an old value throws when the keymap is validated. What you read
  while a finger moves, such as `TouchpadGestureEvent.rotation`, stays in
  radians.

- **`TargetKeyboardLayout` is a class to extend, and a character may take
  several strokes.** `strokeFor` is now `strokesFor` and returns a list:
  `[stroke]` for what you returned before, null for a character the layout can't
  type. `TargetKeyStroke` has `isAltGr`, so a layout can type what is behind
  AltGr or a dead key. On the US layout read `strokesFor(character)?.single`.

- **`DeviceOutput.auxiliaryAxis` returns an `AuxiliaryAxisRange`** in place of a
  record, with the same `min`, `max` and `restingValue`.

- **`DeviceOutput.touchDown` and `touchMove` take a `TouchpadContactDetails`**
  with the `pointerId`, `x`, `y`, `pressure` and `radius` they had as
  parameters.

- **What few apps have used yet is marked `@experimental`,** and the analyzer
  warns where you use it: `sensor_kit.dart`, `CustomSensor` with its binding and
  event, `DeviceOutput` and the names that go with it (device actions, mouse and
  gamepad buttons, target layouts, `KeyboardOutput`), and the touchpad's
  options. They may change in a minor release after 1.0. Add
  `// ignore_for_file: experimental_member_use` where you accept that.

- **`Symbols` is no longer exported.** Add `material_symbols_icons` to your app
  and import `package:material_symbols_icons/symbols.dart`, or use
  `KeyboardIcons`.

- **`KeyboardIcons.inFontFamily` is now `inStyle`,** with a `KeyboardIconStyle`
  in place of a font name: `inStyle(icon, KeyboardIconStyle.outlined)`. It also
  turns an outlined glyph back into a rounded one, and leaves the glyphs of
  other icon fonts alone.

- **`Keymap.withIconFontFamily` is gone.** Restyle the keys as they are drawn:
  `iconResolver: (icon) => KeyboardIcons.inStyle(icon, style)`.

- **`KeyGeometry`, `SensorGeometry`, `KeyCutout`, `MultiTapStage`,
  `MultiTapPending` and `TextInputClientTarget` are no longer exported.**
  Nothing public took or returned them.

- **`sensor_kit.dart` exports what a sensor is built from, and no longer the
  parts of the built-in ones:** `FingerTransform`, `TwoFingerMotion`,
  `KnobTurn`, `PointerAccelerationCurve`, `NegativeInertiaFilter`,
  `ScrollAxis`, `ScrollAxisLock`, `ScrollCoasting`, `SwipeDetector`,
  `SwipeDirection`, `TriggerThreshold`, `WheelDetents` and `keyForDirection`.
  Copy the file of the one you use into your project.

- **A key held for half a second types when it lifts.** Only the first moment
  of a press counted before, so a slow press did nothing. The key sends
  `keyDown`, `keyLongPress`, `keyTap` and `keyUp`; it sent no `keyTap`. A
  `CustomAction` key still sends only `keyLongPress`. Remove a listener that
  types on `keyLongPress`, or the letter comes twice.

- **Shift held while another key is pressed gives capitals and ends at its
  lift.** It gave a small letter, and its lift counted as a tap that turned
  Shift on. Caps Lock that was on before stays on.

- **A listener that throws no longer throws out of the key press.** The error
  goes to `FlutterError.onError`, as with a `ChangeNotifier`, and the other
  listeners and the key carry on. A test that expects it reads
  `tester.takeException()`.

- **Setting `keymap` while a key with a `ModMorphBehavior` is held turns Shift
  and modifiers off,** as it does for any other key. The behavior turned them
  on again.

- **Script composition stays out of fields for e-mail addresses, URLs, numbers,
  phone numbers and dates.** Telex, romaji and pinyin turned
  `aaron.lewis@gmail.com` into something else there. The stages still run for
  names, addresses, web searches and with autocorrect off.

- **Backspace takes back the last sign, not the whole syllable,** in scripts
  where a syllable is several keys, such as Thai, Hindi and Javanese. An emoji,
  a flag and a letter with its accent still go whole.
  `TextTarget.deleteSurrounding` counts grapheme clusters as before.

- **`InputStage.finish` runs in more places:** before a paste, a cut, a copy, a
  cursor movement, select all and the field's action, where only `reset` ran. A
  stage that overrides it needs no change.

- **`SuggestionQuery.locale` is the language that is typed,** when the host
  passes a `language` or `languages`. It was the app's locale, which it still is
  without them. A provider that has one dictionary per app language gets other
  codes now, such as `fr` in an English app.

- **A picked suggestion replaces the whole word that the cursor is in,** not
  only the part before the cursor. It adds no space before a comma or where a
  space follows, and the cursor moves behind that space.

- **A `KeyCombo` that names a key no layer has is rejected** when the keymap is
  used. Such a combo never fired. A name is a slot id, a `fallThroughId` or the
  character a key types, so `{'f', 'j'}` works on a `KeyboardLayer.rows` now.

- **A `KeyGroupNode.partitioned` with a `centerId` needs a `centerRadius` above
  0,** which `KeyboardLayout.validate` checks. It failed later, when the
  keyboard was laid out.

- **`KeycapState.scale` is `focusScale`,** which is what it holds: how much
  focus grows the key. A cap of your own that has lengths in pixels overrides
  `KeycapStyle.scaled`, which the keyboard calls with its own scale.

- **The lip of a `FlatKeycap` in the theme grows once with the keyboard,** not
  twice. An `elevation` of 1 was drawn as 1.96 on a keyboard at scale 1.4. Raise
  the elevation if you had lowered it for tablets.

- **An open panel takes the focus only from the keys,** or when no text field has
  it. With `enableFocusNavigation` on, a tap on the emoji key took it from the
  field that was being typed in.

- **Screen readers speak the language of `KeyboardStrings`.** They said
  "Backspace", "Space" and "Search" in every language. A set of your own needs
  the new words to be complete: `space`, `shift`, `capsLock`, `enter`, `send`,
  `done`, `go`, `next`, `previous`, `continueAction`, `join`, `route`,
  `emergencyCall`, `cut`, `switchToLayer`, `openPanel`, `closePanel` and
  `dismissAlternates`. A word that is missing stays English, as does a key of
  another device. English labels are what they were.

- **`KeyboardStrings.layer`, `panelOpened` and `panelClosed` hold the whole
  text,** with the name at `{name}`, because "symbols layer" is the other way
  round in many languages. A text without `{name}` is said after the name, as
  before.

- **`backSemanticLabel` of `SuggestionStrip` and `KeyboardPanelHeader` may be
  null,** which takes `KeyboardStrings.back`.

- **A language tag that names a script answers only a locale of that script.**
  `jv-Java` no longer answers `jv-ID` or `jv-Latn-ID`, and `zh-Hans` no longer
  answers `zh`. List the other tags too where a language should answer them:
  `locales: ['zh-Hans', 'zh-CN', 'zh']`. A second layout takes the tags of its
  language: `id: 'fr-bepo', locales: ['fr']`. And `pt` comes before `pt-BR` for
  a phone in `pt-PT`.

- **`KeyboardLanguage.accents` is gone.** Nothing read it, and it couldn't hold a
  letter of two characters. The long presses are in
  `KeyboardLanguage.letters.rows`.

Added and fixed:

- A finger that drifts while it stays on its key still types. It typed nothing
  after 18 pixels.
- A double tap on Shift locks capitals also where automatic capitalization had
  turned Shift on, as at the start of a sentence.
- Double taps go by the time stamps of the touches, so a slow frame no longer
  breaks one or makes one. `LayeredKeyboardEvent.time` has that time.
- The same key in two slots, such as a layer key at both ends of a row, counts
  as two keys: lifting one leaves the layer or modifier on while the other is
  held.
- A modifier held with a hold-tap key stays on for every key pressed under it,
  not only for the first.
- A field with `TextCapitalization.characters` gets capitals only. Every second
  letter was a small one. A listener that calls `setShift(true)` during a tap
  gets it for the next key too.
- `attachTarget` sets automatic Shift also when the app clears or fills the
  field and when the cursor moves.
- `controller.panels` tells its listeners about panels that a key opens or
  closes.
- `InputComposer.finish` ends the word being composed and keeps its text. Call
  it before a panel or a voice input of your own writes to the target.
- A paste no longer replaces the word being composed, and Enter finishes that
  word before the field submits it: Japanese `hon` was submitted as `ほn`.
- Automatic Shift follows a paste and a picked suggestion.
- A multi-tap key keeps cycling in a field with a formatter for capitals. Three
  presses of `abc` typed `AAA`.
- `TextField(enableSuggestions: false)` gets no suggestions.
  `TextTargetHints.isSuggestionEnabled` says so for a target of your own.
- `SuggestionQuery.isPrivate` tells a provider not to keep or send what it is
  asked, and `TextTargetHints.isLearningAllowed` is false in every private
  field, also where the field's options or the user's switch say so.
- Nothing is suggested while a part of the text is selected.
- A stick, a trigger, a D-pad and every other control that one finger moves let
  go when that finger lifts, also while a palm or another finger rests on them.
  They stayed pushed until all fingers were gone. The next finger that lands
  takes over.
- Undo, Redo, Select all, Cut, Copy and Paste press the key that has the letter
  on the output's `targetLayout`. Undo arrived as Redo on a German target, and
  Select all as Quit on a French one.
- A touchpad that coasts starts at the speed of the fingers, not at half of it,
  and stays still when they rested before the lift.
- `SensorEngineContext.pressKey` releases the key before it also when the new one
  is not bound on this layer.
- A joystick with `isSelfCentering: false` comes back at once after a push past
  its rim.
- A rotary encoder presses no key after the app was paused.
- A keyboard with polygon keys or a D-pad can be laid out at any size. A split
  view that got narrow, or an opening animation from zero, threw. Keys too small
  for the key spacing take what fits, like rectangular ones.
- `KeyboardLayer.semanticLabel` is what screen readers call a layer. They read
  out its `name`, such as "num_sym".
- `ß` becomes `ẞ` under Shift on every platform. A browser typed `SS`.
- `KeyboardLanguage.resolvedTextKeymap` builds the letters once, and two
  registries with the same languages are equal, so making one in `build` no
  longer attaches the field again.
- A label builder or a press preview of your own finds
  `LayeredKeyboardScope.of(context)` in a popup too, with your theme extensions.
  It threw there. Popups also take the font of the text around the keyboard.
- A press preview from `pressPopupBuilder` no longer starts again when a second
  finger goes down.
- With suggestions on, a typed letter rebuilds the suggestions and no key. A
  mark rebuilds only the key that it is on.
- A remote reaches the suggestions, and its select button gives the feedback of
  a touch.
- `LayeredKeyboardOverlay` follows `KeyboardBehavior.enableSpacebarTrackpad`.
- Setting `keymap` tells the listeners once, when layers, Shift and panels are
  all new. Some heard about it with the layers of the old one.
- A key listener may dispose the controller. `tapBinding` and every setter do
  nothing after that, and `dispose` no longer notifies while it runs.
- `KeyboardFeedbackEvent.isModifierKey` says whether the key is a Shift, Caps
  Lock, modifier or layer key, for a feedback that answers those differently.
- `KeyboardHapticFeedback` answers a one-shot modifier with `modifierPress`, as
  it does the other modifiers.

## 0.7.0-dev.1

Breaking changes since 0.6.0-dev.1, with what to do about each:

- **`KeymapResolver` gets the typing language.** The typedef is now
  `Keymap Function(TextInputConfiguration configuration, KeyboardLanguage language)`;
  it took only the configuration before. A custom resolver adds the second
  parameter, e.g. `resolveKeymap: (configuration, language) => ...`.

- **`DefaultKeymapResolver` no longer chooses the language.** Its `language`,
  `languages`, `useSystemLanguage` and `fallbackLanguageId` parameters are
  removed; pass the language to `call(configuration, language)`, or leave it
  as `LayeredKeyboardInput.resolveKeymap`'s default, which already receives
  it. Null slots read the language's own keymaps first (`text` falls back to
  `language.resolvedTextKeymap`), then the built-ins.

- **`LayeredKeyboardInput` lost `useSystemLanguage` and
  `fallbackLanguageId`.** Keep passing `languages`; when `language` is null
  it now resolves the device locales by itself, with
  `KeyboardLanguage.usEnglish` as the fallback. A field's
  `LayeredKeyboardInputOptions.language` still wins. `LayeredKeyboardInputDetails`
  now requires non-null `language` and `strings`, and no longer has
  `useSystemLanguage` or `fallbackLanguageId`.

- **`KeyboardLanguageRegistry` is immutable.** Construct it with
  `KeyboardLanguageRegistry(languages, fallback: ...)` instead of
  `KeyboardLanguageRegistry([...])` plus `register`; a later language with
  the same id replaces the earlier one at construction. `resolve` takes the
  full ordered `List<Locale>` and returns a non-null language (falling back),
  while the new `match` returns null when nothing matches. `byId` accepts a
  nullable id, and `fallback` exposes the fallback language.

- **`KeyboardLanguage.signed` is now `signedKeymap`**, matching the other
  `*Keymap` slots.

- **`KeyboardLanguage` authoring changed.** It gained `letters` (a public
  `LetterKeymap`, mutually exclusive with `textKeymap`), `locales`,
  `resolvedTextKeymap`, `dateTimeKeymap`, `copyWith` and
  `KeyboardLanguage.usEnglish`; `KeyboardLanguage.builtIns` is gone.
  `usEnglish.textKeymap` is null because its layout lives in `letters`, so
  read `resolvedTextKeymap` (or `letters`) instead.

- **Language definitions moved out of core.** `HangulStage`, the Indonesian,
  Spanish, French, German, Portuguese, Arabic and Korean keymaps, and their
  private `KeyboardStrings` are no longer exported here. Use
  `flutter_layered_keyboard_languages` (`KeyboardLanguages`, `HangulStage`)
  instead; `KeyboardLanguage.usEnglish` stays as the safe fallback.

- **The keyboard's own words have a new precedence.**
  `LayeredKeyboardInput` now picks explicit `strings` first, then the
  `languages` match for the app locale, then the typing language's `strings`,
  then English. A host that expected the typing language to win over the app
  locale passes `strings` explicitly.

- **Script composition runs in more fields.** Stages that report
  `InputStage.isScriptComposition` (Hangul, Telex, ...) now run in
  `TextInputType.name`, `streetAddress`, `webSearch` and `autocorrect: false`
  fields, and stay off in obscured and password fields. `InputStage` also
  gained `finish(TextTarget)`, which commits in-progress composition before a
  language swap.

- **`InputStage` is an `abstract class`.** It was an
  `abstract interface class`. A host that `implements InputStage` must now
  also provide `isScriptComposition` and `finish(TextTarget)` (or drop the
  `implements` and `extends InputStage`, which inherits their defaults). A
  stage declared with `extends` keeps working unchanged.

- **`KeyboardTheme.copyWith` treats null as clear.** Nullable theme fields
  now clear when passed `null`; omit a field to keep its current value. A
  caller that passed a nullable value through and expected `null` to keep
  the current value should omit the argument instead.

New in this release:

- `LetterKeymap` and `LetterKey`, plus `EmailKeymap.from`, `UrlKeymap.from`
  and `PasswordKeymap.from` for derived field keymaps.
- `KeyboardStrings.toMap()`, `KeyboardStrings.followSystem`, and
  `KeyboardTextAttachment.setLanguage`.
- `LayeredKeyboardInputHandle.language`, so hosts and pickers can read the
  effective language.
- `KeyCombo` and `Keymap.combos` fire one binding when several keys are
  pressed together (`ComboEngine`), with timeout, layer, prior-idle,
  slow-release and superset rules.
- `DigitPadKeymap.shuffled` and `DigitPadKeymap.withDigits` lay out a digit
  pad from a given order, keeping Backspace and Enter in place and hiding
  the `+` hint on `0` by default.
- `LayeredKeyboardInput.enableDpadTyping` lets a D-pad, or arrow and
  Select/Enter/A keys, move focus around the keyboard and type while the
  text field keeps focus.
- `NoneKeyGroupOutline`, `PlateKeyGroupOutline` (with `shape` and
  `padding`), `HullKeyGroupOutline` and `UnionKeyGroupOutline` are public
  `KeyGroupOutline` variants for inspection and exhaustive matching.
- `SensorEngine` runs on a plain `SensorEngineContext`: binding, stored
  values and the sensor's press key fall back to the context so custom
  engines can be tested without `KeyboardRuntime`.
- `KeyboardStrings` adds `capsLockOn`, `capsLockOff`, `layer`,
  `panelOpened` and `panelClosed`, spoken by the keyboard, and
  `KeyboardToolbarItem.privateMode` reads `KeyboardStrings.privateMode`
  unless given a `semanticLabel`.
- Web scrolling uses `dart:js_interop` instead of `dart:html`, ready for
  `dart2wasm`.

Fixes:

- A key with its own `shiftedAction` character and no `shiftedLabel` shows
  that character under Shift instead of the capital of its unshifted one.
- A field with its own text input, in a widget's `State`, is no longer edited
  while it is removed.
- A key cut by a floating sensor on a wide, stretched keyboard keeps its
  hint placement without tripping an invalid top-center probe.

## 0.6.0-dev.1

- Hardened all core layers before release:
  - **Controller & keymap**: preserved `showKeyHints` and non-slot `pressBindings` across transparent-key resolution; guarded re-entrant `dispose()` and post-dispose mutators; cleaned up code presses and `_isShiftAutomatic` on keymap swaps while keeping finger-held device presses until lift; validated explicit `defaultLayerName`, `conditionalLayers`, and empty `TapDanceBehavior.taps`.
  - **Text & input**: prevented revealed and autofill passwords from leaking to suggestions, word work, or `textTarget` cut/copy; fixed Hangul `ㅚ`/`ㅟ`/`ㄾ` composition/split indices; fixed `_watchTarget` target tracking, `didUpdateWidget` language keymap sync, `applyToValue` settling, `SuggestionSession` error/disposal handling, `KeyboardBackHandler` predictive back guards, non-BMP `wordRange`, and composing range bounds.
  - **Layout & geometry**: fixed `resolveLayoutSplit` combined validation and `physicalKeys` partitioning; disallowed null `KeyGroupNode.partitioned` shapes; fixed 2-sector `_withoutDisc` cutting, `KeyGroups.invertedT` with `roll`/`chord`, coincident member angles, `RoundedRectangleKeyShape.radius` validation, and floating-sensor plate cutouts.
  - **Gestures, sensors & DSP**: fixed behavior-deferred `KeyPressSession` cancel/scroll/detach and drag-off cancel; fixed stale `_sessionsByPointer` on group roll; guarded `DirectionOutput._pulse` re-entrancy and `TouchpadEngine.click` timers/double-tap gating; added full `releaseAll()` cleanup in D-pad/joystick/trigger engines and non-finite guards across `devices/engines/`.
  - **Theme, popups & widgets**: fixed `SectoredPlatePainter` `saveLayer` local coordinates, `HomingPainter`/sculpted homing bounds, `PointingStickPad` nested overlay offset, vertical alternate popup order, `KeyboardTheme.effectivePopup` fields, border/sub-theme `lerp`, `KeyboardBarButton` hold/focus/RTL/equality, deferred disposal in `HardwareKeyMirror`/`KeymapView`, `OverlayEntry.dispose()`, `keyTextStyle` scaling, and `semanticLabelBuilder` precedence.

- Breaking: no built-in theme draws Enter and layer keys as pills any more.
  `materialLight`, `materialDark` and `fromSeed` leave
  `primaryKeyBorderRadius` and `layerKeyBorderRadius` null, so those keys use
  the ordinary key corners, in `UsEnKeymap` too. A host that wants pills sets
  the two radii itself.

- Turning reduced motion on while a key is held no longer freezes its
  press at 0: the cap paints its end state instead of looking unpressed.

- `KeyStyle.lerp` keeps a null keycap null, so a marked key on a sculpted
  board stays sculpted through a theme animation.

- A custom keycap's legends follow its face: `pressOffset` is asked at the
  press being painted, and the whole offset moves the legends.

- `KeyLegendLayout`, `KeyboardCaseTheme` and `KeyboardBoardTheme.copyWith`
  can clear their nullable fields by passing null, as `KeyboardSizing`'s
  already could.

- `KeymapView` reads a transparent board as light or dark from its keys,
  so a light physical theme keeps light mark and group plate colours. It
  also keeps its derived theme between rebuilds, so the keyboard's
  identity-keyed theme caches still hit.

- Sculpted keycaps are much cheaper to draw: their shadows and edges no
  longer ask the GPU for a blur pass per key.

- Printed legends (`KeyLegendLayout.stacked`, `topLeft` and `centered`)
  shrink to stay inside the keycap face, and words are set at one small
  size, except the ones a key types.

- A key's `primaryLegend` is drawn whole: its text style, colour, size,
  scale, builder and icon-with-text all apply, the same way they do to
  legends at the other positions. An explicit legend size is honoured at
  every position, a printed key's shifted legend shares the main legend's
  style, and an icon stays left of its text in right-to-left apps.

- A `ShiftAction` key with legend text shows that text instead of the
  arrow glyph, and the press popup of a printed key previews what
  releasing it types, with Shift and Caps Lock applied.

- New: `KeyboardTheme.physical()` is the one switch to the physical
  look: the Material preset for a `brightness`, with printed legends in
  a stacked layout, `KeycapStyle.sculpted()` keycaps and a
  `KeyboardCaseTheme.physical()` case that hugs the keys. A caller can
  override the base theme, the legend layout, the keycap or the case.

- Breaking: the keyboard's background, padding and case are now one
  `KeyboardTheme.board`, a `KeyboardBoardTheme`.
  `KeyboardTheme.backgroundColor`, `outerBackgroundColor` and
  `keyboardPadding` are gone from the theme and live on the board as
  `backgroundColor`, `outerBackgroundColor` and `padding`. The board also
  carries `caseTheme`, a `KeyboardCaseTheme` that draws a case around the
  key area only: a `decoration`, a `padding` to the keys, an optional
  `plate` under them and a `fit` (`KeyboardCaseFit.keys` hugs the keys,
  `KeyboardCaseFit.width` fills the width; null takes the widget's
  default, width for `LayeredKeyboard` and keys for `KeymapView`).
  `KeyboardCaseTheme.physical()` is a ready-made case for
  `KeycapStyle.sculpted()` caps. `KeymapView` also starts transparent when
  no theme is given. To migrate, write
  `board: KeyboardBoardTheme(backgroundColor: c)` where a
  `KeyboardTheme` took `backgroundColor: c`, move `keyboardPadding` and
  `outerBackgroundColor` into that board, and replace
  `theme.copyWith(backgroundColor: c)` with
  `theme.copyWith(board: theme.board.copyWith(backgroundColor: c))`.

- New: physical keys belong to a layout. `KeyboardLayout.physicalKeys`
  maps slot ids to `PhysicalKeyboardKey`s, like a layout's sensors: every
  layer showing the layout shares them, and editing bindings, layers or
  legends never changes them. `KeyboardLayout.physicalKeyIds` is the
  cached reverse lookup, `KeyboardLayout.copyWith` keeps the map, and
  `validate` rejects a slot the layout does not have and one physical key
  on two slots. Rebuilt layouts keep the map: reshaping a rows layout,
  adding a floating sensor, and the resolver's split of a pinned layout.
  `Keymap.keyIdForPhysical` takes a `PhysicalKeyLookup` policy -
  `layoutOnly` (a tester that knows the board), `layoutThenBindings` (the
  default: the layout's map first, then today's guesses from the
  bindings) or `bindingsOnly` - and `HardwareKeyMirror.lookup` passes one
  through.

- Breaking: keycap shadows now live in a keycap style.
  `KeyboardTheme.keyElevation`, `keyShadowStyle` and `keyShadowColor`
  are gone, and `KeyboardTheme.keycap` (a `KeycapStyle`, default
  `KeycapStyle.flat()`) holds them in `FlatKeycap` (`elevation`,
  `shadow`, `shadowColor`). `KeyShadowStyle` keeps its name and values.
  `KeycapStyle.sculpted()` draws a physical cap: walls lit from above,
  a top face set into them towards the back with rounded-over edges, a
  soft dish, a shadow on the plate below, and a face that sinks while
  the key is pressed, from the key's existing press animation. Its face
  follows the key's shape, polygon keys included. `KeyStyle.keycap`
  styles one key, and `KeyStyle.isHoming` adds a homing bump to any
  style. `CustomKeycap` is the escape hatch,
  like `CustomKeyShape`, and `KeycapGeometry` is the resting outline,
  face and legend bounds a style resolves once per size, shape and
  style. An explicit `KeyStyle.shadow` still replaces the cap's shadow
  on every style, and a sensor surface keeps the flat cap's shadow. To
  migrate, replace
  `keyElevation: e, keyShadowStyle: s, keyShadowColor: c` with
  `keycap: FlatKeycap(elevation: e, shadow: s, shadowColor: c)` (or use
  `KeyboardTheme.copyWith(keycap: …)`); a theme that set none keeps
  today's look.

- Breaking: `KeyboardSizing` is now a sealed class with two variants,
  `StretchedKeyboardSizing` and `UnitKeyboardSizing`, and each mode's
  parameters live only on its own constructor:
  `KeyboardSizing.stretched(...)` takes the width, height, body-units
  and scale parameters, and `KeyboardSizing.units(...)` takes the
  unit parameters. The unnamed constructor, `isUnits` and the other
  mode's parameters on each constructor are gone, and `copyWith` on
  each variant can no longer produce a mixed sizing; switch on the
  type where the mode matters. To migrate, write
  `KeyboardSizing.stretched(...)` where the unnamed constructor was
  used, drop `isUnits:` and any unit arguments from a stretched
  sizing, and keep `KeyboardSizing.units(...)` as it is. Behaviour is
  unchanged for every existing configuration.

- Breaking: key legends are positioned. `KeyBinding` carries a
  `primaryLegend` (a `KeyLegend` of text, an icon, a style and a scale)
  with an optional `primaryPosition`, plus `legends`, a map from
  `KeyLegendPosition` (KLE's twelve slots) to the other printed
  legends. `label` and `icon` stay as shorthands and getters of the
  primary legend. `hintLabel`, `hintAlignment`, `hintBuilder` and
  `caption` are gone, and `KeyboardTheme.legendLayout` (a
  `KeyLegendLayout`, default `KeyLegendLayout.phone()`) replaces
  `KeyboardTheme.hintAlignment`: `.phone()` keeps today's look,
  `.topLeft()`, `.stacked(align:)` and `.centered()` print a physical
  keyboard's legends. Printed legends always show; `showKeyHints` and
  `showKeyCaptions` hide only generated ones. To migrate, write
  `legends: {KeyLegendPosition.topRight: KeyLegend('…')}` where
  `hintLabel` was, `legends: {KeyLegendPosition.bottomCenter:
  KeyLegend('…')}` where `caption` was, and
  `legends: {KeyLegendPosition.topRight: KeyLegend(null, builder: …)}`
  where `hintBuilder` was; drop `hintAlignment` and put the wanted
  position in the theme's `legendLayout` instead.

- The physical legend presets (`.topLeft()`, `.stacked()` and
  `.centered()`) print like a keycap: `KeyLegendLayout.isPrinted`
  keeps legends fixed under Shift, a letter prints once in upper
  case, and a shifted form shares the primary legend's colour and
  weight. `primaryScale` sizes the primary legend, `shiftedScale` is
  now relative to it, and `edgeInset` keeps edge legends a fraction
  of the keycap's shorter side away from its edges. A bottom primary
  legend sits above front legends. `.phone()` is unchanged.

- Fix: editor and tester spoken labels now go through
  `KeyboardStrings`: new `tested`, `warning`, `muted` and
  `selectGroup` words (with built-in translations), the preset key
  marks no longer embed English (an explicit host `semanticLabel`
  still wins), the select-mode "Select"/"Select group" actions on
  keys, sensors and empty slots use the strings, and an empty
  group-member slot offers the same group-selection action as a
  bound member. Marks on empty slots are announced too.

- Fix: `KeyboardLayout.validate` now validates a key group's
  `KeyGroupOutline.plate` polygon shape like a slot polygon and
  rejects a regular polygon (slot or plate) whose rotation is not
  finite.

- Fix: `KeymapView` throws an `ArgumentError` for
  `KeyboardInteraction.typing` from its constructor in release
  builds too (it is therefore no longer const, as a const
  constructor cannot run the check; an enum subset type would have
  needed a new wrapper type throughout), and for an explicit
  `layerName` its keymap does not have, instead of silently staying
  on the previous layer. The default layer is now used only when
  `layerName` is null. With an external controller the view still
  replaces its keymap and switches its layer after the frame, as
  documented. `KeymapView` also takes `strings:`, like
  `LayeredKeyboard`.

- Fix: `HardwareKeyMirror` ignores key-ups it never pressed, shares
  one slot between physical keys that map to it (left and right
  Shift included) until the last owner releases, and no longer
  swallows an `ArgumentError` a host behaviour throws from a real
  press: a mapped key id with no key on the current layer is checked
  up front, skipped for the press, and still recorded for `onKey`.

- New: interaction modes for keyboard testers and keymap editors.
  `LayeredKeyboard`, `LayeredKeyboardInput` and
  `LayeredKeyboardOverlay` take `interaction:` —
  `KeyboardInteraction.typing` (the default), `.select` (a tap on a
  key, empty slot or sensor calls `onKeySelected` with a
  `KeySelection` and runs nothing) and `.display` (touches pass
  through; keys show only `showPressed` and marks) — plus `marks:`.
- New: pressing keys from code by slot id on
  `LayeredKeyboardController`: `pressKey`, `releaseKey`, `tapKey`
  and `releaseAllKeys` (called by `dispose`), through the normal
  press path, so hold-tap, behaviours and device output apply.
  `showPressed`/`clearShownPressed` change only how a key looks,
  and `pressedKeyIds` names the slots that look pressed next to
  `pressedBindings`.
- New: key marks. `KeyMarks` holds a `KeyMark` per slot id — style,
  badge and semantic label, with `selected`, `success`, `warning`
  and `muted` presets whose styles live in the new
  `KeyboardMarkTheme` on `KeyboardTheme.mark`, carried by every
  preset and by `fromSeed`, `fromPalette` and `fromMaterialColors`.
  Marks are paint only, under the pressed look and the focus ring.
- New: true-unit sizing. `KeyboardSizing.units(unitSize:, minUnitSize:,
  maxUnitSize:, unitAspectRatio:, spacing:, overflow:)` draws 1u at
  its real size — square by default, wider keys exact multiples —
  centred in the space it gets, with the gap between keys a fraction
  of 1u and labels scaling with the unit. `KeyboardUnitOverflow.scale`
  shrinks below the minimum unit to fit; `.scroll` keeps the minimum
  and scrolls sideways. `KeyboardLayout.widthUnits`/`heightUnits`
  and `Keymap.widthUnits`/`heightUnits` (the largest over its
  layouts) give the units. `LayeredKeyboardInput` keeps its ordinary
  sizing unless a units sizing is passed.
- New: `KeymapView`, one layer of a `Keymap` with no toolbar,
  footer, suggestions, panels or feedback. It owns its controller
  unless given one, its `interaction` is limited to select and
  display, and it switches on a `layerName` or `keymap` change, so
  several views show every layer at once.
- New: `HardwareKeyMirror`, built only on `HardwareKeyboard`:
  physical key events light the matching key with `showPressed`,
  or press it with `runActions`, and everything it pressed is
  released on unmount and on losing focus. Which key a physical
  key belongs to is a custom `keyIdFor`, else
  `Keymap.keyIdForPhysical` on the current layer, and the handler
  returns `consumeEvents`.
- New: rotated keys and sensors on a canvas. `CanvasChild` gains
  `rotation` (degrees clockwise), `pivot` (the canvas point the child
  turns about, so a cluster can share one) and `isLabelUpright` (the
  label and hints stay readable while the cap turns), and
  `CanvasNode.fitted` sizes a canvas from its children's rotated
  bounds with a padding. `KeyGeometry` gains `rotation` (radians),
  `center`, `bounds`, `toLocal`/`toBody` and `outlinePath`;
  `SensorGeometry` gains the same turn. Painting, hit tests, floating
  sensor cutouts, gestures (a turned key's slide, word swipe and
  spacebar trackpad run along the key, and a turned sensor's contacts
  are in its own frame), popups (upright, anchored to the turned
  bounds), semantics rectangles and focus order follow the turn.
  `KeyboardLayout.validate` checks a turned child's rotated bounds
  inside its canvas.
- New: polygon keys and outline spacing. `KeyShape.polygon(vertices)`
  (fractions of the cell, concave allowed, compared by value) and
  `KeyShape.regularPolygon(sides:, rotation:)` space along their outline:
  the keycap is the whole cell, every edge moves inward by half the key
  spacing (the units spacing under `KeyboardSizing.units`), corners are
  mitred and rounded by the key corner radius, so tessellated neighbours
  keep exactly one spacing on slanted edges too. A touch in the spacing
  goes to the nearest outline under the default hit policy.
  `CustomKeyShape.outline((cell, inset) => ...)` (also
  `KeyShape.customOutline`) opts a custom shape into the same spacing;
  the plain `KeyShape.custom` keeps the rectangle inset. `KeyGeometry`
  gains `outlineInset` and `outlineCornerRadius`, and its `outlinePath`
  is the inset outline a polygon key paints and is touched through.
  `KeyboardLayout.validate` rejects polygon vertices that do not form one
  simple polygon inside the cell, and resolving a layout reports the slot
  whose inset would collapse its polygon at the resolved spacing.
  `Tessellations.triangles`, `.hexagons` (pointy-top or flat-top) and
  `.rhombi` build canvases of edge-to-edge tiles. Polygon keys compose
  with rotation, floating-sensor cutouts (placed on the shared polygon
  edge), selection bounds (the outline's bounds) and marks.
- New: key groups. `KeyGroupNode` holds ordinary keys in one fitted frame
  behind a plate: `KeyGroupOutline.none`, `.plate(shape)`, `.hull` or
  `.union`, themed by the new `KeyboardTheme.keyGroup` and overridable per
  group with `plateStyle`. Each member keeps its id, shape and per-layer
  binding, and works with behaviours, marks, select mode and focus like any
  key; the group never types anything by itself. `KeyGroupNode.partitioned`
  cuts one shape into sector slice keys, inset by half the key spacing on
  every edge, with an optional centre disc member or dead hole, and
  `KeyGroups.dPad`, `.cross`, `.diamond` and `.invertedT` preset the common
  clusters. The public surface is `KeyGroupNode`, `KeyGroupOutline`,
  `KeyGroupTouch`, the `KeyGroups` presets, `KeyGroupTheme`, and
  group selection through `KeyGroupSelection` and `onGroupSelected`;
  the resolved group geometry stays internal, as the resolver's
  `LayoutResolution` is not exported. `KeyGeometry.groupId` names a
  member's group. A touch on a plate goes to
  the nearest member; a partitioned group resolves a touch by angle and
  radius. Groups compose with rotation, polygon members, units sizing and
  floating-sensor cutouts.
- New: key group touch rules, focus and selection. `KeyGroupTouch.roll`
  moves a held touch's press between members by angle without lifting
  (the first member gets a normal release; leaving the plate keeps the
  last member until the lift), and `.chord` adds bands of `chordAngle`
  degrees (30 by default) between neighbours that press both, so a
  four-key D-pad gives eight directions; `KeyboardLayout.validate`
  checks the band against the narrowest neighbour gap. Inside roll and
  chord groups the alternates popup, slide down, spacebar trackpad and
  Backspace word swipe are off, while long press repeats and behaviours
  hear every press and release — each press still gets exactly one
  release, also across a layer or keymap change mid-touch. A group is
  one focus traversal group (directional entry at the nearest member,
  movement by direction, tab in declaration order). `KeySelection` gains
  `groupId`; in select mode a long press calls the new
  `LayeredKeyboard.onGroupSelected` with a `KeyGroupSelection` (also on
  `LayeredKeyboardInput`, `LayeredKeyboardOverlay` and `KeymapView`),
  falling back to selecting the member without it. `KeyMarks` accept a
  group id and paint on the plate. A partitioned group's plate and a
  `DPadSensor` face now share one internal sectored-plate painter.
- New: keymap lookups and edit helpers for editors.
  `Keymap.keyIdsWhere` finds the keys of a layer whose binding
  passes a test, `Keymap.keyIdForPhysical` prefers a device key or
  chord, then a character or label match, then the built-in roles,
  reading order breaking ties. `KeyboardLayer.withBinding` and
  `withSensorBinding` set or remove one binding,
  `Keymap.replaceLayer` puts an edited layer back (throwing when
  it is not there) and `addLayer` adds one (throwing on a
  duplicate); both validate.
- Breaking: `KeyboardTheme.materialLight` and `materialDark` now carry
  Gboard's colors and spacing; the `gboardLight`/`gboardDark` names and
  the earlier themes of the same names are gone.
  `KeyboardTheme.forPlatform` already used these colors elsewhere.
- Breaking: the built-in panels moved to the companion package
  `flutter_layered_keyboard_panels`. `EmojiPanel`, `EmojiSearchPanel`,
  `EmojiPanelController`, `EmojiButton`, `EmojiCatalog`, `EmojiCategory`,
  `EmojiEntry`, `ClipboardPanel`, `ClipboardPanelController`,
  `ClipboardEntry`, `TextEditingPanel`, `MenuPanel`, `LanguagePanel`,
  `AppearancePanel`, `KeyboardThemeOption`, `KeyboardFontOption`,
  `KeyboardEmojiFontOption` and `KeyboardIconPack` are no longer in this
  package, and the `ThemePanel` typedef is deleted. Register the panels
  from that package instead; their `defaultPanelId` constants are gone,
  and the ids are `KeyboardPanelIds` here.
- Breaking: `LayeredKeyboard` no longer registers the emoji panel itself,
  and `UsEnKeymap.defaultKeymap` has no emoji key. `withEmojiKey` and
  `rowsWithEmojiKey` add it (opening `KeyboardPanelIds.emoji`);
  `withoutEmojiKey` and `rowsWithoutEmojiKey` are removed, and
  `withNumberRow({bool emojiKey})` now defaults to no emoji key. The other
  letter keymaps likewise have no emoji key unless built with one.
- Breaking: the emulated device models moved to the companion package
  `flutter_layered_keyboard_devices`. `EmulatedDevices`,
  `EmulatedInputSource`, `EmulatedKeyboard`, `EmulatedMouse`,
  `EmulatedGamepad`, `EmulatedTouchpad` (with their configs and states),
  `EmulatedDeviceEvent` and its subclasses, `AuxiliaryAxisConfig`,
  `RumbleState`, `RumbleFeedback`, `TouchpadContact` and the
  `EmulationClock`/`EmulationScheduler`/`EmulationTimer` types are no longer
  in this package; `FakeEmulationScheduler` is in that package's
  `testing.dart`. `LayeredKeyboardController(devices:)` is now `deviceOutput:`,
  taking the new `DeviceOutput` interface exported here, which
  `EmulatedDevices.attach()` provides; `controller.devices` and
  `controller.deviceSource` are replaced by `controller.deviceOutput`. The
  device vocabulary stays here: the device actions, `MouseButton`,
  `GamepadButton`, `GamepadAxis`, `AuxiliaryAxis`, `DPadDirection`,
  `HatSwitchPosition`, `ConsumerKeys`, `SystemKeys`, `EmulatedKeyLabel`,
  `KeyboardLeds`, `TargetKeyboardLayout`, `TargetKeyStroke`, `KeyboardOutput`,
  and the sensors with their engines.
- Breaking: `TextInputHandler` is removed; `InputComposer` is the only text
  pipeline. It now takes `clipboardHistory:` and its `clock:` is a
  `KeyboardClock` (the new exported `DateTime Function()` typedef every
  `clock:` parameter in this package uses). `LayeredKeyboardInput(textInputHandler:)`
  is replaced by `composer:` (plus its own `clipboardHistory:`).
  `TextEditingControllerTarget` gains `undoController:` with `undo()`/`redo()`
  (paste and focus-before-edit were already its pipeline's job through
  `attachTarget`). To type into a plain controller, attach its target:
  `controller.attachTarget(target, composer: …, capitalization: …)` returns
  a `KeyboardTextAttachment` (`detach()`, `composer`); attaching again
  detaches the previous target, and disposing the controller detaches.
- Breaking: the controller's panel members moved to `controller.panels`, a
  `KeyboardPanelController`: `openPanel`/`closePanel`/`closeAllPanels`/
  `replaceTopPanel`/`setPanelBackHandler`/`panelStack`/`topPanelId`/
  `hasOpenPanel` on the controller are now `open`/`close`/`closeAll`/
  `replaceTop`/`setBackHandler`/`stack`/`topPanelId`/`hasOpenPanel` on
  `controller.panels`. `KeyboardPanelContext` keeps its `close()` and gains
  `tap(KeyBinding)` and `redirectedTextTarget` for panels that dispatch keys.
- Breaking: the controller's binding entry points are internal now.
  `pressKey`/`releaseKey`/`tapKey`/`longPressKey`/`repeatKey` taking a
  `KeyBinding`, `activateHold`/`releaseHold`, and the `@internal` members
  (`now`, `sensorEngines`, `layerSensorBinding`, `keyOfSensor`,
  `storedSensorValue`, `storeSensorValue`, `emitSensorEvent`,
  `markKeyPressIdle`, `activatePendingSensorHoldTaps`, `heldMomentaryKeys`,
  `shouldDim` and its counters, `focusedBinding`'s setter,
  `redirectedTextTarget`,
  `redirectPanelText`, `handlePanelBack` and the panel-registration plumbing)
  moved to the non-exported `KeyboardRuntime`. A host that taps a binding
  from its own button uses the new `tapBinding(KeyBinding)`. The
  `isFieldPrivate` getter stays public; its setter is internal.
- Breaking: `WordComposer` is removed; `InputStage` replaces it.
  `InputComposer(wordComposer:)` is now `InputComposer(stages:)`, running
  the stages in order after multi-tap and before the double-space period,
  the first to consume the event winning, with `dispose()` added to the
  contract. The default composing stage runs while the host gave no
  stages, after any a language brought. `HangulStage` and `MultiTapStage` are public now, and a
  language carries its stages in `KeyboardLanguage.createInputStages`
  (none by default; Korean returns `[HangulStage()]`), which
  `LayeredKeyboardInput` and `attachTarget(..., language:)` append after
  the composer's own stages. The hidden rule that Hangul ran whenever no
  word composer was set is gone: a plain `InputComposer()` types jamo
  as themselves.
- Breaking: `CustomAction` is now an `abstract base class` hosts
  subclass, with overridable `semanticLabel`, `label`, `icon`,
  `isRepeatable` and `isDeviceAction`. `KeyboardAction.custom(id, data:)`
  keeps its name and builds the exported `NamedCustomAction`, which
  carries the `id` and `data` `CustomAction` used to, with the same deep
  value equality; subclasses work in key bindings, alternates, hold-taps,
  macros, toolbar and radial items and sensor bindings, and are reported
  through events and activation listeners like any action.
- Breaking: the public-API audit renames and removals. `EmojiEntry.char`
  is `character`, `CharacterAction.value` is `character`, the sensor
  press id is `pressKeyId` and the engine's resolved binding is
  `pressKeyBinding`, `pressedKeys`/`focusedKey` are
  `pressedBindings`/`focusedBinding`, the devices package speaks of
  `targetLeds`/`setTargetLeds`, a sensor environment names its
  `popupRect`/`popupTopInset`, conditional layers name
  `ifLayerNames`/`thenLayerName`, `LayeredKeyboardInput.enabled` is
  `isEnabled`, the controller's `latchModifiers` and
  `returnToDefaultLayerOnSpace` are `shouldLatchModifiers` and
  `shouldReturnToDefaultLayerOnSpace`, `ModMorphBehavior`'s flags are
  `shouldMorphWhenShifted`/`shouldKeepModifiers`,
  `UsEnKeymap.build` takes `hasEmojiKey:`/`hasNumberRow:`,
  `LayeredKeyboardKeymapResolver` is `KeymapResolver`,
  `ConsumerKeys.acBack`/`acHome` are `browserBack`/`browserHome`, the
  input handle shows and hides the keyboard by name, `SensorEngine`
  loses `internals`, `layerBinding` and `runAction` from its public
  surface (built-ins tap through `context.tapAction`, and the
  controller gains `tapAction`), the duplicate
  `KeyboardTheme.material` builder is removed in favour of
  `fromMaterialColors`, and the receive-only classes take no public
  constructors. `TextTargetEditing` is exported as public API for
  custom text targets, every `KeyBinding` factory takes the full
  presentation parameters, and `KeyboardSizing`/`KeyboardBehavior`
  `copyWith` can clear their nullable fields. The migration table
  below lists each rename.
- Breaking: `DeviceOutput` is now a plain `abstract class` to extend
  rather than an interface to implement in full: every method defaults
  to doing nothing and every capability getter to false or 0, so a sink
  overrides only what it drives. It gains
  `handleCustomAction(action, isDown:)`, which the controller calls on
  the press and release of a custom action whose `isDeviceAction` is
  true, when the output includes devices — from keys, hold-taps, macros
  and sensors alike. `EmulatedInputSource` extends it.
- Key behaviours decide over time what a press means. Subclass the exported
  `KeyBehavior` (`createState`, `semanticLabel`), drive the press through
  its `KeyBehaviorContext` (`tap`/`press`/`release`, `startTimer`, the
  layer, Shift, modifiers and timing to read, `showAlternate`, `finish`,
  `sharedState` keyed by slot and behaviour, and `deferOtherKey`), and put
  it on a key with `KeyboardAction.behavior` or `KeyBinding.behavior`. A
  behaviour action works in keys, alternates, toolbar and radial items and
  a sensor's press key; `Keymap.validate` rejects it inside a macro, a
  hold-tap or another behaviour's emitted actions. The built-in
  `TapDanceBehavior` (ZMK `&td`) and `ModMorphBehavior` (ZMK `&mm`) are
  written on the public API only.
- `KeyBinding` gains `data`, host metadata the package never reads. It is
  part of equality, hashing and `copyWith`, every factory takes it, and it
  is readable from `keyBuilder`, `labelBuilder` and event listeners through
  the binding.
- `LayeredKeyboardEvent.isActivation` is true for taps and repeats, and the
  controller takes an `onActivation:` constructor listener plus
  `addActivationListener`/`removeActivationListener`, fired for activations
  only, after the key event listeners.
- Breaking: the cut/copy history parameters are renamed `clipboardHistory`
  (`TextInputHandler.clipboard`, `LayeredKeyboardInput.clipboard` and the
  `clipboard`/`clipboardOverride` parameters) and take the new
  `ClipboardHistory` interface exported here; the panels package's
  `ClipboardPanelController` implements it. Private typing still records
  nothing.
- `package:flutter_layered_keyboard/panel_kit.dart` is a second public
  library for panel packages: `KeyboardBar`, `KeyboardBarMetrics`,
  `KeyboardBarPlacement`, `keyboardBarHeight`, `KeyMotion`,
  `KeyMotionBuilder` and `StoredListSync`.
- `KeyboardTheme.fromMaterialColors` builds a Material theme from a
  `KeyboardMaterialColors` filled from the host app's `ColorScheme` roles,
  and `KeyboardTheme.fromSeed` generates one from a seed color, so
  different seeds give different themes in the Material presets' shape.
- `AppearancePanel` groups appearance in one panel, like Gboard's and
  WMKeyboard's: the menu's Theme item (previously dimmed and disabled)
  is now Appearance and opens it, with Themes, Icons, Emoji and Fonts
  tabs. Like the menu, each tab pages two choices at a time, side by
  side (swiped sideways, with dots): themes as little keyboards
  previewed in their own colors with the name overlaid, icon packs as
  glyph samples, emoji fonts as faces, fonts as a pangram. Tapping
  applies through the matching callback and leaves the panel open (an
  icon pack applied by swapping the keymap closes it, showing the
  restyled keys). Hosts pass their own options — seed or app-color
  themes, bundled fonts, emoji font families — and a tab with no
  callback is disabled. The panel was first built as a themes-only
  `ThemePanel` in this development cycle; it now lives in
  `flutter_layered_keyboard_panels` as `AppearancePanel`, under
  `KeyboardPanelIds.appearance`.
- Languages: `KeyboardLanguage` (id, name, native name, direction,
  alphabet, accents and a letters keymap) and `KeyboardLanguageRegistry`,
  with built-in letters keymaps for Indonesian, Spanish, French
  (AZERTY), German (QWERTZ), Portuguese and Arabic. `DefaultKeymapResolver`
  takes a `language:` whose letters serve ordinary text under an
  explicit `text:` slot; email, URL, password and numeric layouts are
  unchanged, and French/German punctuation keys keep their US positions
  for now. `LanguagePanel` (in `flutter_layered_keyboard_panels`) is the
  picker: a long press of the spacebar opens it when registered, tapping
  reports the language and closes.
- The keyboard's own words are localized: `KeyboardStrings` (every
  field defaulting to English, so hosts override per word) carried on
  `KeyboardLanguage.strings` and read from the keyboard's `strings`
  (or its options'), with full sets for the built-in languages. Panel
  titles, buttons and spoken labels speak the selected language;
  emoji category names remain catalog data.
- Language selection can be automatic: `DefaultKeymapResolver(languages:
  registry, useSystemLanguage: true)` follows the system locale (exact
  tag, then language and script, then language alone) with a
  `fallbackLanguageId` ahead of English; an explicit `language:` wins
  over automatic. `KeyboardLanguageRegistry.resolve` exposes the same
  matching. A language can also carry its own email, URL, password,
  digit, decimal, signed and phone keymaps, consulted under the
  resolver's slots, so any built-in layout can be overridden per
  language as well as per resolver.

- The minimum Flutter version is now 3.44.0 (Dart 3.12.0), down from the
  declared 3.47.0, and CI tests that floor. The declared 3.47.0 floor of
  0.5.0-dev.1 was not true: that release used `TextInputType.password`
  and `AutofillHints.emailOTPCode`, which only exist from Flutter 3.50.
  Both uses are replaced — numeric password fields are recognised
  through `obscureText` and the autofill password hints, and the email
  one-time-code hint is matched by its string value.

- `UsEnKeymap.withNumberRow()` builds the US English keymap with a digit
  row above the letters, as an option for hosts that want Gboard's
  number-row setting (the password keymap already had one). Pass it to a
  `DefaultKeymapResolver` slot, such as `text:`, to use it for ordinary
  fields. The digit keys are the symbols layer's own top row.
- Korean is a built-in language: Hangul jamo in the standard two-set
  positions (Shift doubles them), composed into syllables by a new
  Hangul stage in the input pipeline — algorithmic, with no
  dictionary, and replaced along with the word stage when a host
  plugs in its own `WordComposer`. Arabic's top row no longer carries
  Western digit alternates or hints.
- Icon packs resolve at render time: a `KeyboardIconResolver` (the
  keyboard's `iconResolver`, or the input options') maps each key
  icon to the selected pack's glyph, so packs whose glyphs differ
  per key — another font or codepoint — work with no keymap rebuild,
  Enter-action icons included. `KeyboardIconPack` gained an optional
  `resolver` and a `resolveIcon` getter covering the built-in
  families. The built-in panels' and toolbar's chrome icons resolve
  through it too, and popup, suggestion and bar text inherit the
  key font family when their own styles set none.
- Press previews are per pressed key: two fingers down at once
  preview both keys (up to four at a time, oldest first to go), as
  in AOSP's preview pool and WMKeyboard's bubbles, instead of the
  newest press stealing the one bubble. The alternates popup stays
  single-owner, since sliding to choose targets one key.
- Themes reach further: `KeyboardMotionTheme` carries the durations
  for key press/release and slide-down, panel open/close, key-area
  resizes, popup entrances, bar color changes and the suggestion
  swap (each unset field keeping its built-in timing); the popup
  theme sizes its items (`itemScale`, `minItemSize`, `padding`,
  `screenMargin`); keycap shadows take a `keyShadowColor`; and the
  slide-to-alternate distance is part of `KeyboardBehavior`
  (`alternateSlideThreshold`), like `longPressDuration`.
- Breaking: `CalculatorKeymap`, `NavigationKeymap`,
  `ProgrammerKeymap` and `KeypadTextKeymap` are removed. They were
  special-purpose layouts the resolver never chose — calculator and
  navigation only ever appeared as doc and test fixtures — while
  cursor keys already live in the text-editing panel and
  calculator-style fields in the numeric and digit pads. The
  programmer and keypad keymaps now live in the example app, with
  the demos that use them.
- Arabic's letter rows now follow the standard layout (as in AOSP,
  FlorisBoard and WMKeyboard): the home row ends on `ط` (it was
  missing), the top row no longer carries `د`, and the bottom row runs
  `ذ ء ؤ ر ى ة و ز ظ د`. French AZERTY gains its apostrophe key at
  the end of the bottom row, after `n`.
- Arabic no longer renders a Shift key: it has no letter case to
  shift, and AOSP, FlorisBoard and WMKeyboard omit it there too, so
  the bottom row's letters take the width. Korean keeps its Shift
  key, which types the double jamo.
- Fixed a one-frame glitch opening a panel that hides the toolbar: the
  toolbar strip's own crossfade kept the outgoing strip's height alive
  inside the panel transition, growing the keyboard by a toolbar's
  height over the page above and snapping back in the last frame. The
  strip now swaps at once while a panel is involved (the panel
  transition already fades the whole column), and the panel fade itself
  no longer overlaps the two contents or blurs its snapshot.
- Breaking: `KeyId` is removed; every id is a `String`.
  `KeyboardLayer.bindings` is `Map<String, KeyBinding>`, `KeySlot` takes a
  `String` id, `KeyBinding.fallThroughId` and `KeyboardSensor.pressKeyId`
  are `String?`.
  `Keymap.validate()` still rejects bindings with no slot, naming
  the binding id and its layer.
- Breaking: `Keymap.layers` is now a `List<KeyboardLayer>` keyed by
  `KeyboardLayer.name`, and `layouts` a `List<KeyboardLayout>` keyed by
  `KeyboardLayout.id`. Duplicate layer names or layout ids throw an
  `ArgumentError` from `validate()`. `defaultLayerName` is optional and
  defaults to the first layer's name. Look layers and layouts up with
  `layer(layerName)` and `layout(id)`; `layerNames` lists the names.
  `copyWith`, `withLayer`, `withoutLayer`, `withIconFontFamily`,
  `withFloatingSensor` and `mapBindings` follow.
- Breaking: the built-in keymaps are built, not selected.
  `UsEnKeymap.build({hasEmojiKey, hasNumberRow, pointingStick,
  pointingStickSize})` replaces `defaultKeymap`, `withEmojiKey`,
  `withNumberRow()`, `withPointingStick()` and `withPointingStickKey()`;
  `UsEnKeymap.standard` is `build()` with no options.
  `PointingStickPlacement` gains `key` for the stick-as-a-key variant.
  Every other keymap's `defaultKeymap` is now `standard`, and
  `NumericKeymap.decimalKeymap`/`signedKeymap` are `decimal`/`signed`
  (likewise `KeyboardLanguage.signedKeymap` is now `signed`). The public
  `defaultRows`, `rowsWithEmojiKey` and `numberRow` row constants stay
  for hosts that compose their own letters layers.
- Breaking: `KeyBinding.themeOverride` is replaced by `style`, a
  `KeyStyle?` merged over the theme's values for the key's role. `KeyStyle`
  carries `color`, `pressedColor`, `textColor`, `iconColor`, `border`,
  `textStyle`, `hintTextStyle`, `borderRadius` and `shadow`, and has
  `copyWith`, `lerp`, `==` and `hashCode`. Per-key spacing and elevation
  from a theme override are gone; `LayeredKeyboardKey.theme` still
  overrides the whole theme for one key widget.
- Breaking: `LayeredKeyboard`'s sizing and behavior parameters are
  grouped into `KeyboardSizing` (`width`, `height`, `bodyUnits`,
  `minWidth`, `maxWidth`, `baseWidth`, `minScale`, `maxScale`) and
  `KeyboardBehavior` (`showPressPopups`, `showKeyHints`,
  `showKeyCaptions`, `alternatePopupOrientation`,
  `isDimmedOnAlternatePopup` — renamed from `dimOnAlternatePopup` —
  `enableAlternateSlide`, `alternateSlideThreshold`,
  `enableSpacebarTrackpad`, `enableKeyPressAnimation`,
  `enableFocusNavigation`, `shapeHitPolicy`, `longPressDuration`),
  passed as `sizing:` and `behavior:`. Both are `@immutable` with const
  defaults, `copyWith`, `==` and `hashCode`; `showPressPopups` is now a
  nullable `bool?` where null decides from the field (off when obscured,
  on otherwise). `LayeredKeyboard.feedback` is now nullable too: null
  takes the surrounding `LayeredKeyboardInput`'s feedback.
- Breaking: `LayeredKeyboardOverlay` takes `behavior:` (a
  `KeyboardBehavior`) in place of its `showPressPopups`, `showKeyHints`,
  `showKeyCaptions`, `alternatePopupOrientation`, `enableAlternateSlide`,
  `alternateSlideThreshold`, `enableKeyPressAnimation`,
  `enableFocusNavigation` and `longPressDuration` parameters.
- Breaking: `LayeredKeyboard.animationDuration`/`animationCurve` and
  `LayeredKeyboardInput.animationDuration`/`animationCurve` are removed.
  Showing and hiding now reads `showDuration`/`showCurve` from
  `KeyboardMotionTheme` (300ms and `Curves.easeOutCubic` by default;
  the input's slide was 250ms before and now shares the 300ms default).
- Breaking: `DefaultKeymapResolver.automaticLanguage` is renamed
  `useSystemLanguage`.
- `LayeredKeyboardInput` gains `theme`, `toolbar`, `footer`, `panels`,
  `sizing`, `behavior`, `language`, `languages`, `useSystemLanguage`
  and `fallbackLanguageId`, which its default builder uses — a null
  `theme` keeps the platform theme and a null `footer` keeps the
  platform footer — so a themed, paneled or languages keyboard needs
  no `keyboardBuilder` (which stays for full control). The language
  feeds the default keymap resolver and chooses the keyboard's
  `strings`. `LayeredKeyboardInputOptions` gains `language` with the
  same effect for its subtree. Under the input, a `LayeredKeyboard`
  that leaves a value unset (Enter action, feedback, suggestions,
  words, icon resolver, least key-area height, obscured press
  previews) now takes it from the focused field instead of its
  builder having to copy those values by hand.
- A host's own sensor works like a built-in one: `CustomSensor` (with
  its `createEngine` and `buildFace`) and `CustomSensorBinding` are
  exported from the main library, placed and bound like any sensor,
  focused when it asks for focus, and themed and announced the same
  way. A keymap accepts any binding on a `CustomSensor`, and
  `CustomSensorBinding` may bind any sensor, which a built-in engine
  treats as no binding. A custom engine reports its own events with
  `CustomSensorEvent` (`id`, `data`, `layerName`). The third public library,
  `package:flutter_layered_keyboard/sensor_kit.dart`, holds what a
  sensor package builds with: `SensorEngine`, the new
  `SensorEngineContext` facade (which never exposes the runtime), and
  every helper a built-in engine uses.
- `KeyboardTheme` gains `extensions` (by type) and `extension<T>()`,
  mirroring `ThemeData.extensions`, with the new exported
  `KeyboardThemeExtension<T>`; `copyWith`, the new `KeyboardTheme.lerp`,
  equality and hashing include them.
- Breaking: the remaining region names follow the sensors they became,
  and the ones now public are in `sensor_kit.dart`: `SensorContact`
  (with `sensorRect`), `SensorPressVisuals`, `SensorEnvironment`,
  `SensorPalette`, `SensorOutline`, `SensorDirection`,
  `KeyboardLayout.sensorIds` (was `regionIds`), sensor error messages,
  and the `sensor:` widget keys (was `region:`).

- Breaking: the renames of the last phase: `KeyboardKeymap` is `Keymap`,
  a `LayeredKeyboardEvent`'s key is its `binding`, `KeyBinding`'s id is
  its `fallThroughId` and its character factory is `character`, the
  device actions are `DeviceKeyAction` and `KeyboardAction.deviceKey`
  (and their chord forms), `KeyboardAction.dismiss` is
  `dismissKeyboard`, and `layerTap`/`modTap` are gone in favour of
  `holdTap`. The `KeyboardThemes` presets are static members of
  `KeyboardTheme`, `KeyboardLanguage.builtIns` replaces
  `KeyboardLanguages`, regions are sensors, placed children are canvas
  children, `LayeredKeyboardHost` is `LayeredKeyboardOverlay`, the host
  layout is the target layout, and the boolean fields that did not read
  as questions now do. The table below lists every rename and removal
  from all eight phases and the public-API audit that followed.

### Migrating from 0.5.0-dev.1

Every rename and removal in this release, in phase order. Names that
moved packages keep their names in the package named in the right
column.

| Phase | 0.5.0-dev.1 | 0.6.0-dev.1 |
|---|---|---|
| 1 | `EmojiPanel`, `EmojiSearchPanel`, `EmojiPanelController`, `EmojiButton`, `EmojiCatalog`, `EmojiCategory`, `EmojiEntry`, `ClipboardPanel`, `ClipboardPanelController`, `ClipboardEntry`, `TextEditingPanel`, `MenuPanel`, `LanguagePanel`, `AppearancePanel`, `KeyboardThemeOption`, `KeyboardFontOption`, `KeyboardEmojiFontOption`, `KeyboardIconPack` in the core | The same names in `flutter_layered_keyboard_panels` |
| 1 | `typedef ThemePanel` | Removed; use `AppearancePanel` |
| 1 | Each panel's `defaultPanelId` constant | `KeyboardPanelIds.emoji`, `.emojiSearch`, `.clipboard`, `.textEditing`, `.menu`, `.language`, `.appearance` |
| 1 | The emoji panel registered by `LayeredKeyboard` itself | Register `EmojiPanel.panels()` from `flutter_layered_keyboard_panels` |
| 1 | `clipboard:` and `clipboardOverride:` parameters typed `ClipboardPanelController?` | `clipboardHistory:` typed `ClipboardHistory?` |
| 2 | `EmulatedDevices`, `EmulatedInputSource`, `EmulatedKeyboard`, `EmulatedMouse`, `EmulatedGamepad`, `EmulatedTouchpad` with their configs and states, `TouchpadContact`, `AuxiliaryAxisConfig`, `RumbleState`, `RumbleFeedback`, `EmulatedDeviceEvent` and subclasses, `EmulationClock`, `EmulationScheduler`, `EmulationTimer`, `SystemEmulationClock`, `SystemEmulationScheduler` in the core | The same names in `flutter_layered_keyboard_devices` |
| 2 | `FakeEmulationScheduler` in the core | `FakeEmulationScheduler` in the devices package's `testing.dart` |
| 2 | `LayeredKeyboardController(devices:)` | `LayeredKeyboardController(deviceOutput:)` taking a `DeviceOutput`, as `EmulatedDevices.attach()` provides |
| 2 | `controller.devices` | `controller.deviceOutput` |
| 2 | `controller.deviceSource` | `controller.deviceOutput` |
| 3 | `TextInputHandler` | Removed; `InputComposer` is the only text pipeline |
| 3 | `TextInputHandler.applyEventToController`, `TextInputHandler.applyAndCapitalize` | `controller.attachTarget(target, composer:, capitalization:)` returning a `KeyboardTextAttachment` |
| 3 | `LayeredKeyboardInput(textInputHandler:)` | `LayeredKeyboardInput(composer:)` plus its own `clipboardHistory:` |
| 3 | `controller.openPanel` | `controller.panels.open` |
| 3 | `controller.closePanel` | `controller.panels.close` |
| 3 | `controller.closeAllPanels` | `controller.panels.closeAll` |
| 3 | `controller.replaceTopPanel` | `controller.panels.replaceTop` |
| 3 | `controller.setPanelBackHandler` | `controller.panels.setBackHandler` |
| 3 | `controller.panelStack` | `controller.panels.stack` |
| 3 | `controller.topPanelId` | `controller.panels.topPanelId` |
| 3 | `controller.hasOpenPanel` | `controller.panels.hasOpenPanel` |
| 3 | `controller.tapKey(KeyBinding)` | `controller.tapBinding(KeyBinding)` |
| 3 | `pressKey`, `releaseKey`, `longPressKey`, `repeatKey`, `activateHold`, `releaseHold` taking a `KeyBinding` on the controller | Removed from the controller (internal, on `KeyboardRuntime`) |
| 3 | `clock:` parameters typed `DateTime Function()` | `clock:` parameters typed `KeyboardClock` |
| 4 | `KeyId` | Removed; every id is a `String` |
| 4 | `KeyboardKeymap.layers` and `layouts` as maps | `Keymap.layers` and `layouts` as lists keyed by `KeyboardLayer.name` and `KeyboardLayout.id`, looked up with `layer(name)` and `layout(id)` |
| 4 | `UsEnKeymap.defaultKeymap` | `UsEnKeymap.standard` |
| 4 | `UsEnKeymap.withEmojiKey` | `UsEnKeymap.build(hasEmojiKey: true)` |
| 4 | `UsEnKeymap.withNumberRow()` | `UsEnKeymap.build(hasNumberRow: true)` |
| 4 | `UsEnKeymap.withPointingStick()` | `UsEnKeymap.build(pointingStick: ...)` |
| 4 | `UsEnKeymap.withPointingStickKey()` | `UsEnKeymap.build(pointingStick: PointingStickPlacement.key)` |
| 4 | `UsEnKeymap.withoutEmojiKey`, `UsEnKeymap.rowsWithoutEmojiKey` | Removed; the standard keymap has no emoji key |
| 4 | `defaultKeymap` on the other built-in keymaps | `standard` on each |
| 4 | `NumericKeymap.decimalKeymap` | `NumericKeymap.decimal` |
| 4 | `NumericKeymap.signedKeymap` | `NumericKeymap.signed` |
| 4 | `KeyboardLanguage.signedKeymap` | `KeyboardLanguage.signed` |
| 4 | `KeyBinding.themeOverride` | `KeyBinding.style` (`KeyStyle?`) |
| 4 | `LayeredKeyboard(width:, height:, bodyUnits:, minWidth:, maxWidth:, baseWidth:, minScale:, maxScale:)` | `sizing: KeyboardSizing(...)` with those fields |
| 4 | `LayeredKeyboard(showPressPopups:, showKeyHints:, showKeyCaptions:, alternatePopupOrientation:, dimOnAlternatePopup:, enableAlternateSlide:, alternateSlideThreshold:, enableSpacebarTrackpad:, enableKeyPressAnimation:, enableFocusNavigation:, shapeHitPolicy:, longPressDuration:)` | `behavior: KeyboardBehavior(...)` with those fields, `showPressPopups` now `bool?` |
| 4 | `dimOnAlternatePopup` | `isDimmedOnAlternatePopup` |
| 4 | `LayeredKeyboard.animationDuration`, `LayeredKeyboard.animationCurve` | Removed; `KeyboardMotionTheme.showDuration` and `showCurve` |
| 4 | `LayeredKeyboardInput.animationDuration`, `LayeredKeyboardInput.animationCurve` | Removed; `KeyboardMotionTheme.showDuration` and `showCurve` |
| 4 | `LayeredKeyboardHost` behavior parameters one by one | `LayeredKeyboardOverlay(behavior:)` (renamed in phase 5) |
| 4 | `DefaultKeymapResolver.automaticLanguage` | `useSystemLanguage` |
| 4 | `CalculatorKeymap`, `NavigationKeymap` | Removed |
| 4 | `ProgrammerKeymap`, `KeypadTextKeymap` in the core | Removed from the core (they live in the example app) |
| 4 | `KeyboardThemes.gboardLight`, `KeyboardThemes.gboardDark` | `KeyboardTheme.materialLight`, `KeyboardTheme.materialDark` |
| 4 | `KeyboardThemes.materialLight`, `KeyboardThemes.materialDark` (the 0.5 themes) | `KeyboardTheme.materialLight`, `KeyboardTheme.materialDark` — colors changed to Gboard's; treat as breaking |
| 5 | `KeyboardKeymap` | `Keymap` |
| 5 | `LayeredKeyboardEvent.key` | `binding` |
| 5 | `LayeredKeyboardKey(definition:)` | `binding:` |
| 5 | `KeyBinding.id` | `fallThroughId` |
| 5 | `KeyBinding.char` | `KeyBinding.character` |
| 5 | `KeyAlternate.char` | `KeyAlternate.character` |
| 5 | `KeyAction` | `DeviceKeyAction` |
| 5 | `KeyChordAction` | `DeviceKeyChordAction` |
| 5 | `KeyboardAction.key` | `KeyboardAction.deviceKey` |
| 5 | `KeyboardAction.keyChord` | `KeyboardAction.deviceKeyChord` |
| 5 | `KeyboardAction.dismiss` | `KeyboardAction.dismissKeyboard` |
| 5 | `KeyboardAction.layerTap` | Removed; `holdTap(tap:, hold: KeyboardAction.layerMomentary(...))` (ZMK layer-tap) |
| 5 | `KeyboardAction.modTap` | Removed; `holdTap(tap:, hold: KeyboardAction.modifier(...))` (ZMK mod-tap) |
| 5 | `KeyboardThemes` | Removed; its presets are static members of `KeyboardTheme` |
| 5 | `KeyboardThemes.iosLight` | `KeyboardTheme.iosLight` |
| 5 | `KeyboardThemes.iosDark` | `KeyboardTheme.iosDark` |
| 5 | `KeyboardThemes.windowsLight` | `KeyboardTheme.windowsLight` |
| 5 | `KeyboardThemes.windowsDark` | `KeyboardTheme.windowsDark` |
| 5 | `KeyboardThemes.material(...)` | `KeyboardTheme.fromMaterialColors(...)` |
| 5 | `KeyboardThemes.forPlatform(...)` | `KeyboardTheme.forPlatform(...)` |
| 5 | `KeyboardThemes.materialFromSeed(seed)` | `KeyboardTheme.fromSeed(seedColor: seed)` |
| 5 | `KeyboardLanguages.builtIns` | `KeyboardLanguage.builtIns` |
| 5 | `KeyboardLanguages` | Removed |
| 5 | `RegionSlot` | `SensorSlot` |
| 5 | `RowRegion` | `RowSensor` |
| 5 | `FloatingRegion` | `FloatingSensor` |
| 5 | `RegionGeometry` | `SensorGeometry` |
| 5 | `KeyboardRegionTheme` | `KeyboardSensorTheme` |
| 5 | `KeyboardTheme.region` | `KeyboardTheme.sensor` |
| 5 | `KeyboardTheme.effectiveRegion` | `KeyboardTheme.effectiveSensor` |
| 5 | `Keymap.withFloatingRegion`, `floatingRegions:` | `withFloatingSensor`, `floatingSensors:` |
| 5 | `PlacedChild` | `CanvasChild` |
| 5 | `LayeredKeyboardHost` | `LayeredKeyboardOverlay` |
| 5 | `HostKeyboardLayout` | `TargetKeyboardLayout` |
| 5 | `HostKeyStroke` | `TargetKeyStroke` |
| 5 | `DeviceOutput.hostLayout`, `EmulatedKeyboardConfig.hostLayout` | `targetLayout` |
| 5 | `KeyboardToolbarItem.selected` | `isSelected` |
| 5 | `KeyboardToolbarItem.enabled` | `isEnabled` |
| 5 | `KeyboardBarButton.selected` | `isSelected` |
| 5 | `KeyboardBarButton.enabled` | `isEnabled` |
| 5 | `KeyboardPanel.keepsToolbar` | `showToolbar` |
| 5 | `emphasized` | `isEmphasized` |
| 5 | `repeat` (text-editing panel key) | `shouldRepeat` |
| 5 | `repeats` (direction output) | `shouldRepeat` |
| 5 | `snapToPages` | `shouldSnapToPages` |
| 5 | `jumpsToTouch` | `shouldJumpToTouch` |
| 5 | `playsDetents` | `shouldPlayDetents` |
| 5 | `hintScalesWithKey` | `shouldScaleHintWithKey` |
| 5 | `highlightSourceKey` | `shouldHighlightSourceKey` |
| 5 | `ignorePointer` | `shouldIgnorePointer` |
| 5 | `revealCursor` | `shouldRevealCursor` |
| 5 | `releaseWithoutMovingTypesKey` | `shouldTypeKeyOnReleaseWithoutMoving` |
| 6 | `KeyboardLayout.regionIds` | `sensorIds` |
| 6 | `RegionContact` (internal) | `SensorContact` in `sensor_kit.dart` (its `regionRect` is `sensorRect`) |
| 6 | `RegionPressVisuals` (internal) | `SensorPressVisuals` in `sensor_kit.dart` |
| 6 | `RegionEnvironment` (internal) | `SensorEnvironment` in `sensor_kit.dart` |
| 6 | `RegionPalette` (internal) | `SensorPalette` in `sensor_kit.dart` |
| 6 | `RegionOutline` (internal) | `SensorOutline` in `sensor_kit.dart` |
| 6 | `RegionDirection` (internal) | `SensorDirection` in `sensor_kit.dart` |
| 6 | `SensorEngine`, `SensorEngineContext` (internal) | The same names, public in `sensor_kit.dart` |
| 7 | `WordComposer`, `InputComposer(wordComposer:)` | `InputStage`, `InputComposer(stages:)` (with `reset()` and `dispose()`) |
| 7 | Hangul composition whenever no word composer was set, on the default pipeline | The Korean language's `HangulStage`, carried by `KeyboardLanguage.createInputStages` and appended by `LayeredKeyboardInput` and `attachTarget(..., language:)`; the default composing stage runs while the host gave no stages, after the language's |
| 7 | `CustomAction` with `id` and `data` | Subclass `CustomAction` for your own actions; `KeyboardAction.custom(id, data:)` builds the exported `NamedCustomAction` carrying `id` and `data` |
| 7 | `DeviceOutput` as an interface to implement in full | Extend `DeviceOutput`, overriding only what the sink drives; custom device actions arrive through `handleCustomAction` |
| — | `LayeredKeyboardKeymapResolver` | `KeymapResolver` |
| — | `EmojiEntry.char` (panels package) | `character` |
| — | `EmulatedKeyboardState.hostLeds`, `setHostLeds` (devices package) | `targetLeds`, `setTargetLeds` |
| — | `MiddleButtonScrolling.byHost` | `MiddleButtonScrolling.byTarget` |
| — | `SensorEnvironment.hostRect`, `hostTopInset` | `popupRect`, `popupTopInset` |
| — | `ConditionalLayer.ifLayers`, `thenLayer` | `ifLayerNames`, `thenLayerName` |
| — | `Keymap.layer(String name)` | `layer(String layerName)` |
| — | `LayeredKeyboardInput.enabled` | `isEnabled` (with `onEnabledChanged`) |
| — | `latchModifiers`, `returnToDefaultLayerOnSpace` on the controller | `shouldLatchModifiers`, `shouldReturnToDefaultLayerOnSpace` |
| — | `ModMorphBehavior.whenShifted`, `keepModifiers` | `shouldMorphWhenShifted`, `shouldKeepModifiers` |
| — | `UsEnKeymap.build(emojiKey:, numberRow:)` | `build(hasEmojiKey:, hasNumberRow:)` |
| — | `KeyboardTheme.material(...)` | Removed; `KeyboardTheme.fromMaterialColors(...)` |
| — | `KeyboardSensor.pressKey` (the id a sensor presses) | `pressKeyId` |
| — | `SensorEngine.pressKey` (the resolved binding) | `pressKeyBinding` |
| — | `SensorEngine.internals`, `SensorEngine.layerBinding`, `SensorEngine.runAction` | Removed from the public surface; `binding` and `bindingLayerName` are public, and actions run through `context.tapAction` |
| — | `LayeredKeyboardScope.keyPressOwner`, `sensorPressOwner` (`@internal`) | Removed; the keyboard provides them through an internal scope |
| — | `LayeredKeyboardKey.geometry`, `KeyboardBarButton.feedbackKey` (`@internal` constructor parameters) | Removed from the public constructors; read from internal scopes |
| — | `LayeredKeyboardController.pressedKeys` | `pressedBindings` |
| — | `LayeredKeyboardController.focusedKey` | `focusedBinding` |
| — | `LayeredKeyboardInputDetails.hide` | `hideKeyboard` |
| — | `LayeredKeyboardInputHandle.show()`, `hide()` | `showKeyboard()`, `hideKeyboard()` |
| — | `ConsumerKeys.acBack`, `acHome` | `browserBack`, `browserHome` |
| — | `CharacterAction.value` | `character` |
| — | Public constructors of `SensorKeyPress`, `KeyboardPanelController`, `LayeredKeyboardScope`, `TextInputClientTarget` | Private, with `@internal` factories; hosts receive instances from the keyboard |
| — | `KeyboardTextAttachment(...)` public constructor | `@internal`; obtain one from `attachTarget` |
| — | `walkLayout`, `classifyTwoFingers` exported from the public libraries | No longer exported; import from `src/` inside the package only |

## 0.5.0-dev.1

### Breaking

- `ModifierIndicatorBar`, the `LayeredKeyboard.modifierBar` slot and the
  `KeyboardModifierBarTheme` theme are removed. Active layers and latched
  modifiers are already shown by the keys that set them — a toggled layer
  key, Shift or Caps Lock fills while it is on — so hosts that drew the bar
  to label that state can drop it. Hosts that need the state can read it
  from `LayeredKeyboardController` (`activeLayerNames`, `activeModifiers`,
  `isShifted`, `isCapsLockShown`) and draw their own.

- `KeyboardFeedback.perform` now takes one `KeyboardFeedbackEvent` instead of
  a type and an optional key, and `KeyboardHapticFeedback.hapticFor` takes the
  event too. A custom `KeyboardFeedback` migrates like this:

  ```dart
  // Before.
  class ClickFeedback implements KeyboardFeedback {
    const ClickFeedback();

    @override
    void perform(KeyboardFeedbackType type, {KeyBinding? key}) {
      const KeyboardHapticFeedback().perform(type, key: key);
      if (type == KeyboardFeedbackType.press) {
        SystemSound.play(SystemSoundType.click);
      }
    }
  }

  // After.
  class ClickFeedback implements KeyboardFeedback {
    const ClickFeedback();

    @override
    void perform(KeyboardFeedbackEvent event) {
      const KeyboardHapticFeedback().perform(event);
      if (event.type == KeyboardFeedbackType.press) {
        SystemSound.play(SystemSoundType.click);
      }
    }
  }
  ```

- `KeyboardFeedbackType.wheelDetent` is renamed `detent`, and `gesture` is
  new: a touchpad gesture ran its action, or a drag was locked. Exhaustive
  switches must handle it. `KeyboardHapticFeedback.wheelDetent` is renamed
  `detent` likewise, and `gesture` is its new medium pulse.
- The event carries more than the type and the key: `sensorId` and `sensor`
  name the sensor a moment came from, `count` says how many detents a fast
  turn passed at once (one event, not one per detent), and `isObscured` says
  whether the field hides its text. Custom feedback that counted detents now
  reads `count` instead.
- `KeyboardIcons` are now Material Symbols in the rounded style, from
  the new `material_symbols_icons` runtime dependency, instead of the
  Material Icons font glyphs declared directly. The names are unchanged;
  `Symbols` is re-exported for the outlined and sharp styles and the
  fill/weight axes. Apps no longer need `uses-material-design` for the
  built-in icons.
- `EmojiPanel`'s kaomoji are now categories: the `kaomoji:` parameter
  of `EmojiPanel` and `EmojiPanel.panels` is renamed `kaomojiCategories`
  and takes `List<EmojiCategory>` (`EmojiCatalog.defaultKaomojiCategories`,
  replacing `EmojiCatalog.defaultKaomoji`).
- `KeyboardHapticFeedback.press` defaults to the new
  `KeyboardHapticType.key`: `mediumImpact` on Android, where that is the
  keyboard tap, and `lightImpact` elsewhere. Code that named the old light
  default explicitly is unaffected.

### Added

- Typing into an unfocused field now focuses it, so the cursor shows where
  the text lands. A host that edits a plain controller passes its field's
  node as `focusNode:` to `TextInputHandler.applyEventToController` or
  `applyAndCapitalize`, or to `TextEditingControllerTarget`; edits and
  actions through the target request the node first, and a tap or repeat
  does the same in the handler. Without a node nothing changes: the edit
  still applies, as it did before. Fields under `LayeredKeyboardInput` are
  unaffected, since only the focused field's client is ever edited there.
- In a radial menu fan, the highlighted item now paints in front of
  its neighbours instead of under them when the arc is crowded, so the
  choice under the finger is never buried.
- Hold-tap keys gained `HoldTapFlavor.holdPreferred` and
  `requirePriorIdle`: a second key pressed while a hold-tap is undecided
  settles it as a hold first (the new press re-resolves by slot under
  the layer it raised), and a dual-function key pressed right after
  another key can be made to always tap, so rolling typing cannot
  strand a layer or modifier. The default flavor is unchanged.
- `KeyboardAction.oneShotModifier` arms a modifier for the next content
  key when tapped (held, it is a plain modifier), disarms on timeout,
  and latches after repeated rapid taps until tapped off.
- `KeyboardAction.delay` waits between macro steps on the
  emulated-device path; text macros ignore it and stay atomic.
- `KeyboardAction.multiTap` types the next of its characters on each press of
  the same key, cycling within `InputComposer.multiTapTimeout` (one second by
  default, also on `TextInputHandler`). A letter settles when the timeout
  passes, another key is pressed, `arrowRight` is pressed, the text or cursor
  changes from outside, another field gets focus, or the composer resets.
  ArrowRight and Backspace act on the pending letter itself. Output to a host
  types the key's last character, since a host cannot take a letter back.
- `KeypadTextKeymap` is a 12-key keypad that types words: letter keys cycle
  and end with their digit, which a long press types at once, with `digits`
  and `symbols` layers behind the `123` and `*` keys.
- `PhoneKeymap` is Gboard's dial pad: a digits layer and a symbols
  layer behind `*#`, left again with `123`. Pause types a comma and
  Wait a semicolon, `*` and `#` are plain keys on the symbols layer,
  and `.` is plain on both. Every key is a square with a small corner
  radius, and Enter takes the theme's primary colour. On a digit key
  the big digit stands on the
  left and its letters on the right, drawn by a label builder (the
  `+` beside `0` is also its held alternate); `PhoneKeymap.k2` to
  `k9` are no longer const, as each carries its builder.
- `DateTimeKeymap` matches Gboard's date pad: the `/` key types a
  slash on tap and a colon when held, a hold-tap rather than an
  alternate, with both glyphs on its face; `.` offers AM and PM on
  long press with no hint shown, as `-` does for `.` and `,`; every
  key is a square with a small corner radius and Enter takes the
  primary colour, as on the phone pad.
- The numeric pads (`NumericKeymap` in its general, decimal and
  signed forms) are squares with a small corner radius and a
  primary-coloured Enter, and the decimal separators sit in the
  digit tone. Phone, date and time, decimal and signed are variants
  of one shared dial-pad layout. No built-in number pad
  — phone, date and time, numeric, digit pad or calculator — shows
  a press-preview popup on its keys any more; long-press choice
  popups are unchanged.
- `KeyboardFeedback.all` runs several feedbacks in order; one that throws does
  not stop the others and is reported through `FlutterError.reportError`.
- `SystemSoundFeedback` plays the system's click on a press and on a repeat,
  and with `playsDetents` a tick on a detent.
- `KeyboardFeedbackSettings` holds switches for haptics, sounds and sensor
  feedback, turns them into feedback with `toFeedback`, and goes to JSON and
  back with `toJson` and `fromJson`. With sensor feedback off, events from a
  sensor are dropped.
- `KeyboardDataStore` is the one place small lists are kept between runs: the
  app implements `read`, `write` and `delete`, for example on
  shared_preferences, and `InMemoryKeyboardDataStore` keeps them for the
  current run only. `EmojiPanelController` takes a `store`, loads the recent
  emoji once as characters under `EmojiPanelController.storeKey`, and saves
  them after every change — one write at a time, the latest winning, a
  throwing store reported once through `FlutterError` without breaking the
  panel. Its `ready` completes when loading ended, also after an error.
  Emoji recorded while loading stay first and the loaded ones follow;
  characters the built-in catalog does not know are dropped on load.
  `initialRecents` and `onRecentsChanged` keep working.
- The companion package `flutter_layered_keyboard_haptics` (in `packages/`,
  published separately) adds `KeyboardVibrationFeedback`: motor pulses on
  Android and iOS that follow the phone's touch vibration, always vibrate
  where the phone allows it, or never play, at a strength from 0 to 1.
  `VibrationCapabilities.load()` reports what the phone can do.
- `KeyboardAction.cut`, `copy` and `paste` work in `LayeredKeyboardInput`
  fields and through `TextInputHandler` for every `TextTarget`. Cut and copy
  need a selection and never work in an obscured field; paste goes through
  the field's formatters, and lands only if the same field is still attached
  when the clipboard read finishes. In device output they are the Ctrl+X,
  Ctrl+C and Ctrl+V chords. A pending multi-tap letter settles before any of
  the three. Without a clipboard controller they still use the system
  clipboard, which is read only to paste, never on its own.
- `ClipboardPanelController` keeps what the keyboard cuts or copies: newest
  first, pinned first, saved to a `KeyboardDataStore` as one JSON string per
  entry under `ClipboardPanelController.storeKey`. Copying the same text
  again moves it to the top and keeps its pin. Unpinned entries expire after
  `maxAge` and are capped at `maxEntries`, pinned entries are neither;
  texts over 10 000 characters are not kept. Nothing is kept while private,
  and the panel says so. `ClipboardPanel.panels` registers the panel, which
  is not built in by default: cards insert on a tap and stay open, pin and
  delete are semantics actions on a card, and "Add" opens a panel above
  the keys to type a preset, saved pinned.
- The clipboard panel can be turned off and can select several entries at
  once. `ClipboardPanelController.isEnabled` is the switch, saved under
  `ClipboardPanelController.enabledStoreKey`: while off nothing is kept,
  `entries` is empty, unpinned entries are dropped at once and pinned
  ones return when it is on again, and cut, copy and paste through the
  system clipboard still work. `removeAll`, `pinAll` and `unpinAll` act on
  a list at once, saving and notifying once each. In the panel, a long
  press starts selecting, back leaves selecting before closing the panel,
  and the header's back button is `KeyboardPanelHeader.backIcon`. Cards
  now take the height of their text, up to five lines, in two columns.
- The clipboard panel now follows Gboard's look: pinned and recent
  entries under section headers, a circle on each card while selecting
  (filled with a check on the selected ones), a toggle icon for the
  switch, filled header buttons, and roomier cards.
- `TextEditingPanel` moves the cursor and selects text, like Gboard's:
  tall side keys, line keys, a Select toggle that extends the
  selection with the arrows, select all, copy, paste, line start and
  end, and delete-word, registered with `TextEditingPanel.panels()`.
- `MenuPanel` lists Emoji, Text editing, Clipboard, Undo, Redo and the
  Private mode switch, with One-handed, Resize, Floating, Theme and
  Font shown disabled until they exist, after everything that works.
  Its items are paged sideways like Gboard's, with dots under the
  pages that widen smoothly while a page turns. A panel opened from
  the menu takes the menu's place: closing it returns to the keyboard,
  not to the menu, while a panel's own panels still stack over it
  (emoji search over emoji).
- The emoji panel's bottom bar hides on scroll down again on devices
  that report accessible navigation with no screen reader navigating
  (a known Android quirk), and its kaomoji mode is now a categorized
  vertical list with text tabs and no search bar, like Gboard's.
- `KeyboardToolbar` gained `leadingItems` and `trailingItems`: buttons
  at the far edges, before the tabs and after the items. While
  suggestions show, they take the whole bar as a nested strip with a
  back button (dismissing the current word until it changes) and every
  candidate scrolls sideways, with no centre pill by default; with no
  tabs the toolbar's buttons, ends included, spread evenly across the
  width.
- Private mode: `LayeredKeyboardController.isPrivateModeOn` is the user's
  switch, and `isPrivate` is that switch or the focused field's wish. A field
  wishes it through `LayeredKeyboardInputOptions.isPrivate`, by hiding its
  text, or by forbidding learning; a password field whose text the user shows
  stays private. While private, suggestions still appear but picking one
  never calls `SuggestionProvider.learn`, and the emoji panels insert without
  recording a recent or writing to a `KeyboardDataStore` — recents and data
  from before stay. `KeyboardToolbarItem.privateMode` is the switch as a
  toolbar item, selected while private and disabled when the field asked for
  it. The package does not save the switch; an app that wants it kept saves
  `isPrivateModeOn` itself.

## 0.4.0-dev.3

### Fixed

- Picking a suggestion gives feedback like a key.
- Touchpad gestures that run an action give feedback, and so do scrolling
  sideways and locking or releasing a drag.
- A trigger, knob or slider reports its end once, until it has clearly left it,
  instead of buzzing under a trembling finger.
- The default haptics leave out detents that follow within 30 ms, which a motor
  blurred into one buzz on a fast turn. Your own `KeyboardFeedback` still hears
  every detent.

## 0.4.0-dev.2

### Fixed

- A quick push on a pointing stick that presses arrows no longer waits for the
  slowest repeat. The wait for the next arrow follows the finger as it moves,
  instead of staying at what it was when the finger left the middle. A flick
  that ends before any move is reported presses its arrow too.

### Added

- Emoji and kaomoji answer a press like a key, in the picker and in the search,
  and highlight under a mouse.

## 0.4.0-dev.1

### Breaking

- `KeyboardFeedback.perform` and `KeyboardHapticFeedback.hapticFor` take the
  key as a named argument: `perform(type, {KeyBinding? key})` and
  `hapticFor(type, {KeyBinding? key})`. The key is null for an interaction with
  no key, such as the new `KeyboardFeedbackType.wheelDetent`. Implementations
  and callers must update.
- `KeyboardFeedbackType` has a new value, `limit`. Exhaustive switches over it
  must handle it.

- `LayeredKeyboard.bodyUnits` is now the least height of the key area instead of
  its exact one. A layout with more units no longer gets shorter keys: the
  keyboard grows for it. Use `height` for an exact size.

### Added

- **Emulated devices.** `EmulatedDevices` models a keyboard, mouse, gamepad and
  multi-touch touchpad as real hardware, fed by attached
  `EmulatedInputSource`s with per-source press reference counting and analog
  axis ownership, so detaching one source leaves the others untouched.
  Snapshots are `ValueListenable`s and edges arrive synchronously and in order
  through `addEventListener`. `releaseAll` never leaves anything held, and runs
  when the app pauses. `ConsumerKeys` and `SystemKeys` carry the real HID
  usages, and `emulatedKeyLabel` labels them without `debugName`. A
  monotonic `EmulationClock` and an injectable `EmulationScheduler` keep time
  deterministic, with `FakeEmulationScheduler` for tests, and `RumbleFeedback`
  takes gamepad rumble.
- **Device keys.** `LayeredKeyboardController` drives `EmulatedDevices`
  directly: pass `devices` and optionally `output` (`KeyboardOutput.textInput`,
  `.emulatedDevices` or `.both`). New `KeyboardAction`s press real inputs:
  `key`, `keyChord`, `mouseButton`, `gamepadButton`, `gamepadDPad` and
  `touchpadClick`. A fixed table maps enter, backspace, tab, space, the arrows,
  home, end, page up and down, Caps Lock, Shift and modifiers to device keys,
  and select all, undo and redo to Ctrl chords (assuming a Windows or Linux
  host). Device keys press on pointer down and release on pointer up, with no
  drag-off cancel, repeat, long press or press preview; each press records what
  it sent so the release is exact across layer, Shift and output changes.
  Hold-tap, macros, chords and semantics taps hold for `minimumTapDuration`.
  Host Caps Lock LEDs drive the indicators through `isCapsLockShown`, and the
  keyboard releases everything held when the app goes inactive, hidden or
  paused.
- **Sensors and their layers.** `RegionSlot` places a non-key touch area in a
  layout, with an optional shape. As with the encoders of ZMK,
  `KeyboardKeymap.sensors` says what is installed there, and each layer's
  `KeyboardLayer.sensorBindings` what it does: a `StepBinding`,
  `DirectionBinding`, `MotionBinding`, `TouchpadBinding` or
  `RadialMenuBinding`. A layer that leaves a sensor out keeps what the layer
  below binds, for a touchpad and for directions one gesture or direction at a
  time, and `SensorBinding.none()` switches a sensor off. Each detent and
  gesture follows the layers at that moment, also during a touch, while a held
  direction, stick, trigger, value or menu ends with what it began with.
  A sensor's press is a key of its own: `pressKey` names an id that layers bind
  like any key, so it can tap, hold, chord or switch layers, and an encoder can
  turn while it is held down. A keymap rejects a binding that its sensor cannot
  do, and a controller one whose device is missing.
  A pointer that lands on a region never types a key, a region takes no focus,
  and a region cannot sit inside a scroll strip. `KeyboardRegionTheme` styles
  the controls, and screen readers can use them.
- **Drawn controls.** Sensors draw controls that follow the finger: a stick cap
  in a well, a one-piece D-pad cross (a disc with eight directions) that tips
  and lights up, triggers with a sliding grip, a ridged wheel that turns without
  jumps, a touchpad that lights around each finger and marks its edge and click
  zones, and a pointing stick that leans. The radial menu fans open and its
  highlighted item grows. All of it respects reduced motion.
  `KeyboardRegionTheme` has `accentColor`, `onAccentColor`, `controlColor`,
  `trackColor` and `markColor`, and a `label` on a sensor or its binding is
  drawn on it. Directions, presses and touchpad taps give feedback, and
  the new `KeyboardFeedbackType.limit` marks the end of a stick's or trigger's
  travel.
- **Joystick, D-pad, trigger and wheel.** `JoystickSensor` shapes its vector
  with `StickResponse` and drives a gamepad stick, auxiliary axes, the mouse
  pointer, the wheel or directions, with a floating origin and a non-centering
  mode. `DPadSensor` resolves 4 or 8 sectors. A `DirectionBinding` runs any
  action per direction, with `.arrows()`, `.wasd()` and `.hat()`, and holds two
  of them on a diagonal or runs the diagonal's own action. `TriggerSensor`
  turns travel or pressure into a trigger or axis value and presses its key
  past a threshold, with hysteresis, and `WheelSensor` turns travel into wheel
  detents that scroll, pan or run an action.
- **Touchpad.** `TouchpadSensor` moves the pointer, taps left, right and middle
  with one, two and three fingers, scrolls with two fingers with an axis lock,
  natural scrolling and optional coasting, and supports edge scrolling,
  tap-and-drag with drag lock, dragging with three fingers and a clickpad soft
  zone for right clicks. `TouchpadBinding` sets what each gesture does: swipes
  with two, three and four fingers, a swipe in from the right edge, a pinch, a
  turn and a double tap of two fingers, and a pinch, spread and tap of four. It
  has `.windows`, `.macos` and `.gnome` presets, and a pinch zooms with Ctrl and
  the wheel by default. With `TouchpadMotion.multiTouch` the pad feeds the
  emulated touchpad's digitizer instead. `EmulatedMouseConfig.countsPerPixel`
  applies to mouse motion.
- **Rotary encoder, knob and slider.** `RotaryEncoderSensor` is an endless knob
  that clicks in detents and can be pressed. `KnobSensor` and `SliderSensor` are
  a rotary and a linear potentiometer with a value from 0 to 1, smooth or in
  `steps`, and one value for each thing they do on some layer. They drive the
  wheel, an auxiliary axis or actions.
- **Sensor events.** `LayeredKeyboardController.addSensorEventListener` reports
  the steps of wheels and encoders as `SensorStepEvent`s, the values of knobs
  and sliders as `SensorValueEvent`s, and each touchpad gesture with its scale,
  rotation and travel as a `TouchpadGestureEvent`. `sensorValue` and
  `setSensorValue` read and set a value, and `sensorBinding` tells what a sensor
  does now.
- **Pointing stick.** `PointingStickSensor` moves the emulated mouse with a
  TrackPoint-like `PointingStickCurve` (with `.standard`, `.precise` and `.fast`
  presets), optional negative inertia and middle-button scrolling. With
  `MiddleButtonScrolling.onDevice` the middle button is intercepted: stick
  motion becomes wheel and pan detents while it is held, and a release without
  motion sends a middle click. `.byHost` leaves the button to the host. It can
  also scroll all the time or run 4 or 8 directions, held or pulsed faster the
  further it leans.
- **Regions as keys.** `RowRegion` puts a region in a row like a key, and
  `RegionSlot.isKeySized` does so in any layout: it gets the size, corners and
  shadow of the keys around it. `UsEnKeymap.withPointingStickKey` uses it for a
  pointing stick between G and H.
- **Regions between keys.** `FloatingRegion` puts a round region on the edge or
  corner that keys share, in any layout, through
  `KeyboardLayout.floatingRegions` or `KeyboardLayer.rows`, and
  `KeyboardKeymap.withFloatingRegion` adds one to a finished keymap. No key
  moves: the keycaps around it are cut, and `KeyGeometry.cutouts` tells custom
  key surfaces where. A hint whose corner is
  cut moves to the other one. `UsEnKeymap.withPointingStick` uses it for a
  ThinkPad-style stick between G, H, V and B, or between F, G, C and V with
  `PointingStickPlacement.fgcv`, or on the edge of G and V with
  `PointingStickPlacement.gv`, in a configurable size.
- **Radial menu.** `RadialMenuSensor` opens an arc of `RadialMenuItem`s
  on a flick, drag or hold, and lifting on the highlighted item runs its action
  through the controller like a key tap, so character, layer, panel and custom
  actions need no host code. The arc spans a configurable angle, flips and
  clamps to stay on screen, and highlights by angle once the finger is past a
  dead zone. The keys dim while it is open and the dim is released when the
  region is removed or the keyboard is disposed. It respects reduced motion and
  text scaling, and every item is a screen-reader custom action. Its button fits
  between keys and in a key's place, with an `icon` or a `label` on the sensor or
  on a layer's binding.
- **Suggestion strip.** A provider interface, `SuggestionProvider`, supplies
  candidates for the word being typed, as a `SuggestionQuery` with the word,
  the text before the cursor and the locale, and learns the words the user
  picks. `LayeredKeyboard.suggestionProvider` and
  `LayeredKeyboard.suggestionTarget`, or
  `LayeredKeyboardInput.suggestionProvider` for the app-wide keyboard, show a
  `SuggestionStrip` in the toolbar slot while suggestions exist; picking one
  replaces the word through the `TextTarget` and adds a space. Superseded
  queries are cancelled and stale results dropped, and provider errors never
  break typing. Nothing is queried, shown or learned for obscured fields, when
  the field forbids learning, or for email, URL, number, phone, date and
  password input. `KeyboardSuggestionTheme` styles the strip.
- **Panels.** The host for emoji, GIF, symbol and other non-layer widgets.
  `LayeredKeyboard.panels` declares them by id and the controller keeps the
  open stack: `openPanel`, `closePanel` pops one and `closeAllPanels` clears it,
  with `panelStack` and `topPanelId` to read it. Keys and toolbar items use
  `KeyboardAction.openPanel(id)` and `KeyboardAction.closePanel()`. A panel
  takes the key area below the toolbar and the keyboard keeps its height; it
  may keep the toolbar (`KeyboardPanel.keepsToolbar`) or share the area with a
  key layer (`KeyboardPanel.keyLayerName`). `KeyboardPanelContext` redirects
  key events to a panel's own `TextTarget`, such as a search box, while the
  focused field keeps focus, and back closes the top panel before the keyboard.
  Assigning another keymap closes every panel.
- **Emoji panel.** `EmojiPanel.panels()` returns a ready-made emoji picker and
  its search panel for `LayeredKeyboard.panels`. The picker has category tabs,
  recent emoji, emoticons and a search button that shrinks as the tabs scroll.
  `EmojiPanelController` shares and reports the recent emoji, so an app can
  store them. `KeyboardPanel.headerHeight` gives a panel a fixed height above a
  key layer of full height. Every `LayeredKeyboard` has the emoji panels built in,
  and `UsEnKeymap` has a key for them beside the spacebar.
  `UsEnKeymap.withoutEmojiKey` and `rowsWithoutEmojiKey` leave it out.
- **Layer key shape.** `KeyboardTheme.layerKeyBorderRadius` shapes the layer
  keys. The Gboard and Material themes draw `?123` and `ABC` as pills.
- **Automatic Shift.** `setShift(value, isAutomatic: true)` and
  `isShiftAutomatic` tell auto-capitalization from a Shift the user pressed.
- **Characters on the host.** `EmulatedKeyboardConfig.hostLayout` takes a
  `HostKeyboardLayout`, with `HostKeyboardLayout.us` built in, and lets
  `character` keys and text macros type on the emulated keyboard as the key
  strokes that make each character, with Shift where one needs it. Text without
  a layout, or with a character the layout cannot type, is dropped with a debug
  warning; a macro goes whole or not at all. A character key keeps the press
  preview, alternates and slide of a text key and types on its lift, and a
  Shift tap latches so the next character is a capital. Caps Lock stays the
  host's, and with `KeyboardOutput.both` a double tap or a long press of Shift
  locks the host too. Implement `HostKeyboardLayout` for another layout.

### Changed

- Device taps that come in the same moment, such as the detents of a fast wheel,
  are sent one after the other. They used to merge into a single key press.
- **Device-only output no longer types in the field.** A `LayeredKeyboardInput`
  whose controller is in `KeyboardOutput.emulatedDevices` leaves its text field
  alone, since the keys are another computer's. `both` still types in the
  field, and a panel still types into its own search box.
- **Default theme on Android.** `KeyboardThemes.forPlatform`, which an unset
  `LayeredKeyboard.theme` uses, returns the Gboard themes on Android instead of
  the Material ones. Set `KeyboardThemes.materialLight` or `materialDark` to
  keep them.
- **Key spacing.** The Gboard, Material and palette themes use Gboard's gap,
  1.1% of the width, and a smaller corner radius. In every theme the margin
  beside the outer keys is now one key gap instead of one and a half, so the
  keys are slightly wider.
- **One style for the toolbar and panels.** The toolbar, the suggestion strip
  and the headers of panels have their buttons in one place, with the same gap
  above and below. The toolbar is now 44 tall (`KeyboardToolbar.defaultHeight`),
  from 40. Icon buttons are round,
  labels are pills, and the outer ones line up with the outer keys. An ordinary
  button has a fill only while pressed, hovered or selected.
  `KeyboardToolbarItem.isProminent` gives the main action, such as voice input,
  a fill at rest and the accent color while selected. `KeyboardPanelHeader` and
  `KeyboardBarButton` bring the same back button and buttons to your own panels.
- **Growing for more rows.** When a layer or keymap with more or fewer rows
  comes up, the keyboard eases to its height. Keys keep their size and the lower
  rows their place, while the toolbar rises and uncovers the new rows.
- **Hint alignment.** `KeyHintAlignment` puts a hint at the top left, center or
  right, for all keys with `KeyboardTheme.hintAlignment` or for one with
  `KeyBinding.hintAlignment`. A hint that a floating region would cut moves by
  itself, to the center when both corners are taken.
- **Emoji bottom bar.** The bar with the emoji and kaomoji tabs slides away while
  the grid scrolls down and returns on the way up, at the top and when the
  category or tab changes. It stays for screen readers.
- **Footer.** `LayeredKeyboard.footer` is a strip below the keys, and
  `KeyboardFooter.forPlatform` fills it as phones do: close on the left and
  change keyboard on the right on Android, the other way round on iOS, and
  nothing on desktops. The buttons sit beside the home indicator and stay while
  a panel is open. `LayeredKeyboardInput` shows it by default, so its
  device-keyboard button moves there from the toolbar on phones.
- **Layers without hints.** `KeyboardLayer.showKeyHints` hides the hints of a
  layer and turns off sliding down on its keys, while a long press still opens
  their alternates. The symbol and number layers of `UsEnKeymap` use it. Their
  key to the number pad is now as wide as a letter, with the digits in two rows;
  a label can have line breaks.
- **Key motion.** Keys sink when pressed and spring back, also after the
  shortest tap. Sliding down on a key draws its first alternate from the corner
  to the middle as far as the finger has moved, while the label drops and fades,
  and the press preview rolls to it. `enableKeyPressAnimation` is now on by
  default, and `LayeredKeyboardHost` has it too. A key that takes the place of
  another, as when the focus moves to a password field, has its own color at
  once, as a fade looked like a press.
- **Panel transitions.** Opening, changing and closing a panel is animated, and
  the keyboard eases to a panel of another height with its bottom edge fixed.
  A panel without `keepsToolbar` takes the toolbar's room also in a keyboard
  sized to its content, so the keyboard keeps its height.
- **Popups.** The alternates popup grows out of the press preview, and its
  options grow and shrink as the highlight moves. A highlighted option holds
  until the finger is clearly on another one. One option sits in a true circle,
  and frosted popups no longer have a light outline.
- **Touches beside an indented row.** A touch in the half-key room beside `A`
  or `L` types that key. Wider gaps stay empty, and
  `KeyShapeHitPolicy.none` turns it off.
- **Shifted symbols.** With Shift, keys that have no capital type their first
  alternate, such as `!` on the password keymap's `1`, and the key itself moves
  to the long-press choices. Auto-capitalization no longer triggers a
  `shiftedAction`, so a sentence can start with a digit or a period.
- **Built-in keymaps.** `UsEnKeymap` follows Gboard's hints, symbol pages and
  number pad, whose operators scroll. The phone, date and time, decimal and
  signed pads share a 4 by 4 grid with Space, Backspace and Enter in the same
  places where they fit. The date and time pad can type a space, and long
  pressing `:` offers AM and PM. The signed pad no longer types a literal `±`.
  `EmailKeymap` and `UrlKeymap` replace the comma only on the letters layer,
  and offer more domain endings. `NavigationKeymap` has three rows, with the
  arrows in an inverted T.

## 0.3.0-dev.1

### Added

- `CanvasNode`: free placement on a canvas of units. `PlacedChild` puts any
  node at x, y, width and height, for gamepad-style layouts and anything else
  that does not sit on a grid. The canvas fills its slot, keeping its aspect
  ratio and centring by default (`CanvasFit.contain`) or stretching
  (`CanvasFit.stretch`). Children may overlap and stack in list order while
  focus and semantics follow reading order. `KeyGeometry.paintOrder` and
  `ScrollStripGeometry.paintOrder` record the stacking.
- Split keys in rows. `RowSplit.vertical` stacks keys in one cell and
  `RowSplit.horizontal` places them side by side, with `units` setting the cell
  width. Each part gets its own slot id, `auto:<row>:<column>:<part>`, so
  transparent keys fall through by part and the ids of the other keys do not
  move.
- Vertical alternates popups. `AlternatePopupOrientation.vertical` stacks the
  long-press choices in one column that opens above the key, or below it at the
  top edge. Set it with `LayeredKeyboard.alternatePopupOrientation` or per key
  with `KeyBinding.alternatePopupOrientation`.
- Slide down for the first alternate. On a key with alternates, sliding down
  previews the first alternate on the key and in the press preview; lifting
  types it and sliding back up cancels. It is on by default, so keys with
  alternates in existing keymaps gain it; `LayeredKeyboard.enableAlternateSlide`
  turns it off.
- Shaped keys. `KeySlot` takes an optional `shape` (`KeyShape.ellipse`,
  `stadium`, `roundedRectangle` or `custom`), which is painted, hit tested and
  anchors the popups. A plain rectangle keeps its whole cell tappable; for other
  shapes `LayeredKeyboard.shapeHitPolicy` decides whether a touch outside the
  outline goes to the nearest key (the default) or does nothing. Shapes are set
  through the layout tree. `KeyGeometry.shape` is now a `KeyShape?` instead of
  an unused `Path?`.
- `ScrollNode`: a strip of keys in a layout tree that scrolls inside its own
  slot, on either axis, anywhere in the tree. `visibleUnits` sets the scale of
  the axis, so a horizontal strip of ten units matches a plain ten-key row and a
  vertical one scales to the height it gets. Its keys keep normal key ids, its
  position is kept by strip id across rebuilds and layer switches, and
  `snapToPages` settles a drag on whole pages. A drag along the strip scrolls it
  and releases only that finger's press; taps, long presses, key repeat, other
  fingers and focus navigation keep working. `KeyboardLayer.rows` has no strip
  item; write the layout tree for one.

## 0.2.0-dev.1

This release moves keys onto a layout tree and adds a text pipeline between the
keyboard and the field. Upgrading from 0.1.0-dev.1? Start with the breaking
changes.

### Breaking changes

**`LayeredKeyboardKey.theme` is scaled by the keyboard.** A per-key theme now has its spacing and elevation scaled by the scope's scale factor, exactly like `KeyBinding.themeOverride`, instead of being used as given. A host that pre-scaled it would scale it twice: pass the theme as written at scale 1. The scope's own theme is left as is, since it already carries the scale. `KeyBinding.themeOverride` still wins when both are set.

**`KeyDefinition` is now `KeyBinding`, and key size moved to the layout.**
`KeyBinding` has no `flex`, no `spacer` constructor, and there is no
`SpacerAction` or `KeyRole.spacer`. A plain `KeyBinding` is one unit wide;
`RowSpan(binding, units)` sets another width and `RowGap(flex: units)` leaves
space.

Before:

```dart
KeyboardLayer(
  name: 'letters',
  rows: [
    [
      KeyDefinition(action: KeyboardAction.character('q'), label: 'q'),
      KeyDefinition.spacer(flex: 0.5),
      KeyDefinition.space(flex: 3),
    ],
  ],
)
```

After:

```dart
KeyboardLayer.rows('letters', [
  [
    KeyBinding.char('q'),
    const RowGap(flex: 0.5),
    RowSpan(const KeyBinding.space(), 3),
  ],
])
```

The named function keys no longer carry a default width: give `shift`,
`backspace` and `enter` 1.5 units and `space` 5 where the old rows assumed it.

**`KeyboardLayer` holds `bindings` on a `layoutId`, and `KeyboardKeymap` holds
the layouts.** `KeyboardLayer.rows` builds both from rows. A keymap written by
hand passes its layouts:

```dart
final keymap = KeyboardKeymap(
  name: 'grid',
  defaultLayerName: 'default',
  layouts: {'grid': gridLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'grid',
      bindings: {KeyId('a'): KeyBinding.char('a')},
    ),
  },
);
```

Rows are built at run time, so `KeyboardLayer.rows` cannot be `const`, and
built-in keymaps such as `UsEnKeymap.defaultKeymap` are `final`, not `const`.
Remove `const` from expressions that use them. The layout a rows layer builds
stays internal: `KeyboardLayer` takes only `layoutId` and `bindings`, and
`KeyboardKeymap` collects the built layout.

**Transparent keys fall through by id.** A transparent key finds the key at
the same slot id in the layer below, or the key named by its `KeyBinding.id`
when it has one. Rows name their slots by position (`auto:<row>:<column>`), so
a rows-built keymap behaves as before. In a hand-written layout the slots are
the layout's key ids, so the same slot id is found wherever the layers put it,
and shared ids carry across layers with different layouts. A transparent key
that finds nothing becomes a no-op.

**`LayeredKeyboard.rowCount` is now `bodyUnits`, a `double`.** `KeyboardKeymap`
has `bodyUnits` too: the height of its tallest layout. `LayeredKeyboardInput`
sizes its keyboard to it, so switching layers never resizes. `LayeredKeyboard`
still pins the height only when you pass it.

**`KeyboardKeymap.mapKeys` and `KeyboardLayer.mapKeys` are now `mapBindings`.**
`KeyboardKeymap.mapBindings` gets the layer name, slot id and binding;
`KeyboardLayer.mapBindings` gets the slot id and binding.
`KeyboardLayer.withRow` is gone.

**Number and phone layouts changed.** Number and phone fields get the new
built-in layouts instead of the old numeric keymap. Use `resolveKeymap` or
`LayeredKeyboardInputOptions` to keep the old one.

**`TextInputType.none` fields show no keyboard.** To drive `LayeredKeyboard`
directly, use a field with that type as before; to show the app keyboard on such
a field, supply a keymap in `LayeredKeyboardInputOptions`.

### Features

- `TextTarget`, the text side of an editor, with `TextTargetHints` for its
  input type, obscurity, learning and autocorrect flags. `TextEditingControllerTarget`
  edits a plain `TextEditingController`; `TextInputClientTarget` edits the
  focused field of `LayeredKeyboardInput` through its `TextInputClient`, so the
  field's formatters and callbacks run. The input's handle exposes the focused
  target with `textTarget`, a `ValueListenable<TextTarget?>` that follows
  focus; `LayeredKeyboardInput.maybeOf(context)?.textTarget` reads it, and
  `maybeOf` is null when there is no input above the context. The package owns
  the focused-field target, so hosts get it from there instead of constructing
  it. Learning is reported as allowed only when the field is not obscured and
  the platform may personalize the IME.
- Text edits adjust the composing range instead of always clearing it: they
  shift it, or clear it only when the edit overlaps it. Ranges are UTF-16
  offsets, and text-counting operations such as `deleteSurrounding` count
  grapheme clusters.
- `InputComposer`, the pipeline between a keyboard and a `TextTarget`. It
  expands macros, keeps composing words together, turns a double space into a
  period and hints when Shift should be on. `TextInputHandler` and
  `LayeredKeyboardInput` run the same pipeline, and text edits from one key
  reach the field as one batched update, so formatters and callbacks run once.
  `dispose()` stops its listener on the target; switching target does that on
  its own.
- `WordComposer`, a pluggable word stage for `InputComposer` and
  `TextInputHandler` (`wordComposer:`). The pipeline only calls it for fields
  that allow word work and resets it when a word ends, so a host can add a
  dictionary, an input method or an autocorrect policy.
- The double-space period is suppressed in obscured fields, fields with
  autocorrect off and non-prose input types such as email or number.
- Built-in layouts chosen from the field type: US English letters, email, URL,
  password, phone, numeric, date/time and a compact digit pad.
  `DefaultKeymapResolver` exposes one replaceable slot per layout.
- `KeyId` names a logical key across layers. Rows may repeat an id, such as
  Shift on each side; the first real key in reading order wins.
- The layout tree is public: `LayoutNode`, `RowNode`, `ColumnNode`, `GridNode`,
  `GridCell`, `LayoutChild`, `KeySlot`, `Gap`, `KeyboardLayout` and
  `KeyGeometry` are exported. The key area is laid out from it with
  `CustomMultiChildLayout`, placing each key by its resolved geometry.
- Touch ownership moved to the keyboard: a pointer stays bound to the key it
  pressed, across layer, keymap and layout changes, and gets exactly one
  release. A relayout under a held finger no longer cancels the press, and a
  key that disappears while held is released when the finger lifts, so a held
  modifier stays held until then. A drag that takes over the pointer as a
  scroll releases its press at once instead, so the key and a held layer do not
  wait for the lift.
- `LayeredKeyboardController.pressedKeys` is a read-only
  `ValueListenable<Set<KeyBinding>>` of the keys that are down. It follows
  touches, focus activation, semantics and direct calls, and standalone
  `LayeredKeyboardKey`s under `LayeredKeyboardHost` share it with the keyboard.
- Pinned rows: `KeyboardLayer.rows(..., pinnedRowCount: n)`, or
  `pinnedRoot` on a `KeyboardLayout`, keeps rows fixed below a key grid that
  scrolls when the keyboard is too short. Pinned rows share the controller,
  theme scaling, feedback, focus navigation, press previews and alternates
  popups with the grid; a drag that scrolls types nothing, while taps, long
  presses, key repeat and the spacebar trackpad still work. A held key in the
  grid keeps working when the layer gains or loses pinned rows, or the grid
  starts or stops scrolling. A key that moves between the grid and the pinned
  rows stops repeating and does not tap, and is released when the finger lifts.
- Enter keys follow all `TextInputAction` values, and a custom `actionLabel` is
  shown as text.

### Fixes

- A select key (Enter, Space or Select) pressed with focus navigation taps and
  releases the key it was pressed on. Moving focus or unfocusing before the key
  is lifted no longer types the newly focused key or leaves the old one pressed;
  a key whose widget is removed or replaced is released without a tap.
- Scrolling inside the keyboard no longer reaches a host scroll view, so it
  cannot dismiss the text field or trigger other host scroll behaviour.
- Showing a password no longer changes the keymap, layer or keyboard height.
- Switching back from the device keyboard waits for its viewport inset to
  clear, so the app keyboard is laid out against the restored viewport instead
  of the shrunken one.
- On web, the browser's visual viewport is reset when the app keyboard takes
  over, so a mobile browser's focus scroll cannot leave the keyboard near the
  top of the screen.

## 0.1.0-dev.1

First pre-release. The API may still change.

- `LayeredKeyboardInput` replaces the device keyboard for the app's text
  fields, with per-field options and a switch back to the device keyboard.
- `LayeredKeyboard` and `LayeredKeyboardController` with ZMK-style layers:
  `&to`, `&mo`, `&tog`, `&sl`, `&trans`, `&none`, hold-tap, macros and
  conditional layers.
- Press previews, long-press alternates, key repeat, word delete by swiping on
  Backspace and cursor control on the spacebar.
- `TextInputHandler` with auto-capitalization, double-space period and undo.
- Built-in themes, `KeyboardTheme.fromSeed` and `KeyboardTheme.fromPalette`.
- `KeyboardToolbar` with layout tabs and buttons, and `ModifierIndicatorBar`.
- Custom key widgets, captions, `keyBuilder` and `LayeredKeyboardHost` for your
  own layouts.
- `KeyboardFeedback` for haptics and sound.
- Screen reader labels and D-pad focus navigation.
- US English, programmer, numeric, calculator and navigation keymaps.
