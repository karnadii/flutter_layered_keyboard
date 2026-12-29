import 'package:flutter/services.dart' show TextInputAction;

import 'keyboard_action.dart';
import 'keyboard_panel.dart';
import 'keyboard_strings.dart';

/// Puts [name] where [template] has `{name}`, or before it when it has none.
///
/// Internal: not exported from the main library.
String withName(String template, String name) => template.contains('{name}')
    ? template.replaceAll('{name}', name)
    : '$name $template';

/// What screen readers say for an action, in the language of [strings].
///
/// Internal: not exported from the main library.
final class SpokenNames {
  /// Creates the names in the language of [strings].
  ///
  /// [nameOfLayer] gives the spoken name of a layer. Without one a layer is
  /// called by its name in the keymap.
  const SpokenNames(this.strings, {this.nameOfLayer});

  /// The names in English.
  static const SpokenNames english = SpokenNames(KeyboardStrings.english);

  /// The words of the keyboard.
  final KeyboardStrings strings;

  /// The spoken name of a layer, or null for its name in the keymap.
  final String? Function(String layerName)? nameOfLayer;

  /// What is said for [action], or an empty string where it has no name.
  ///
  /// An action without a word in [KeyboardStrings], such as a key of another
  /// device, has its [KeyboardAction.defaultSemanticLabel].
  String of(KeyboardAction action) {
    const english = KeyboardStrings.english;
    final word = switch (action) {
      BackspaceAction() => _own(strings.backspace, english.backspace),
      DeleteWordAction() => _own(
        strings.deletePreviousWord,
        english.deletePreviousWord,
      ),
      EnterAction() => _own(strings.enter, english.enter),
      SpaceAction() => _own(strings.space, english.space),
      ShiftAction() => _own(strings.shift, english.shift),
      CapsLockAction() => _own(strings.capsLock, english.capsLock),
      HoldTapAction(:final tap) => of(tap),
      ArrowLeftAction() => _own(strings.moveCursorLeft, english.moveCursorLeft),
      ArrowRightAction() => _own(
        strings.moveCursorRight,
        english.moveCursorRight,
      ),
      ArrowUpAction() => _own(strings.moveCursorUp, english.moveCursorUp),
      ArrowDownAction() => _own(strings.moveCursorDown, english.moveCursorDown),
      HomeAction() => _own(
        strings.moveToStartOfLine,
        english.moveToStartOfLine,
      ),
      EndAction() => _own(strings.moveToEndOfLine, english.moveToEndOfLine),
      SelectAllAction() => _own(strings.selectAll, english.selectAll),
      UndoAction() => _own(strings.undo, english.undo),
      RedoAction() => _own(strings.redo, english.redo),
      CutAction() => _own(strings.cut, english.cut),
      CopyAction() => _own(strings.copy, english.copy),
      PasteAction() => _own(strings.paste, english.paste),
      DismissKeyboardAction() => _own(
        strings.hideKeyboard,
        english.hideKeyboard,
      ),
      ClosePanelAction() => _own(strings.closePanel, english.closePanel),
      OpenPanelAction(:final panelId) => withName(
        strings.openPanel,
        _panel(panelId),
      ),
      LayerToAction(:final layerName) => withName(
        strings.switchToLayer,
        _layer(layerName),
      ),
      LayerMomentaryAction(:final layerName) => _keepLayer('Hold', layerName),
      LayerToggleAction(:final layerName) => _keepLayer('Toggle', layerName),
      LayerStickyAction(:final layerName) => _keepLayer('Sticky', layerName),
      MacroSequenceAction(:final actions) =>
        actions.map(of).where((name) => name.isNotEmpty).join(' '),
      _ => null,
    };
    return word ?? action.defaultSemanticLabel;
  }

  /// What is said for an Enter key that does [action].
  String ofInputAction(TextInputAction action) => switch (action) {
    TextInputAction.search => strings.search,
    TextInputAction.send => strings.send,
    TextInputAction.done => strings.done,
    TextInputAction.go => strings.go,
    TextInputAction.next => strings.next,
    TextInputAction.previous => strings.previous,
    TextInputAction.continueAction => strings.continueAction,
    TextInputAction.join => strings.join,
    TextInputAction.route => strings.route,
    TextInputAction.emergencyCall => strings.emergencyCall,
    TextInputAction.newline ||
    TextInputAction.none ||
    TextInputAction.unspecified =>
      _own(strings.enter, KeyboardStrings.english.enter) ?? 'Return',
  };

  /// What an Enter key that does [action] shows, or null for an icon.
  String? shownInputAction(TextInputAction action) => switch (action) {
    TextInputAction.continueAction ||
    TextInputAction.join ||
    TextInputAction.route => ofInputAction(action),
    TextInputAction.emergencyCall =>
      _own(strings.emergencyCall, KeyboardStrings.english.emergencyCall) ??
          'Emergency',
    _ => null,
  };

  /// [word], or null when it is still the English one.
  ///
  /// Some keys have a shorter English name than the button that does the same,
  /// such as "Left arrow".
  static String? _own(String word, String english) =>
      word == english ? null : word;

  String _layer(String layerName) => nameOfLayer?.call(layerName) ?? layerName;

  /// A layer that a key holds, toggles or locks: only English tells these
  /// apart.
  String _keepLayer(String english, String layerName) =>
      strings.switchToLayer == KeyboardStrings.english.switchToLayer
      ? '$english ${_layer(layerName)} layer'
      : withName(strings.switchToLayer, _layer(layerName));

  String _panel(String panelId) {
    const english = KeyboardStrings.english;
    return switch (panelId) {
          KeyboardPanelIds.emoji => _own(strings.emoji, english.emoji),
          KeyboardPanelIds.emojiSearch => _own(
            strings.searchEmoji,
            english.searchEmoji,
          ),
          KeyboardPanelIds.clipboard => _own(
            strings.clipboard,
            english.clipboard,
          ),
          KeyboardPanelIds.textEditing => _own(
            strings.textEditing,
            english.textEditing,
          ),
          KeyboardPanelIds.menu => _own(strings.menu, english.menu),
          KeyboardPanelIds.language => _own(
            strings.languages,
            english.languages,
          ),
          KeyboardPanelIds.appearance => _own(
            strings.appearance,
            english.appearance,
          ),
          _ => null,
        } ??
        panelId;
  }
}
