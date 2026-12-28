import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../icons/keyboard_icons.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_strings.dart';
import '../models/keymap.dart';
import 'keyboard_bar.dart';
import 'layered_keyboard_scope.dart';

/// A tab in a [KeyboardToolbar] that switches the layer or keymap.
///
/// A tab shows [icon] when set, otherwise [label].
@immutable
final class KeyboardToolbarTab {
  /// A tab that switches the current keymap to [layerName].
  ///
  /// The tab is disabled while the current keymap has no such layer.
  const KeyboardToolbarTab.layer(
    String this.layerName, {
    this.label,
    this.icon,
    this.semanticLabel,
  }) : keymap = null,
       assert(label != null || icon != null, 'A tab needs a label or an icon');

  /// A tab that switches to another [keymap].
  ///
  /// Pressing the selected tab returns to the keymap's default layer.
  /// Pass `Keymap.bodyUnits` to `StretchedKeyboardSizing.bodyUnits` if
  /// your keymaps differ in height and the keyboard should keep one.
  const KeyboardToolbarTab.keymap(
    Keymap this.keymap, {
    this.label,
    this.icon,
    this.semanticLabel,
  }) : layerName = null,
       assert(label != null || icon != null, 'A tab needs a label or an icon');

  /// The layer this tab switches to, or `null` for a keymap tab.
  final String? layerName;

  /// The keymap this tab switches to, or `null` for a layer tab.
  final Keymap? keymap;

  /// Text shown when [icon] is `null`.
  final String? label;

  /// Icon shown instead of [label].
  final IconData? icon;

  /// Spoken name. Defaults to [label], then to the layer or keymap name. Set
  /// this for icon-only tabs.
  final String? semanticLabel;
}

/// A button in a [KeyboardToolbar], such as undo, redo or voice input.
///
/// Provide exactly one of [action] or [onPressed]. An [action] is dispatched
/// through the keyboard controller like a key tap, so it reaches the same
/// `onKeyEvent` handler as the keys. Use [onPressed] for work the keyboard
/// knows nothing about.
@immutable
final class KeyboardToolbarItem {
  /// Creates a toolbar button.
  const KeyboardToolbarItem({
    this.semanticLabel,
    this.icon,
    this.label,
    this.action,
    this.onPressed,
    this.isEnabled = true,
    this.isSelected = false,
    this.isProminent = false,
    this.fill = 0,
  }) : assert(
         icon != null || label != null || action is CustomAction,
         'An item needs an icon or label',
       ),
       assert(
         (action == null) != (onPressed == null),
         'Provide exactly one of action or onPressed',
       );

  /// The private mode switch for [controller].
  ///
  /// It is [isSelected] while [LayeredKeyboardController.isPrivate], and
  /// [isEnabled] unless the focused field, not the user, asked for private
  /// mode. Pressing it turns [LayeredKeyboardController.isPrivateModeOn] on
  /// or off. The toolbar rebuilds its buttons with the controller, and the
  /// item reads it again then, so a host may build it once and keep it in
  /// its items.
  ///
  /// The spoken name is [semanticLabel] when given, otherwise
  /// [KeyboardStrings.privateMode] of the keyboard showing it.
  factory KeyboardToolbarItem.privateMode(
    LayeredKeyboardController controller, {
    String? semanticLabel,
  }) => _PrivateModeToolbarItem(controller, semanticLabel: semanticLabel);

  /// Spoken name of the button.
  ///
  /// Defaults to [label], and for the [KeyboardToolbarItem.privateMode] item
  /// to [KeyboardStrings.privateMode].
  final String? semanticLabel;

  /// Icon shown instead of [label].
  final IconData? icon;

  /// Text shown when [icon] is `null`.
  final String? label;

  /// Keyboard action dispatched on press.
  final KeyboardAction? action;

  /// Callback run on press.
  final VoidCallback? onPressed;

  /// Whether the button can be pressed.
  final bool isEnabled;

  /// Whether the button is highlighted, for example while recording.
  final bool isSelected;

  /// Whether the button has a fill also at rest, and the accent color while
  /// [isSelected].
  ///
  /// Keep it for the one main action of the toolbar, such as voice input. The
  /// fill only stands out while the buttons beside it have none.
  final bool isProminent;

  /// How filled the icon glyph is, 0 (outline) to 1 (solid), on the
  /// Material Symbols fill axis. 0 by default; only [icon] buttons
  /// are affected.
  final double fill;
}

/// The item behind [KeyboardToolbarItem.privateMode].
///
/// Its [KeyboardToolbarItem.isEnabled] and [KeyboardToolbarItem.isSelected]
/// follow the controller it was made for, so the button the toolbar rebuilds
/// on every controller change shows the state of that moment however long
/// ago the host built the item.
@immutable
final class _PrivateModeToolbarItem extends KeyboardToolbarItem {
  /// Creates the item for [controller].
  _PrivateModeToolbarItem(this.controller, {super.semanticLabel})
    : super(
        icon: KeyboardIcons.privateMode,
        onPressed: () {
          if (!controller.isFieldPrivate) {
            controller.isPrivateModeOn = !controller.isPrivateModeOn;
          }
        },
      );

  /// The controller whose private state this item shows and switches.
  final LayeredKeyboardController controller;

  @override
  bool get isEnabled => !controller.isFieldPrivate;

  @override
  bool get isSelected => controller.isPrivate;

  /// Filled with the accent while private, so the on state reads at a
  /// glance and never looks like the neighbouring buttons.
  @override
  bool get isProminent => controller.isPrivate;

  /// The masks solidify while private and stay outline otherwise.
  @override
  double get fill => controller.isPrivate ? 1 : 0;
}

/// A single compact strip of layout [tabs] and button [items] above the keys.
///
/// Pass it to `LayeredKeyboard.toolbar`. Tabs scroll sideways when they do not
/// fit, and the buttons stay at the trailing edge.
///
/// Tabs and items are plain values, so rebuild the toolbar to change their state:
///
/// ```dart
/// toolbar: ValueListenableBuilder<UndoHistoryValue>(
///   valueListenable: undoController,
///   builder: (context, history, _) => KeyboardToolbar(
///     items: [
///       KeyboardToolbarItem(
///         semanticLabel: 'Undo',
///         icon: KeyboardIcons.undo,
///         action: const KeyboardAction.undo(),
///         isEnabled: history.canUndo,
///       ),
///     ],
///   ),
/// ),
/// ```
final class KeyboardToolbar extends StatelessWidget {
  /// Creates a toolbar. It must be below a `LayeredKeyboard` or
  /// `LayeredKeyboardOverlay`.
  const KeyboardToolbar({
    super.key,
    this.tabs = const [],
    this.leadingItems = const [],
    this.items = const [],
    this.trailingItems = const [],
    this.height = defaultHeight,
  });

  /// Height that the suggestion strip shares.
  static const double defaultHeight = keyboardBarHeight;

  /// Layout tabs at the leading edge.
  final List<KeyboardToolbarTab> tabs;

  /// Buttons before the tabs, at the far leading edge.
  ///
  /// For the one button that stays in the same place when a panel
  /// replaces the toolbar, such as a menu button where the panel's
  /// close button will be.
  final List<KeyboardToolbarItem> leadingItems;

  /// Buttons in the middle, between the permanent ends.
  ///
  /// Spread evenly across the width with the ends when there are no
  /// [tabs], in a trailing cluster after the tabs when there are.
  /// While suggestions show, the strip takes the whole bar instead.
  final List<KeyboardToolbarItem> items;

  /// Buttons after [items], at the far trailing edge.
  final List<KeyboardToolbarItem> trailingItems;

  /// Height of the strip. It shrinks with the keyboard on narrow screens but
  /// never grows, to leave the room to the keys.
  final double height;

  @override
  Widget build(BuildContext context) {
    final controller = LayeredKeyboardScope.of(context).controller;

    return LayoutBuilder(
      builder: (context, constraints) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => KeyboardBar(
          height: height,
          children: [
            if (tabs.isNotEmpty) ...[
              // Content-sized leading, not flex: a loose Flexible here
              // would be allocated a share of the free space it does not
              // use, and the share is not redistributed, leaving dead
              // space before the trailing items.
              if (leadingItems.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in leadingItems)
                      KeyboardToolbarButton(item: item, controller: controller),
                  ],
                ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [for (final tab in tabs) _tab(controller, tab)],
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.6,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  // Keeps the last button, usually voice input, in view.
                  reverse: true,
                  child: Row(
                    children: [
                      for (final item in items)
                        KeyboardToolbarButton(
                          item: item,
                          controller: controller,
                        ),
                    ],
                  ),
                ),
              ),
              for (final item in trailingItems)
                KeyboardToolbarButton(item: item, controller: controller),
            ] else if (leadingItems.isNotEmpty ||
                items.isNotEmpty ||
                trailingItems.isNotEmpty)
              // No tabs: every button gets an equal share of the width,
              // left to right.
              Expanded(
                child: Row(
                  children: [
                    for (final item in [
                      ...leadingItems,
                      ...items,
                      ...trailingItems,
                    ])
                      Expanded(
                        child: Center(
                          child: KeyboardToolbarButton(
                            item: item,
                            controller: controller,
                          ),
                        ),
                      ),
                  ],
                ),
              )
            else
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ),
    );
  }

  /// Builds the bar with [center] between the permanent ends:
  /// [leadingItems] at the far left, [trailingItems] at the far right,
  /// and [center] in between, for hosts that build their own bar
  /// around a center widget.
  @internal
  Widget withCenter({
    required LayeredKeyboardController controller,
    required Widget center,
  }) {
    return KeyboardBar(
      height: height,
      children: [
        for (final item in leadingItems)
          KeyboardToolbarButton(item: item, controller: controller),
        Expanded(child: center),
        for (final item in trailingItems)
          KeyboardToolbarButton(item: item, controller: controller),
      ],
    );
  }

  Widget _tab(LayeredKeyboardController controller, KeyboardToolbarTab tab) {
    final keymap = tab.keymap;
    final layerName = tab.layerName;
    // Keymaps with builders are not equal once rebuilt, so the name counts.
    final isShown =
        keymap != null &&
        (identical(controller.keymap, keymap) ||
            controller.keymap.name == keymap.name);
    final selected = keymap != null
        ? isShown
        : controller.baseLayerName == layerName;
    final enabled =
        keymap != null ||
        (layerName != null && controller.keymap.layer(layerName) != null);

    return KeyboardBarButton(
      semanticLabel:
          tab.semanticLabel ?? tab.label ?? layerName ?? keymap!.name,
      icon: tab.icon,
      label: tab.label,
      isSelected: selected,
      isEnabled: enabled,
      onPressed: () {
        if (keymap == null) {
          controller.switchLayer(layerName!);
        } else if (isShown) {
          controller.switchLayer(keymap.defaultLayerName);
        } else {
          controller.keymap = keymap;
        }
      },
    );
  }
}

/// The button of a [KeyboardToolbarItem].
@internal
class KeyboardToolbarButton extends StatelessWidget {
  /// Creates the button of [item], whose action goes to [controller].
  const KeyboardToolbarButton({
    super.key,
    required this.item,
    required this.controller,
  });

  /// What the button shows and does.
  final KeyboardToolbarItem item;

  /// Gets the action of [item].
  final LayeredKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final strings = LayeredKeyboardScope.of(context).strings;
    final semanticLabel =
        item.semanticLabel ??
        (item is _PrivateModeToolbarItem ? strings.privateMode : item.label);
    final key = KeyBinding(
      action: item.action ?? const KeyboardAction.noop(),
      semanticLabel: semanticLabel,
    );
    final customAction = item.action;
    return KeyboardBarFeedbackScope(
      feedbackKey: key,
      child: KeyboardBarButton(
        semanticLabel: semanticLabel ?? '',
        icon:
            item.icon ??
            (customAction is CustomAction ? customAction.icon : null),
        label:
            item.label ??
            (customAction is CustomAction
                ? (customAction.label ?? customAction.semanticLabel)
                : null),
        isSelected: item.isSelected,
        isProminent: item.isProminent,
        fill: item.fill,
        isEnabled: item.isEnabled,
        onPressed:
            item.onPressed ??
            () => KeyboardRuntime.of(controller).tapBinding(key),
      ),
    );
  }
}
