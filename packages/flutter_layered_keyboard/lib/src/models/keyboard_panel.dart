import 'package:flutter/widgets.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../input/text_target.dart';
import 'key_alternate.dart';
import 'key_binding.dart';
import 'keyboard_action.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_strings.dart';

/// The ids of the built-in panels from `flutter_layered_keyboard_panels`.
///
/// A host registers those panels itself and opens them from a key or a
/// toolbar item with `KeyboardAction.openPanel` and one of these ids, so
/// the strings are the contract between the two packages.
abstract final class KeyboardPanelIds {
  /// The emoji picker panel.
  static const String emoji = 'emoji';

  /// The emoji search panel, opened from the emoji picker.
  static const String emojiSearch = 'emoji_search';

  /// The clipboard panel.
  static const String clipboard = 'clipboard';

  /// The text editing panel.
  static const String textEditing = 'text-editing';

  /// The menu panel.
  static const String menu = 'menu';

  /// The language picker panel. A long press of the spacebar opens it
  /// when it is registered.
  static const String language = 'language';

  /// The appearance panel.
  static const String appearance = 'appearance';
}

/// Builds the content of a [KeyboardPanel].
///
/// [panelContext] carries what the panel needs from the keyboard it is in.
typedef KeyboardPanelBuilder =
    Widget Function(BuildContext context, KeyboardPanelContext panelContext);

/// A panel of the keyboard, such as an emoji, GIF or symbol browser.
///
/// Panels are not layers. They stack beside the layer stack, so layer rules
/// such as momentary or transparent keys do not apply to them, and they do not
/// change the active layer. Declare them on `LayeredKeyboard.panels` and open
/// one with `KeyboardAction.openPanel(id)` from a key or a toolbar item.
///
/// The panel fills the key area, below the toolbar, so the
/// keyboard keeps its height while it is open. A panel with [keyLayerName]
/// shares the key area with that layer: the panel takes the room above the
/// keys.
///
/// ```dart
/// LayeredKeyboard(
///   controller: controller,
///   panels: {
///     'emoji': KeyboardPanel(
///       builder: (context, panel) => EmojiGrid(
///         onPick: (emoji) => panel.tap(
///           KeyBinding(action: KeyboardAction.character(emoji)),
///         ),
///       ),
///     ),
///   },
///   toolbar: KeyboardToolbar(
///     items: [
///       KeyboardToolbarItem(
///         semanticLabel: 'Emoji',
///         label: '☺',
///         action: const KeyboardAction.openPanel('emoji'),
///       ),
///     ],
///   ),
/// );
/// ```
@immutable
final class KeyboardPanel {
  /// Creates a panel.
  const KeyboardPanel({
    required this.builder,
    this.showToolbar = true,
    this.keyLayerName,
    this.headerHeight,
    this.semanticLabel,
    this.semanticLabelBuilder,
  }) : assert(
         headerHeight == null || headerHeight > 0,
         'headerHeight must be > 0',
       );

  /// Builds what the panel shows.
  ///
  /// It is called again whenever the keyboard rebuilds, so keep state in a
  /// stateful widget of your own.
  final KeyboardPanelBuilder builder;

  /// Whether the toolbar stays above the panel.
  ///
  /// With false the toolbar is left out and the panel takes its room, so the
  /// keyboard is as tall as it was before the panel opened.
  final bool showToolbar;

  /// A key layer shown below the panel, or null for a panel over the whole key
  /// area.
  ///
  /// It is the layer's own keys, not the active layer stack, so a search panel
  /// can show the letters while the user is on another layer. Keys of that
  /// layer type into the panel's redirected target when it has one. A layer
  /// name the keymap does not have is ignored.
  final String? keyLayerName;

  /// Height of the panel area above [keyLayerName], in logical pixels at
  /// `scaleFactor == 1.0`.
  ///
  /// When set alongside [keyLayerName] on a keyboard without an explicit
  /// `height`, the key layer keeps its full intrinsic height and the panel
  /// sits above it at this height (scaled by `scaleFactor`). When null, the
  /// panel and key layer share the keyboard's existing height.
  final double? headerHeight;

  /// The name screen readers announce when the panel opens or closes.
  ///
  /// Null uses [semanticLabelBuilder], then the panel id.
  final String? semanticLabel;

  /// Resolves the name screen readers announce from the keyboard's words.
  ///
  /// It is asked each time the panel opens or closes, so the name follows the
  /// keyboard's current [KeyboardStrings]; [semanticLabel] wins when it is set.
  /// A panel registered with a fixed English name cannot follow a localized
  /// keyboard, which is why a companion package passes this instead.
  final String Function(KeyboardStrings strings)? semanticLabelBuilder;
}

/// What a [KeyboardPanel] can do with the keyboard it is shown in.
///
/// It is a snapshot of one build: read [theme] and [scaleFactor] from the
/// context you are given rather than keeping an old one.
@immutable
final class KeyboardPanelContext {
  /// Creates a context for the panel [panelId] of [controller].
  const KeyboardPanelContext({
    required this.panelId,
    required this.controller,
    required this.theme,
    required this.scaleFactor,
    required this.strings,
  });

  /// The id of the panel, as opened by `KeyboardAction.openPanel`.
  final String panelId;

  /// The keyboard's controller.
  final LayeredKeyboardController controller;

  /// How the keyboard looks, already scaled by [scaleFactor].
  final KeyboardTheme theme;

  /// The keyboard's own words, in the language this keyboard shows.
  final KeyboardStrings strings;

  /// How much the keyboard is scaled for its width.
  final double scaleFactor;

  /// Sends key events to [target] instead of the focused text field.
  ///
  /// A search box uses it: the panel builds a [TextTarget] over its search
  /// controller and the keys shown below the panel edit that text, while the
  /// focused field keeps focus and its connection. Pass null to give the keys
  /// back to the field. Closing or replacing the panel clears it anyway.
  ///
  /// Call it from the panel's `initState` or from a callback, not from
  /// `build`. The panel owns [target] and must dispose it after clearing the
  /// redirect.
  void redirectTextTo(TextTarget? target) =>
      KeyboardRuntime.of(controller).redirectPanelText(panelId, target);

  /// The text target the top panel redirected the keys to, if any.
  ///
  /// It is this panel's own target while it redirects, and null while no
  /// panel redirects, so the keys edit the focused field as usual. A panel
  /// reads it to know whether typing is going to its own box.
  TextTarget? get redirectedTextTarget =>
      KeyboardRuntime.of(controller).redirectedTextTarget;

  /// Taps [binding] through the keyboard, as a key press would.
  ///
  /// A panel button that inserts text or runs an action dispatches it here,
  /// so layers, Shift, modifiers and device output all apply, and the event
  /// reaches the same listeners as a key's.
  ///
  /// [alternate] is the long-press choice that was made, if any.
  /// [actionOverride] runs that action instead of the binding's own, as
  /// `LayeredKeyboardController.tapBinding` does.
  void tap(
    KeyBinding binding, {
    KeyAlternate? alternate,
    KeyboardAction? actionOverride,
  }) => KeyboardRuntime.of(
    controller,
  ).tapBinding(binding, alternate: alternate, actionOverride: actionOverride);

  /// Closes this panel if it is the one on top.
  void close() {
    if (controller.panels.topPanelId == panelId) controller.panels.close();
  }
}
