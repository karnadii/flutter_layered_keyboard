import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:material_ui/material_ui.dart';

import 'letters_keymap.dart';

/// When the app-wide keyboard is in use.
///
/// The other pages drive keyboards of their own, so it is only active while
/// the fields page is open.
class AppKeyboardSettings extends ChangeNotifier {
  bool _isFieldsTabOpen = true;
  bool _useAppKeyboard = true;

  bool get isFieldsTabOpen => _isFieldsTabOpen;

  set isFieldsTabOpen(bool value) {
    if (value == _isFieldsTabOpen) return;
    _isFieldsTabOpen = value;
    notifyListeners();
  }

  bool get useAppKeyboard => _useAppKeyboard;

  set useAppKeyboard(bool value) {
    if (value == _useAppKeyboard) return;
    _useAppKeyboard = value;
    notifyListeners();
  }
}

/// Wraps the whole app in a [LayeredKeyboardInput].
class AppKeyboard extends StatelessWidget {
  const AppKeyboard({super.key, required this.settings, required this.child});

  final AppKeyboardSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      child: child,
      builder: (context, child) => LayeredKeyboardInput(
        isEnabled: settings.isFieldsTabOpen && settings.useAppKeyboard,
        onEnabledChanged: settings.isFieldsTabOpen
            ? (value) => settings.useAppKeyboard = value
            : null,
        keyboardBuilder: _buildKeyboard,
        resolveKeymap: _resolveKeymap,
        clipboardHistory: _clipboardController,
        child: child!,
      ),
    );
  }

  static final Keymap _letters = lettersKeymap();

  /// Adds the stick and the edit menu to fields for ordinary text.
  static Keymap _resolveKeymap(
    TextInputConfiguration configuration,
    KeyboardLanguage language,
  ) {
    final keymap = LayeredKeyboardInput.standard(configuration, language);
    final letters = language.resolvedTextKeymap ?? UsEnKeymap.standard;
    return keymap == letters ? _letters : keymap;
  }

  /// The panels of the keyboard's emoji key, kept here so the recent emoji
  /// outlive one keyboard.
  static final Map<String, KeyboardPanel> _emojiPanels = EmojiPanel.panels();

  /// What the keyboard cuts or copies, kept for the clipboard panel and
  /// the input's clipboard actions.
  static final ClipboardPanelController _clipboardController =
      ClipboardPanelController();

  /// The emoji and clipboard panels of every keyboard this builds.
  static final Map<String, KeyboardPanel> _panels = {
    ..._emojiPanels,
    ...ClipboardPanel.panels(controller: _clipboardController),
    ...TextEditingPanel.panels(),
    ...MenuPanel.panels(),
  };

  /// The default keyboard, with a toolbar that switches to the device's own.
  static Widget _buildKeyboard(
    BuildContext context,
    LayeredKeyboardInputDetails details,
  ) {
    final configuration = details.configuration;
    final switchToSystem = details.switchToSystemKeyboard;
    final bodyUnits = details.controller.keymap.bodyUnits;
    final footer = KeyboardFooter.forPlatform(
      defaultTargetPlatform,
      onSwitchKeyboard: switchToSystem,
    );
    return LayeredKeyboard(
      controller: details.controller,
      theme: KeyboardTheme.forPlatform(
        defaultTargetPlatform,
        configuration.keyboardAppearance,
      ),
      sizing: KeyboardSizing.stretched(
        bodyUnits: bodyUnits > 0 ? bodyUnits : null,
      ),
      textInputAction: configuration.inputAction,
      textInputActionLabel: configuration.actionLabel,
      feedback: details.feedback,
      behavior: KeyboardBehavior(showPressPopups: !configuration.obscureText),
      panels: _panels,
      footer: footer,
      toolbar: KeyboardToolbar(
        // The menu button leads, where a panel's close button will be.
        leadingItems: const [
          KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            fill: 1,
            action: KeyboardAction.openPanel(KeyboardPanelIds.menu),
          ),
        ],
        // The middle buttons spread evenly across the bar; the
        // suggestion strip takes the whole bar while suggestions show.
        // Emoji stays on the letters key itself, so fields whose
        // keymap has no emoji key offer none anywhere.
        items: [
          const KeyboardToolbarItem(
            semanticLabel: 'Undo',
            icon: KeyboardIcons.undo,
            action: KeyboardAction.undo(),
          ),
          const KeyboardToolbarItem(
            semanticLabel: 'Redo',
            icon: KeyboardIcons.redo,
            action: KeyboardAction.redo(),
          ),
          KeyboardToolbarItem.privateMode(details.controller),
          const KeyboardToolbarItem(
            semanticLabel: 'Clipboard',
            icon: KeyboardIcons.assignment,
            action: KeyboardAction.openPanel(KeyboardPanelIds.clipboard),
          ),
          // Desktops have no footer, so the switch goes above the keys there.
          if (switchToSystem != null && footer == null)
            KeyboardToolbarItem(
              semanticLabel: 'Use device keyboard',
              icon: KeyboardIcons.language,
              onPressed: switchToSystem,
            ),
        ],
      ),
    );
  }
}
