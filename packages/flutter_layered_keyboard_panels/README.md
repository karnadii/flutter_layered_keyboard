# flutter_layered_keyboard_panels

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

The built-in panels for
[`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard):
an emoji picker with search, a clipboard history, a text-editing panel, a
menu, a language picker and an appearance panel. Each registers itself with a
`panels()` map the host passes to `LayeredKeyboard.panels`, under an id from
`KeyboardPanelIds` in the core.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_panels:^0.1.0-dev.2
```

## Use

Register the panels you want, with the controllers kept out of `build` so
their state (recent emoji, clipboard entries) outlives one keyboard:

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';

final clipboard = ClipboardPanelController(store: myStore);
final panels = {
  ...EmojiPanel.panels(controller: EmojiPanelController(store: myStore)),
  ...ClipboardPanel.panels(controller: clipboard),
  ...TextEditingPanel.panels(),
  ...MenuPanel.panels(),
  ...LanguagePanel.panels(
    registry: languages,
    selectedLanguageId: languageId,
    onLanguageSelected: pickLanguage,
  ),
  ...AppearancePanel.panels(onThemeSelected: applyTheme),
};

LayeredKeyboardInput(
  clipboardHistory: clipboard,
  panels: panels,
  toolbar: /* a button per panel, below */,
  child: child,
);
```

Open a panel from a key or a toolbar item with its id:

| Panel | `KeyboardPanelIds` member | Id value |
| --- | --- | --- |
| Emoji picker | `emoji` | `'emoji'` |
| Emoji search | `emojiSearch` | `'emoji_search'` |
| Clipboard | `clipboard` | `'clipboard'` |
| Text editing | `textEditing` | `'text-editing'` |
| Menu | `menu` | `'menu'` |
| Language | `language` | `'language'` |
| Appearance | `appearance` | `'appearance'` |

Open a panel with the member's value —
`KeyboardAction.openPanel(KeyboardPanelIds.emojiSearch)` or the string
`'emoji_search'` — not with the member's name.

```dart
KeyboardToolbarItem(
  semanticLabel: 'Emoji',
  icon: KeyboardIcons.sentimentSatisfied,
  action: const KeyboardAction.openPanel(KeyboardPanelIds.emoji),
)
```

The clipboard panel's own Add panel (`clipboard-add`) is registered by
`ClipboardPanel.panels()` alongside it; you never open it yourself.

## Emoji panel

`EmojiPanel.panels()` returns the picker and its paired search panel, sharing
one `EmojiPanelController` for the recent emoji. The picker has category
tabs, a recent section, a kaomoji mode with text tabs and no search, and a
bottom bar that hides while the grid scrolls down. The search panel shows
above the letters layer and redirects the keys to its search box while the
focused field keeps focus.

The US English keymap with an emoji key beside the spacebar is
`UsEnKeymap.build(hasEmojiKey: true)` in the core (the default keymap has
none). The key
opens `KeyboardPanelIds.emoji`, so register these panels for it to work.

### Keeping recent emoji between runs

Give the controller a `KeyboardDataStore` from the core and it loads the
recent emoji once, as characters under `EmojiPanelController.storeKey`, and
saves them back after every change — one write at a time, the latest
winning. Emoji picked while the load is still running stay first, and the
loaded ones follow. Characters the built-in catalog does not know are
dropped on load. A store that throws is reported once through
`FlutterError` and never breaks the panel. `controller.ready` completes when
loading ended, also after an error, and at once when there is no store.

The package needs no storage plugin of its own: the app adds one, such as
`shared_preferences`, and implements the store. `InMemoryKeyboardDataStore`
in the core keeps values for the current run only, for tests and as a
default.

```dart
final emojiController = EmojiPanelController(
  store: SharedPreferencesDataStore(),
);
final emojiPanels = EmojiPanel.panels(controller: emojiController);

LayeredKeyboard(controller: controller, panels: emojiPanels);

// Optional: await emojiController.ready to know the recents have loaded.
```

## Clipboard panel

Give the input a `ClipboardPanelController` as its
`clipboardHistory`, and what the keyboard cuts or copies is kept there too,
unless typing is private. Only that is kept: the system clipboard is read
only when the user pastes, never on its own, because iOS asks the user and
Android shows a message on every read.

The panel shows the entries as cards in two columns under "Pinned" and
"Recent" headers, each card as tall as its text, showing at most five
lines. Tapping a card inserts its text into the focused field and leaves
the panel open. A long press starts selecting cards: in that mode a tap
selects or deselects — each card shows a circle at its trailing edge, filled
with a check on the selected ones — back or the close button leaves the
mode with the panel open, and the header deletes or pins the selection at
once. Pinning and deleting one card are custom semantics actions on the
card too. "Add", in the selecting header and under the empty text when
there are no entries, opens a panel above the keys where a preset text can
be typed; saving it keeps the text pinned in the panel, for inserting
later and again.

The header switch turns keeping off (`ClipboardPanelController.isEnabled`).
While off, nothing is kept and the panel shows what the clipboard does with
a button to turn it on again; pinned entries are kept and come back when it
is on. Cut, copy and paste through the system clipboard still work.
`clear()` stays on the controller, removing every unpinned entry.

Entries are stored as one JSON string each under
`ClipboardPanelController.storeKey`, and the on/off choice under
`ClipboardPanelController.enabledStoreKey`. Copying the same text again
moves its entry to the top and keeps its pin. Unpinned entries expire after
`maxAge` (one hour by default) and are capped at `maxEntries` (20), neither
of which applies to pinned entries. Texts over 10 000 characters are not
kept. An attached target takes the same `clipboardHistory:` on its
composer, and privacy comes from the keyboard's own `isPrivate`.
While the keyboard is private nothing is added, and the panel says so in
one line; entries from before stay usable.

## Text editing panel

`TextEditingPanel` (id `KeyboardPanelIds.textEditing`) is like Gboard's:
tall left and right keys move the cursor (holding one keeps moving), ^ and
⌄ move between lines, **Select** toggles a mode where the arrows extend
the selection instead, and the side column selects all, copies and pastes.
The bottom row jumps to the start or end of the line and deletes the
previous word. Copy is dimmed while nothing is selected, and disabled in
obscured fields.

Register it with `panels: TextEditingPanel.panels()` and open it from a key
or a toolbar item. Every key dispatches the matching `KeyboardAction`, so
it works in `LayeredKeyboardInput` fields, through an attached target,
and as events for a host of its own. Extending a selection uses the focused
field's own selection actions where it has one; elsewhere the same keys
move the cursor.

## Menu panel

`MenuPanel` (id `KeyboardPanelIds.menu`) lists what the keyboard can open,
in two columns of pill rows like Gboard's features menu: Emoji, Text
editing, Appearance and Clipboard open their panels (register those the same
way;
opening one that is not registered does nothing), Undo and Redo dispatch
their actions, and Private mode toggles the controller's switch.
One-handed, Resize and Floating have no behaviour yet, so they are
shown dimmed and disabled, after everything that works; the Appearance
item opens the appearance panel. The items
are split over pages that swipe sideways, with dots under them.

Register it with `panels: MenuPanel.panels()` alongside the panels it
opens, and open it from a key or a toolbar item. A panel opened from the
menu takes the menu's place: closing it returns to the keyboard, not to
the menu, while a panel's own panels still stack over it (emoji search
over emoji).

## Language panel

`LanguagePanel` (id `KeyboardPanelIds.language`) lists the registry's
languages — native name first, English name under it, an RTL mark where the
language reads right to left — with a check on the selected one. Tapping a
row calls `onLanguageSelected` and closes the panel, so the new letters are
seen at once.

Register it like the other panels. A long press of the spacebar opens it by
itself when it is registered, which is how Gboard does it. The host owns
the selection: it keeps the id (and saves it where it likes), passes it to
the resolver as the language, and rebuilds.

## Appearance panel

`AppearancePanel` (id `KeyboardPanelIds.appearance`) groups appearance in
one panel, like Gboard's and WMKeyboard's: tabs for Themes, Icons, Emoji
and Fonts. Each tab pages through its choices two at a time, side by side,
swiped sideways with dots under the pages — themes as little keyboards
previewed in their own colors with the name overlaid, icon packs as glyph
samples, emoji fonts as faces, fonts as a pangram in the font. Tapping
applies through the matching callback and leaves the panel open (an icon
pack applied by swapping the keymap closes it, showing the restyled keys).
Closing the panel returns to the keyboard. A tab with no callback is
disabled.

Register it with
`AppearancePanel.panels(onThemeSelected: ..., onFontSelected: ..., ...)`
like the other panels, and pass your own options — seed or app-color
themes, bundled fonts, emoji font families — to offer alongside the
built-ins. Applying an icon pack restyles the keymaps the host builds;
applying a font merges its style into the theme's key text style; applying
an emoji font sets the emoji panel's `emojiFontFamily`. The menu's
Appearance item opens it.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard_panels/example)
registers the emoji and clipboard panels on a keyboard and opens them
from its toolbar, with an in-memory store behind both controllers.
