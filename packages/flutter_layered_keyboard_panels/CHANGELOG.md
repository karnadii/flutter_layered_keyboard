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
