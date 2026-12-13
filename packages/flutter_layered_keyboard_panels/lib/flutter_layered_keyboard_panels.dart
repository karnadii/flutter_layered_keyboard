/// The built-in panels for `flutter_layered_keyboard`.
///
/// Each panel registers itself with a `panels()` map the host passes to
/// `LayeredKeyboard.panels`, under its id from `KeyboardPanelIds` in the
/// core: the emoji picker and its search, the clipboard history, text
/// editing, the menu, the language picker and appearance.
///
/// ```dart
/// import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
/// import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
///
/// final panels = {
///   ...EmojiPanel.panels(),
///   ...ClipboardPanel.panels(controller: clipboard),
///   ...TextEditingPanel.panels(),
///   ...MenuPanel.panels(),
/// };
/// ```
library;

export 'src/clipboard/clipboard_panel.dart';
export 'src/clipboard/clipboard_panel_controller.dart';
export 'src/emoji/emoji_button.dart';
export 'src/emoji/emoji_data.dart';
export 'src/emoji/emoji_panel.dart';
export 'src/emoji/emoji_panel_controller.dart';
export 'src/emoji/emoji_search_panel.dart';
export 'src/language/language_panel.dart';
export 'src/menu/menu_panel.dart';
export 'src/text_editing/text_editing_panel.dart';
export 'src/theme/theme_panel.dart';
