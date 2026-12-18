# Spec & Implementation Plan: `flutter_layered_keyboard_languages` + Core `0.7.0-dev.1`

**Status:** Active plan (tracking progress phase by phase)
**Target versions:** `flutter_layered_keyboard` `0.7.0-dev.1`, `flutter_layered_keyboard_languages` `0.1.0-dev.1`
**Role split:** Orchestrator / Planner / Reviewer (`gemini-4-neon`) · Implementer (`opencode/subq-savant-1.4-free`)

---

## 0. Goals & Package Boundary

Extract all non-English language definitions (keymaps, alternates, localized `KeyboardStrings`, and script composers such as `HangulStage`) into a dedicated companion package `flutter_layered_keyboard_languages`.

| Concern | `flutter_layered_keyboard` (`0.7.0-dev.1`) | `flutter_layered_keyboard_languages` (`0.1.0-dev.1`) |
| --- | --- | --- |
| Models & seams | `KeyboardLanguage`, `KeyboardLanguageRegistry`, `KeyboardStrings` (`english` only), `InputStage`, `MultiTapStage`, `DefaultKeymapResolver`, `KeymapResolver` | Imports public `flutter_layered_keyboard.dart` only (never `src/` or `@internal`) |
| Keymap authoring | Public `LetterKeymap` & `LetterKey`, `UsEnKeymap`, field-type keymaps + `EmailKeymap.from` / `UrlKeymap.from` / `PasswordKeymap.from` | Per-language keymaps & alternates (`id`, `es`, `fr`, `de`, `pt`, `ar`, `ko`, …) |
| Localization | `KeyboardStrings.english`, `KeyboardStrings.toMap()`, app-locale-first resolution | Per-language `KeyboardStrings` |
| Script composers | `InputStage` seam (`isScriptComposition`, `finish`) | `HangulStage` (and future Phase 2 composers: `DeadKeyStage`, Telex, Kana) |
| Catalog & fallback | `KeyboardLanguage.usEnglish` (guaranteed safe fallback) | `KeyboardLanguages` (`all`, `registry`, individual tree-shakeable statics) |

---

## 1. API Specification

### 1.1 `InputStage` & Inline Attachment (`flutter_layered_keyboard`)

```dart
abstract interface class InputStage {
  /// Whether this stage performs script composition (e.g. Hangul, Telex,
  /// dead keys) rather than word-level editing/autocorrect.
  ///
  /// Script stages run whenever the language's text layout is active
  /// (including `TextInputType.name`, `streetAddress`, `webSearch`, and
  /// `autocorrect: false`), and stay off in obscured/password fields.
  bool get isScriptComposition => false;

  bool handle(LayeredKeyboardEvent event, TextTarget target);

  /// Commits any in-progress composition on [target] (e.g. clears an open
  /// composing range) before the stage is detached or swapped on a language
  /// change. Default is a no-op.
  void finish(TextTarget target) {}

  void reset();
  void dispose();
}
```

```dart
/// On KeyboardTextAttachment (returned by controller.attachTarget):
/// Finishes active composition on the current target, disposes previous
/// language stages, preserves host composer stages, and attaches the new
/// language's stages. No-op when [language] equals the active language.
void setLanguage(KeyboardLanguage? language);
```

### 1.2 Public `LetterKeymap` & Derived Field Keymaps (`flutter_layered_keyboard`)

```dart
@immutable
class LetterKey {
  const LetterKey(
    this.character, {
    this.shifted,
    this.alternates = const [],
  });

  /// Primary text inserted on tap (may be a multi-codepoint grapheme cluster,
  /// e.g. Arabic `لا` or an Indic cluster).
  final String character;

  /// Explicit text inserted when Shift is active (e.g. Turkish `i` -> `İ`,
  /// German `ß` -> `ẞ`, Korean double jamo). Null uses default uppercasing.
  final String? shifted;

  /// Long-press alternates in display order (each entry may be multi-codepoint).
  final List<String> alternates;
}

@immutable
class LetterKeymap {
  const LetterKeymap({
    required this.name,
    required this.rows,
    this.hasShiftKey = true,
    this.showDigitHints = true,
    this.comma,
    this.period,
    this.symbols,
    this.symbolsAlt,
  });

  /// Convenience constructor splitting each row string by grapheme cluster.
  factory LetterKeymap.fromStrings({
    required String name,
    required List<String> rows,
    Map<String, List<String>> alternates = const {},
    Map<String, String> shifted = const {},
    bool hasShiftKey = true,
    bool showDigitHints = true,
    KeyBinding? comma,
    KeyBinding? period,
    KeyboardLayer? symbols,
    KeyboardLayer? symbolsAlt,
  });

  final String name;
  final List<List<LetterKey>> rows; // arbitrary row count; Shift + Backspace on last letter row
  final bool hasShiftKey;
  final bool showDigitHints;
  final KeyBinding? comma;
  final KeyBinding? period;
  final KeyboardLayer? symbols;
  final KeyboardLayer? symbolsAlt;

  List<List<RowItem>> buildRows({
    bool hasEmojiKey = false,
    bool hasNumberRow = false,
  });

  Keymap build({
    bool hasEmojiKey = false,
    bool hasNumberRow = false,
  });
}
```

Derived field keymaps for Latin languages (matching comma/period slots by role/action rather than literal `,`/`.`):

```dart
abstract final class EmailKeymap {
  static Keymap from(Keymap base);
  static final Keymap standard = from(UsEnKeymap.standard);
}

abstract final class UrlKeymap {
  static Keymap from(Keymap base);
  static final Keymap standard = from(UsEnKeymap.standard);
}

abstract final class PasswordKeymap {
  static Keymap from(Keymap base);
  static final Keymap standard = from(UsEnKeymap.standard);
}
```

### 1.3 `KeyboardLanguage` & Immutable `KeyboardLanguageRegistry` (`flutter_layered_keyboard`)

```dart
@immutable
class KeyboardLanguage {
  const KeyboardLanguage({
    required this.id,
    required this.name,
    this.nativeName,
    this.locales = const [],
    this.direction = TextDirection.ltr,
    this.alphabet = '',
    this.accents = const {},
    this.letters,
    this.textKeymap,
    this.emailKeymap,
    this.urlKeymap,
    this.passwordKeymap,
    this.digitPadKeymap,
    this.numericKeymap,
    this.signedKeymap,
    this.phoneKeymap,
    this.dateTimeKeymap,
    this.strings,
    this.createInputStages = _noInputStages,
  }) : assert(
         letters == null || textKeymap == null,
         'Specify either letters or textKeymap, not both.',
       );

  /// Stable opaque identifier persisted by hosts (e.g. 'en', 'fr', 'fr-bepo').
  final String id;

  /// BCP-47 locale tags matched by [KeyboardLanguageRegistry].
  /// When empty, [id] is parsed as a language tag.
  final List<String> locales;

  /// Configurable letter layout (supports `build(hasEmojiKey:, hasNumberRow:)`).
  /// Mutually exclusive with [textKeymap].
  final LetterKeymap? letters;

  /// Escape hatch for arbitrary custom keymaps.
  /// Effective text keymap resolves as: `textKeymap ?? letters?.build()`.
  final Keymap? textKeymap;

  /// Effective letters keymap, or null if neither [textKeymap] nor [letters] is set.
  Keymap? get resolvedTextKeymap => textKeymap ?? letters?.build();

  /// Renamed from `signed` for consistency with other `*Keymap` slots.
  final Keymap? signedKeymap;

  /// Optional date/time pad override.
  final Keymap? dateTimeKeymap;

  /// Must be a top-level or static function (compared by function identity).
  final List<InputStage> Function() createInputStages;

  /// Safe universal fallback shipped in core.
  static final KeyboardLanguage usEnglish = ...;

  /// Returns a copy with specified fields replaced (uses sentinel so nullable
  /// fields can be explicitly cleared to null).
  KeyboardLanguage copyWith({...});
}
```

```dart
@immutable
class KeyboardLanguageRegistry {
  /// Creates an immutable registry. A later language replaces an earlier one
  /// with the same [KeyboardLanguage.id] in place.
  KeyboardLanguageRegistry(
    Iterable<KeyboardLanguage> languages, {
    KeyboardLanguage? fallback, // defaults to KeyboardLanguage.usEnglish
  });

  List<KeyboardLanguage> get languages;
  KeyboardLanguage get fallback;

  KeyboardLanguage? byId(String? id);

  /// Returns the best matching language for [preferred] locales in order
  /// (exact -> language+script -> language+country -> language), or null if none
  /// matches.
  KeyboardLanguage? match(List<Locale> preferred);

  /// Like [match], falling back to [fallback] (never null).
  KeyboardLanguage resolve(List<Locale> preferred);
}
```

### 1.4 `KeymapResolver`, `DefaultKeymapResolver`, and `LayeredKeyboardInput`

```dart
typedef KeymapResolver = Keymap Function(
  TextInputConfiguration configuration,
  KeyboardLanguage language,
);

@immutable
class DefaultKeymapResolver {
  const DefaultKeymapResolver({
    this.text,
    this.email,
    this.url,
    this.password,
    this.digitPad,
    this.numeric,
    this.signed,
    this.phone,
    this.dateTime,
  });

  Keymap call(TextInputConfiguration configuration, KeyboardLanguage language);
}
```

```dart
// Declarative host usage (90% case):
LayeredKeyboardInput(
  languages: KeyboardLanguages.registry,
  language: selectedLanguage, // null => follow PlatformDispatcher.locales via didChangeLocales
  // resolveKeymap defaults to DefaultKeymapResolver().call
  ...
)
```

- **Effective typing language** (resolved once per input state):
  1. Field-level `LayeredKeyboardInputOptions.language`
  2. Explicit `LayeredKeyboardInput.language`
  3. `languages.resolve(PlatformDispatcher.locales)` when `languages != null`
  4. `KeyboardLanguage.usEnglish`
- **Effective UI `KeyboardStrings`**:
  1. Explicit `strings` (field options / keyboard prop)
  2. `languages?.match([appLocale])?.strings` where `appLocale = Localizations.maybeLocaleOf(context)`
  3. Effective typing language's `strings`
  4. `KeyboardStrings.english`
- **`LayeredKeyboardInputHandle`**: exposes `ValueListenable<KeyboardLanguage> get language` so hosts and pickers can read the effective language without duplicating resolution.
- **`LayeredKeyboardInputDetails`**: exposes non-null `KeyboardLanguage language` and non-null `KeyboardStrings strings`.

### 1.5 `flutter_layered_keyboard_languages` Catalog & `LanguagePanel`

```dart
// packages/flutter_layered_keyboard_languages
abstract final class KeyboardLanguages {
  static final KeyboardLanguage english = KeyboardLanguage.usEnglish;
  static final KeyboardLanguage indonesian = indonesianLanguage;
  static final KeyboardLanguage spanish = spanishLanguage;
  static final KeyboardLanguage french = frenchLanguage;
  static final KeyboardLanguage german = germanLanguage;
  static final KeyboardLanguage portuguese = portugueseLanguage;
  static final KeyboardLanguage arabic = arabicLanguage;
  static final KeyboardLanguage korean = koreanLanguage;

  static List<KeyboardLanguage> get all => [
    english, indonesian, spanish, french, german, portuguese, arabic, korean,
  ];

  static KeyboardLanguageRegistry get registry => KeyboardLanguageRegistry(all);
}
```

```dart
// packages/flutter_layered_keyboard_panels
LanguagePanel.panels(
  registry: languages,
  selectedLanguageId: savedLanguageId, // null checks the "Follow device" row when onFollowSystem != null
  onLanguageSelected: (lang) => setState(() => savedLanguageId = lang.id),
  onFollowSystem: () => setState(() => savedLanguageId = null),
)
```

---

## 2. Phase-by-Phase Execution Plan & Exit Gates

### Phase 1: Core Composition, Stage Lifecycle & `KeyboardStrings.toMap`
- [x] Add `bool get isScriptComposition => false` and `void finish(TextTarget target) {}` to `InputStage` (implement `isScriptComposition => true` and `finish` in `HangulStage` so open composing ranges commit cleanly).
- [x] Update `InputComposer` so script composition stages run even when `allowsWordWork` is false (`TextInputType.name`, `streetAddress`, `webSearch`, `autocorrect: false`), while remaining disabled in obscured/password fields.
- [x] Update `replaceLanguageStages` to call `finish(target)` on outgoing stages before `dispose()`, preserve host stages, and treat re-selecting the same language as a no-op.
- [x] Add `KeyboardTextAttachment.setLanguage(KeyboardLanguage?)` for inline hosts.
- [x] Add `KeyboardStrings.toMap()` returning all localized string fields by key name.
- [x] **Exit Gate 1:**
  - Failing-first regression tests added & passing: Korean Hangul in `TextInputType.name` & `autocorrect: false`; Hangul disabled in obscured password fields; mid-syllable language switch closes composing range; `KeyboardTextAttachment.setLanguage` swaps stages cleanly & is a no-op for same language; `KeyboardStrings.toMap()` covers every field.
  - `cd packages/flutter_layered_keyboard && dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test test/composer/ test/input/` passes with 0 issues.

### Phase 2: Public `LetterKeymap`, Derived Field Keymaps & Immutable `KeyboardLanguageRegistry`
- [x] Promote `letter_keymap_builder.dart` to public `LetterKeymap` + `LetterKey` exported from `flutter_layered_keyboard.dart` (grapheme splitting via `characters`, `List<String>` alternates, explicit `shifted`, arbitrary row counts, `comma`/`period`/`symbols`/`symbolsAlt` overrides, `build(hasEmojiKey:, hasNumberRow:)` and `buildRows(...)`).
- [x] Add `EmailKeymap.from(Keymap)`, `UrlKeymap.from(Keymap)`, `PasswordKeymap.from(Keymap)` matching punctuation slots cleanly without relying on literal `,`/`.` characters.
- [x] Update `KeyboardLanguage`: add `LetterKeymap? letters` (assert mutually exclusive with `textKeymap`), `resolvedTextKeymap`, `locales`, rename `signed` → `signedKeymap`, add `dateTimeKeymap`, `copyWith` with nullable-clear sentinels, and `KeyboardLanguage.usEnglish` (with `letters` populated).
- [x] Make `KeyboardLanguageRegistry` `@immutable` with required `languages`, optional `fallback` (default `KeyboardLanguage.usEnglish`), replace-in-place semantics, `match(List<Locale>) → KeyboardLanguage?`, and non-null `resolve(List<Locale>) → KeyboardLanguage` (full ordered locale list, exact → language+script → language+country → language).
- [x] **Exit Gate 2:**
  - Unit tests covering `LetterKeymap` (grapheme clusters like `لا`, Turkish `i→İ`, German `ß→ẞ`, 4-row layouts, custom comma/period/symbols, `hasEmojiKey`, `hasNumberRow`), `EmailKeymap.from`/`UrlKeymap.from`/`PasswordKeymap.from`, `KeyboardLanguage.copyWith` clearing nullable fields, and `KeyboardLanguageRegistry` (`match` vs `resolve`, ordered `locales`, override-in-place, fallback).
  - `cd packages/flutter_layered_keyboard && dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test` passes.

### Phase 3: `KeymapResolver`, Single Locale Resolution & `LayeredKeyboardInput`
- [x] Change `KeymapResolver` typedef to `Keymap Function(TextInputConfiguration configuration, KeyboardLanguage language)`.
- [x] Remove `language`, `languages`, `useSystemLanguage`, `fallbackLanguageId` from `DefaultKeymapResolver`; update `call(configuration, language)` to consult slot → `language.*Keymap` / `language.resolvedTextKeymap` → built-in.
- [x] Simplify `LayeredKeyboardInput` to `languages` + `language` (remove `useSystemLanguage` and `fallbackLanguageId`).
- [x] Observe `didChangeLocales` in `LayeredKeyboardInput` state; resolve effective typing language once from `options?.language` → `widget.language` → `widget.languages?.resolve(PlatformDispatcher.locales)` → `KeyboardLanguage.usEnglish`.
- [x] Expose `ValueListenable<KeyboardLanguage> get language` on `LayeredKeyboardInputHandle` and non-null `language` + `strings` on `LayeredKeyboardInputDetails`.
- [x] Implement UI strings precedence: explicit `strings` → `registry?.match([appLocale])?.strings` → `typingLanguage.strings` → `KeyboardStrings.english`.
- [x] **Exit Gate 3:**
  - Tests covering custom `KeymapResolver` receiving active `KeyboardLanguage`, per-field `options.language` combining with custom resolver, `didChangeLocales` live update (finishing composition first), app-locale-first UI strings (including unmatched app locale falling through to typing language), and `LayeredKeyboardInputHandle.language` notifications.
  - `cd packages/flutter_layered_keyboard && dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test` passes.

### Phase 4: Create `packages/flutter_layered_keyboard_languages` & Slim Core
- [x] Create `packages/flutter_layered_keyboard_languages` (`0.1.0-dev.1`, `resolution: workspace`, depending only on `flutter` and `flutter_layered_keyboard: ^0.7.0-dev.1`):
  - One folder per language: `src/indonesian/`, `src/spanish/`, `src/french/`, `src/german/`, `src/portuguese/`, `src/arabic/`, `src/korean/` (including `HangulStage`), all using `LetterKeymap` (plus derived email/URL/password keymaps for Latin languages).
  - `src/keyboard_languages.dart` exposing `KeyboardLanguages` (`english`, `indonesian`, …, `all`, `registry`).
  - `lib/flutter_layered_keyboard_languages.dart` barrel export.
  - Internal contract test suite (`test/languages_contract_test.dart`, `test/locale_resolution_test.dart`, `test/hangul_stage_test.dart`) checking unique ids, valid locales, valid keymaps, reachable alphabet, `@ . / :` on email/URL keymaps, fresh `InputStage` per call, and `KeyboardStrings.toMap()` coverage.
- [x] Remove the 7 non-English keymaps, their private `KeyboardStrings`, `KeyboardLanguage.builtIns`, and `HangulStage` from `packages/flutter_layered_keyboard` (update core tests to use fake test languages).
- [x] Register `packages/flutter_layered_keyboard_languages` in root `pubspec.yaml`; bump core to `0.7.0-dev.1` and companion constraints to `^0.7.0-dev.1`.
- [x] **Exit Gate 4:**
  - `flutter pub get` at workspace root succeeds.
  - `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test`, `dart doc --dry-run`, `dart pub publish --dry-run` pass on both `packages/flutter_layered_keyboard` and `packages/flutter_layered_keyboard_languages`.
  - `dependency_boundary_test.dart` in core and public-imports boundary check in `_languages` pass.

### Phase 5: Companion Panels, Example App, CI & Docs
- [x] Update `LanguagePanel` in `packages/flutter_layered_keyboard_panels`: add optional `VoidCallback? onFollowSystem` (checked when `selectedLanguageId == null`), replace hardcoded `'Languages'` with `KeyboardStrings`, and add tests.
- [x] Update `example/` (`pubspec.yaml`, `main.dart`, `letters_keymap.dart`, `extensions/telex_stage.dart`): use `KeyboardLanguages.registry`, `language.letters?.build(...)`, `_attachment.setLanguage(language)`, removing the stage-probe workaround and hardcoded `_languageRows` switch.
- [x] Update `.github/workflows/ci.yml` and `.github/workflows/publish-companion.yml` to include `flutter_layered_keyboard_languages`.
- [x] Update `AGENTS.md`, root `README.md`, `ROADMAP.md`, and `CHANGELOG.md`s (including `0.7.0-dev.1` migration notes for `KeymapResolver`, `KeyboardLanguageRegistry`, `signedKeymap`, and UI strings precedence).
- [x] **Exit Gate 5:**
  - Full workspace verification across all 7 packages + `example/` (`dart format`, `flutter analyze --fatal-infos`, `flutter test`, `flutter build web --release`, `dart doc --dry-run`, `dart pub publish --dry-run`).

---

## 3. Deferred to Phase 2 (Post-Extraction)
- [x] `DeadKeyStage` in `flutter_layered_keyboard_languages`
- [x] `TelexStage` and Vietnamese in `flutter_layered_keyboard_languages`
- [x] `RomajiStage` and Japanese in `flutter_layered_keyboard_languages`
- [x] `PinyinStage` and Chinese (tone-marked pinyin) in
  `flutter_layered_keyboard_languages`
- [x] Hindi, a direct Devanagari layout in `flutter_layered_keyboard_languages`
- Native-reviewed punctuation layouts (French, German, Arabic)
- Multi-layout variants (BÉPO, `en-GB`) and more languages (more Indic
  scripts, etc.)
- Public `testing.dart` contract helper once internal contracts settle
- Native-speaker fixes reported through issues for the ported languages
