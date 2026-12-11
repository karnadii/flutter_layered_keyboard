# Design: languages

How `flutter_layered_keyboard` speaks more than one language: a
`KeyboardLanguage` model, a registry hosts can add to, built-in letter
keymaps for the first languages, and a picker on a long press of the
spacebar.

Status: proposal for 0.6.0. Nothing here is implemented yet; names and
signatures may change while it is built. This is ROADMAP item 2 of 0.6.0
("reaching more people"); item 3 (the keyboard's own strings in other
languages) builds on the selection plumbing designed here.

## 0. Scope and use cases

- **In scope:** choosing a language for ordinary text fields, with
  letters in the right places and accented variants a long press away.
  First languages: Indonesian, Spanish, French, German, Portuguese and
  Arabic — extra letters (ñ, ç, ß, ü/ö/ä), another letter order
  (AZERTY, QWERTZ) and right-to-left (Arabic).
- **Out of scope for 0.6:** dead keys and transliteration/CJK input (a
  word stage, later — see ROADMAP "Text input"), per-language
  autocorrect or suggestions, translating the keyboard's own strings
  (item 3, which reuses the selected language), and email/URL/password
  layouts per language (below).

**Target use cases:**

- An app whose users type in Indonesian, Spanish, French, German,
  Portuguese or Arabic, in their own script and letter order.
- A host registering its own language (a regional layout, a constructed
  alphabet, a keymap it authored) next to the built-ins.
- A host persisting the user's choice between runs (its store, its
  responsibility — §5).

## 1. Principles

1. **The package provides the seam; the host wires the rest** (see the
   README's "What you wire yourself"). The package ships the language
   model, the registry, the built-in keymaps and the picker panel. The
   host owns the *selection*: which language id is current, where it is
   saved, and which fields it applies to.
2. **A language is data plus its letters keymap.** Everything else
   about a field (email, URL, password, numeric pads) keeps the
   existing built-ins. A language changes how letters are laid out and
   accented, not what a password field looks like.
3. **Layout is physical; direction is metadata.** Layouts and the
   alternates grid stay left-to-right for every language, including
   Arabic (the package invariant). An Arabic keymap is authored in its
   visual (right-to-left) order; `direction` tells hosts and the
   picker which way a language reads, and future string work can use
   it. No resolver mirroring: a host that wants a mirrored custom
   layout authors it mirrored.

## 2. The model

```dart
@immutable
class KeyboardLanguage {
  const KeyboardLanguage({
    required this.id,
    required this.name,
    this.nativeName,
    this.direction = TextDirection.ltr,
    this.alphabet = '',
    this.accents = const {},
    this.textKeymap,
  });

  final String id;              // 'fr', 'de', 'ar', 'es', …
  final String name;            // 'French', shown in the picker
  final String? nativeName;     // 'Français', shown first when present
  final TextDirection direction;
  final String alphabet;        // the language's letters, dictionary order
  final Map<String, String> accents; // base letter → accented variants
  final KeyboardKeymap? textKeymap;  // letters layout, or null
}
```

- `id` is the host's persistence key and registry key. Built-ins use
  short codes (`id` is taken by Indonesian, so beware when reading
  examples: `'id'` is Indonesian, not an identifier).
- `name` is the picker's primary label in the app's language;
  `nativeName`, when set, is shown instead with `name` as a subtitle.
- `alphabet` is metadata (dictionary order). It is not used to lay out
  keys — rows are authored (§4) — but hosts and item 3 (strings,
  sorting) can rely on it. Arabic: the standard alphabetical order.
- `accents` maps a base letter to its accented variants in the order a
  long press should offer them, e.g. `'e': 'éèêë'`, `'a': 'àáâä'`,
  `'n': 'ñ'`, `'c': 'ç'`. Keymap builders consume it (§4); hosts
  building their own keymaps can too.
- `textKeymap` is the language's letters keymap. Null means the
  language has no layout of its own and fields fall back as today.

Equality and hash code are by value, in the style of the theme classes.

## 3. Registry

```dart
class KeyboardLanguageRegistry {
  KeyboardLanguageRegistry([Iterable<KeyboardLanguage> languages = KeyboardLanguages.builtIns]);
  List<KeyboardLanguage> get languages;      // unmodifiable, registration order
  KeyboardLanguage? byId(String id);
  void register(KeyboardLanguage language);  // replaces any with the same id
}

abstract final class KeyboardLanguages {
  static const List<KeyboardLanguage> builtIns = [/* US English, id, es, fr, de, pt, ar */];
}
```

- The registry is an ordinary mutable object the host owns, like
  `ClipboardPanelController`: one instance passed to the resolver slot
  and to the picker panel.
- `register` replaces by id, so a host can override a built-in (its own
  French layout) without forking the list.
- Registration order is picker order. Built-ins are ordered: US
  English first, then the 0.6 languages in ROADMAP order.

## 4. Built-in letter keymaps from one builder

Hand-writing six near-identical 1,200-line keymap files is how layout
bugs breed. The built-ins are built from the US English letters rows
by one internal builder:

```dart
@internal
KeyboardKeymap letterKeymapFromRows({
  required String name,
  required String topRow,     // letter sequence, left to right
  required String homeRow,
  required String bottomRow,
  required Map<String, String> accents,
  bool emojiKey = true,
});
```

How it works:

- Each character in a row string becomes a key at that position,
  copying the US key at the same position as its template (spacing
  spans, the digit alternate on the top row, hints) and replacing its
  character/label with the row string's character.
- A row string longer than the US row adds plain keys at the end
  (Spanish `ñ`, German `ö ä ß` run); shorter drops the tail. Widths
  are flex, so rows of 7–11 keys all lay out.
- Alternates are rebuilt, not copied: the top row keeps its digit
  alternate first (the 1–0 hints users know), then the character's
  accented variants from the language's `accents`. Other rows get
  accents only. The US home-row symbol alternates (@#$…) are dropped
  for remapped letters — they are English-layout furniture.
- Shifted punctuation (`,`/`.` and their shifted forms) is **not**
  remapped in 0.6: the bottom row's punctuation stays where the US
  layout puts it. French and German physical keyboards move these
  keys; matching them needs a native reviewer per language (see
  Risks) and is a follow-up, not a blocker.
- The symbols, symbolsAlt and numbers layers and the bottom action row
  (symbols key, comma, emoji, space, period, enter) are the US
  keymap's own, shared exactly as the password keymap shares them.
  A number-row variant comes from the same `emojiKey`/row option the
  US keymap exposes, by prepending the number row in the builder.
- Arabic is the same builder with Arabic row strings in visual order
  and Arabic `accents` (أ إ آ on ا, ؤ on و, ئ on ي, …). Its bottom
  row keeps the US items in 0.6 (documented limitation: real Arabic
  keyboards mirror parts of it).

Per language, the builder inputs are one call:

| Language | Rows (top / home / bottom) | Notes |
|---|---|---|
| Indonesian (`id`) | US rows unchanged | Accents only (é on e, …). The layout *is* QWERTY; the value is the registry entry and accent purity. |
| Spanish (`es`) | `qwertyuiop` / `asdfghjklñ` / `zxcvbnm` | `ñ` added at home-row end. Accents áéíóú on vowels. |
| French (`fr`) | `azertyuiop` / `qsdfghjklm` / `wxcvbn` | AZERTY letter order. Accents éèêë, à, ù, ç, îï, ô, ûü. |
| German (`de`) | `qwertzuiopü` / `asdfghjklöä` / `yxcvbnmß` | QWERTZ swap plus ü/ö/ä/ß inserted. Accents áàâéèêíóôúüöä. |
| Portuguese (`pt`) | `qwertyuiop` / `asdfghjklç` / `zxcvbnm` | `ç` at home-row end. Accents ãõçáéíóúâêôà. |
| Arabic (`ar`) | Arabic rows, visual order | `direction: rtl`. Letters keymap only; symbols layers are the US ones. |

These classes follow the existing keymap naming (`UsEnKeymap`):
`FrenchKeymap`, `GermanKeymap`, `SpanishKeymap`, `PortugueseKeymap`,
`IndonesianKeymap`, `ArabicKeymap`, each exposing its `defaultKeymap`
and registering itself in `KeyboardLanguages.builtIns` with its
`KeyboardLanguage` (US English is a built-in too, with the US keymaps).

## 5. Selection: resolver and picker

**State lives with the host.** The host keeps the selected language id
(persisted however it likes — `KeyboardDataStore` is the seam the
package offers for small lists/values) and wires it in two places:

```dart
final options = LayeredKeyboardInputOptions(
  resolveKeymap: DefaultKeymapResolver(
    language: registry.byId(selectedId),   // new slot
  ),
);
```

Resolver precedence for a text-ish field (the `_text` path):
explicit `text:` slot → `language.textKeymap` → `UsEnKeymap`.
Email, URL, password and numeric fields are **unchanged** by language
in 0.6: addresses and passwords are typed in Latin on every real
keyboard, and the password keymap already has its number row. A host
that wants a localized password layout passes its own `password:` slot.

**Automatic selection.** Beside the fixed `language:`, the resolver
takes a registry with `automaticLanguage: true` and an optional
`fallbackLanguageId`. Each field then resolves the language from the
system locale at connect time — exact id, then language+script, then
language alone, then the fallback id, then English — via
`KeyboardLanguageRegistry.resolve`, which hosts can also call
themselves (the example resolves its initial selection that way, so
the picker overrides an automatic default). An explicit `language:`
always wins over automatic.

**Per-type language keymaps.** `KeyboardLanguage` also carries
optional `emailKeymap`, `urlKeymap`, `passwordKeymap`,
`digitPadKeymap`, `numericKeymap`, `signedKeymap` and `phoneKeymap`.
Every resolver slot falls back slot → language → built-in, so a
language whose digits are not Western ships its digit pad in its
registry entry, and a host that dislikes any built-in layout can
replace it globally (the slot) or for one language (the entry).
Built-ins leave these null in 0.6 except where a language's own
layout already differs; the seam is the point.

**Picker.** `LanguagePanel` (in `lib/src/language/`), a headed panel
like the appearance panel's tabs: a scrolling list of the registry's
languages, each row showing native name, English name and direction
where it differs (a ⇤/⇥ glyph or the word "RTL"), with a check on the
selected one. Tapping calls `onLanguageSelected(language)` and
**closes** the panel — unlike themes, the change is underneath the
panel (the keys themselves swap), so staying open would hide it.

The picker opens from a **long press of the spacebar**, as Gboard and
the roadmap do. Today that gesture is free: the press session returns
early for `SpaceAction` (no alternates popup; the spacebar has none),
and sliding still moves the cursor/trackpad. The rule:

- Long-press (stationary, past the long-press duration) on a spacebar
  opens `LanguagePanel.defaultPanelId` **if the host registered it**;
  the gesture handler checks its panels map before delegating, so
  hosts without the panel keep today's behavior exactly.
- While the picker is open the spacebar session is over; sliding after
  the picker opens does not trackpad (the panel owns the area), as
  with any panel.
- The menu gains no language item in 0.6: the spacebar is the entry
  point, and the panel can also be opened from any key or toolbar
  item with `KeyboardAction.openPanel('language')` by hosts that want
  a globe button. (A globe key in the bottom row is a keymap-authoring
  choice for hosts, not a built-in layout change in 0.6.)

**Registration model** (same as other panels): hosts register
`LanguagePanel.panels(registry: ..., selectedLanguageId: ...,
onLanguageSelected: ...)` themselves; the keyboard does not add it.
The selected id is read at panel-build time, so a host that rebuilds
its options on selection gets the check right without extra plumbing.

## 6. What this does not do (and where it lands)

- **Translated keyboard strings** (ROADMAP 0.6 item 3): landed with
  the automatic-selection seam. Each language carries optional
  `KeyboardStrings` (every field defaulting to English, so hosts
  override per word); the keyboard's `strings` (and the input options'
  `strings` for fields) carry them to panels through the scope and
  the panel context, and built-ins ship full sets. Emoji category
  names are catalog data and stay as authored.
- **Dead keys, transliteration, CJK:** a word stage in the composer
  (ROADMAP "Text input"), not alternates. Accents in 0.6 are
  long-press variants, which covers the first languages above.
  Korean landed after the 0.6 set as the IME test case: its jamo
  keymap composes into syllables in a Hangul stage of the composer
  (Unicode composition rules, no dictionary), running with the
  default word composer and replaced with it. Dictionary-driven
  input (pinyin-to-hanzi, kana-to-kanji) remains a host word stage
  or companion package.
- **Per-language suggestions/autocorrect:** the strip already takes a
  host `SuggestionProvider`; language-aware engines are companions
  (ROADMAP "Suggestions and autocorrect").

## 7. Testing plan

- Model/registry: equality, register-replaces-by-id, byId miss.
- Builder: FR/QWERTZ positions (the key where Q sits types A/Z as
  appropriate), ES `ñ` and DE `ß` present, accents present in
  alternates in order, digit alternate kept on the top row, Arabic
  rows' first keys, `validate()` clean for every built-in.
- Resolver: language text keymap wins over the US default, explicit
  `text:` slot wins over language, email/password unaffected.
- Picker: long-press spacebar opens it only when registered; tap
  selects, reports and closes; check follows the selected id.
- Recorded key rectangles: the six new letters keymaps join
  `key_rectangles_test` like every built-in.
- Example: Typing page registers the panel + a language-aware
  resolver, so the demo switches letters live from the spacebar.

## 8. Risks and open decisions

1. **Native review per language.** Row orders above are from memory of
   the standard layouts; punctuation positions are knowingly US in
   0.6 (§4). Each built-in wants a reviewer who types in it before
   0.6 stabilizes — the regression risk is shipping a wrong `mo` where
   `;,` belongs, not architecture.
2. **Arabic rows.** The exact Mashriqi order (and whether ة/ى sit
   where I place them) needs the same review; digits stay Western on
   the symbols layer in 0.6. (Rows later verified against AOSP,
   FlorisBoard and WMKeyboard, which agree; the Western digits and
   the top row's digit hints were the remaining divergences — hints
   removed, digits still shared with the US symbols layer.)
3. **`textKeymap` on the model vs a resolver-side map.** Model-carried
   is proposed (one registry entry is the whole language). If that
   coupling is unwanted, the fallback is a `Map<String,
   KeyboardKeymap>` slot on the resolver keyed by language id — more
   host wiring for the same result.
4. **Picker closes on select** (proposed) vs stays open like themes.
   Closing is proposed because the keys themselves change under it.
