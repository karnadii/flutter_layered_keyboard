## 0.2.0-dev.1

Targets `flutter_layered_keyboard` `^0.8.0-dev.1`.

Breaking changes since 0.1.0-dev.2, with what to do about each:

- **`KeyboardIconPack` takes a `style` in place of a font family:**
  `KeyboardIconPack('Outlined', samples, style: KeyboardIconStyle.outlined)`. A
  pack with glyphs of its own gives only a `resolver`. The family did nothing
  for those.

- **`AppearancePanel`'s `selectedIconFontFamily` is now `selectedIconPack`:**
  pass the pack that `onIconPackSelected` gave you. Two packs from one font are
  told apart now.

- To show a picked pack, pass its `resolveIcon` as the keyboard's
  `iconResolver`. `Keymap.withIconFontFamily` is gone from the core.

## 0.1.0-dev.2

Targets `flutter_layered_keyboard` `^0.7.0-dev.1`.

- `LanguagePanel.panels` takes an optional `onFollowSystem`: the picker then
  offers a follow-system row, checked while no language is selected, and
  closes after it is tapped.
- `LanguagePanel` reads its title and the follow-system row from
  `KeyboardStrings` (`languages`, `followSystem`) instead of a fixed title.
- The panel's screen-reader name follows `KeyboardStrings.languages`.

## 0.1.0-dev.1

Targets `flutter_layered_keyboard` `^0.6.0-dev.1`.

- Fixed `MenuPanel` item press state staying stuck on D-pad or screen-reader
  activation.

- Breaking (with the core): panels go through `controller.panels`
  (`open`/`close`/`replaceTop`/`setBackHandler`) instead of the removed
  controller methods, dispatch keys through the new
  `KeyboardPanelContext.tap(KeyBinding)`, and read the redirected target
  from `KeyboardPanelContext.redirectedTextTarget`.

- Initial release: the panels that used to ship inside
  `flutter_layered_keyboard` — `EmojiPanel` and `EmojiSearchPanel` with
  `EmojiPanelController`, `EmojiButton` and the emoji catalog
  (`EmojiCatalog`, `EmojiCategory`, `EmojiEntry`), `ClipboardPanel` with
  `ClipboardPanelController` and `ClipboardEntry`, `TextEditingPanel`,
  `MenuPanel`, `LanguagePanel`, and `AppearancePanel` with
  `KeyboardThemeOption`, `KeyboardFontOption`, `KeyboardEmojiFontOption`
  and `KeyboardIconPack`. The panels' `defaultPanelId` constants are gone;
  ids come from `KeyboardPanelIds` in the core.
  `ClipboardPanelController` implements the core's `ClipboardHistory`, so
  the input's and the handler's `clipboardHistory:` takes it directly.
