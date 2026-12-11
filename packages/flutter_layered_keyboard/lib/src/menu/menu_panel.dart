import 'dart:async';

import 'package:flutter/widgets.dart';

import '../clipboard/clipboard_panel.dart';
import '../emoji/emoji_panel.dart';
import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../text_editing/text_editing_panel.dart';
import '../theme/theme_panel.dart';
import '../widgets/key_motion.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';

/// A menu of everything the keyboard can open or do, like the features
/// menu of Gboard.
///
/// Register it yourself with [panels]; the keyboard does not add it:
///
/// ```dart
/// // Keep the map out of `build`, with the panels it opens.
/// final panels = {
///   ...MenuPanel.panels(),
///   ...ClipboardPanel.panels(controller: clipboard),
///   ...TextEditingPanel.panels(),
/// };
///
/// LayeredKeyboard(
///   controller: controller,
///   panels: panels,
///   toolbar: KeyboardToolbar(
///     items: [
///       KeyboardToolbarItem(
///         semanticLabel: 'Menu',
///         icon: KeyboardIcons.gridView,
///         action: const KeyboardAction.openPanel(MenuPanel.defaultPanelId),
///       ),
///     ],
///   ),
/// )
/// ```
///
/// Emoji, Clipboard, Text editing and Appearance open their panels in
/// place of this menu, which a host registers the same way. Closing one
/// returns to the keyboard, not to this menu; a panel may still open
/// its own panels over itself, such as emoji search over emoji.
/// Opening one that is not registered does nothing. Undo and Redo
/// dispatch their actions, and Private mode
/// toggles the keyboard controller's switch. One-handed, Resize,
/// Floating have no keyboard behaviour yet, so their
/// items are shown dimmed and disabled until they do. The items are
/// split over pages that swipe sideways, like Gboard's, with dots
/// under them.
class MenuPanel extends StatefulWidget {
  /// Creates a menu panel.
  const MenuPanel({super.key, required this.panelContext});

  /// Builds a ready-to-register panel map holding [MenuPanel].
  static Map<String, KeyboardPanel> panels() {
    return {
      defaultPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Menu',
        builder: (context, panelContext) =>
            MenuPanel(panelContext: panelContext),
      ),
    };
  }

  /// Default panel id for the menu panel.
  static const String defaultPanelId = 'menu';

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  @override
  State<MenuPanel> createState() => _MenuPanelState();
}

class _MenuPanelState extends State<MenuPanel> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _performFeedback(BuildContext context) {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: KeyBinding(action: KeyboardAction.character('')),
      ),
    );
  }

  /// Dispatches [action] to the keyboard, as a key press would.
  void _dispatch(BuildContext context, KeyboardAction action) {
    _performFeedback(context);
    widget.panelContext.controller.tapKey(
      KeyBinding(action: action, label: ''),
    );
  }

  /// Opens the panel [panelId] in place of this menu, so closing it
  /// returns to the keyboard instead of reopening the menu.
  void _openPanel(BuildContext context, String panelId) {
    _performFeedback(context);
    widget.panelContext.controller.replaceTopPanel(panelId);
  }

  /// Turns to page [page], as a tap on its dot does.
  void _goToPage(int page) {
    if (page == _page) return;
    _performFeedback(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(page);
    } else {
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  /// Turns private mode on or off, unless the field asked for it.
  void _togglePrivate(BuildContext context) {
    final controller = widget.panelContext.controller;
    if (controller.isFieldPrivate) return;
    _performFeedback(context);
    controller.isPrivateModeOn = !controller.isPrivateModeOn;
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final strings = panel.strings;
    final scale = panel.scaleFactor;
    final controller = panel.controller;

    return ColoredBox(
      color: theme.backgroundColor,
      child: Column(
        children: [
          KeyboardPanelHeader(
            backIcon: KeyboardIcons.close,
            backSemanticLabel: strings.closeMenu,
            onBack: panel.close,
            title: strings.menu,
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final isFieldPrivate = controller.isFieldPrivate;
                // What works first, in the order it is reached for:
                // the panels, undo and redo, then the switch. What the
                // keyboard cannot do yet comes last, on the next page.
                final items = <_MenuItemData>[
                  _MenuItemData(
                    icon: KeyboardIcons.emojiEmotions,
                    label: strings.emoji,
                    hasSubmenu: true,
                    onPressed: () =>
                        _openPanel(context, EmojiPanel.defaultPanelId),
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.assignment,
                    label: strings.clipboard,
                    hasSubmenu: true,
                    onPressed: () =>
                        _openPanel(context, ClipboardPanel.defaultPanelId),
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.textFields,
                    label: strings.textEditing,
                    hasSubmenu: true,
                    onPressed: () =>
                        _openPanel(context, TextEditingPanel.defaultPanelId),
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.privateMode,
                    label: strings.privateMode,
                    isSelected: controller.isPrivate,
                    isEnabled: !isFieldPrivate,
                    // The masks solidify while private.
                    fill: controller.isPrivate ? 1 : 0,
                    onPressed: () => _togglePrivate(context),
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.undo,
                    label: strings.undo,
                    onPressed: () =>
                        _dispatch(context, const KeyboardAction.undo()),
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.redo,
                    label: strings.redo,
                    onPressed: () =>
                        _dispatch(context, const KeyboardAction.redo()),
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.stayCurrentPortrait,
                    label: strings.oneHanded,
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.cropFree,
                    label: strings.resize,
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.pictureInPictureAlt,
                    label: strings.floating,
                  ),
                  _MenuItemData(
                    icon: KeyboardIcons.palette,
                    label: strings.appearance,
                    hasSubmenu: true,
                    onPressed: () =>
                        _openPanel(context, AppearancePanel.defaultPanelId),
                  ),
                ];
                // Six items a page, swiped sideways like Gboard's, with
                // dots under the pages.
                const perPage = 6;
                final pages = <List<_MenuItemData>>[
                  for (var i = 0; i < items.length; i += perPage)
                    items.sublist(
                      i,
                      i + perPage > items.length ? items.length : i + perPage,
                    ),
                ];
                Widget pageOf(List<_MenuItemData> pageItems) {
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      // Rows shrink to the height the panel actually
                      // has, so a short keyboard cuts nothing: three
                      // rows of the usual height may not fit under the
                      // header and the dots.
                      final spacing = 10.0 * scale;
                      final rows = (pageItems.length + 1) ~/ 2;
                      final available =
                          constraints.maxHeight -
                          16.0 * scale -
                          spacing * (rows - 1);
                      final extent = available / rows;
                      final rowExtent = extent < 40.0 * scale
                          ? 40.0 * scale
                          : extent > 56.0 * scale
                          ? 56.0 * scale
                          : extent;
                      return GridView.builder(
                        primary: false,
                        // Rows shrink to fit above; a page too tall
                        // even then scrolls instead of cutting its
                        // last row off.
                        padding: EdgeInsets.fromLTRB(
                          12.0 * scale,
                          12.0 * scale,
                          12.0 * scale,
                          4.0 * scale,
                        ),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          mainAxisExtent: rowExtent,
                        ),
                        itemCount: pageItems.length,
                        itemBuilder: (context, index) {
                          final item = pageItems[index];
                          return _MenuItem(
                            key: ValueKey('menu-item-${item.label}'),
                            icon: item.icon,
                            label: item.label,
                            hasSubmenu: item.hasSubmenu,
                            isSelected: item.isSelected,
                            isEnabled: item.isEnabled,
                            fill: item.fill,
                            onPressed: item.onPressed,
                          );
                        },
                      );
                    },
                  );
                }

                return Column(
                  children: [
                    Expanded(
                      child: PageView(
                        key: const ValueKey('menu-panel-pages'),
                        controller: _pageController,
                        onPageChanged: (page) => setState(() => _page = page),
                        children: [for (final page in pages) pageOf(page)],
                      ),
                    ),
                    if (pages.length > 1)
                      Padding(
                        padding: EdgeInsets.only(bottom: 8.0 * scale),
                        child: AnimatedBuilder(
                          animation: _pageController,
                          builder: (context, _) {
                            // The dot of the page being turned to
                            // widens as the page turns, so the change
                            // is one motion, not a jump at the end.
                            final page = _pageController.hasClients
                                ? (_pageController.page ?? _page.toDouble())
                                : _page.toDouble();
                            final current = page.round().clamp(
                              0,
                              pages.length - 1,
                            );
                            final snap = MediaQuery.disableAnimationsOf(
                              context,
                            );
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var i = 0; i < pages.length; i++)
                                  _PageDot(
                                    key: ValueKey('menu-page-dot-$i'),
                                    page: i,
                                    isCurrent: i == current,
                                    activation: snap
                                        ? (i == current ? 1.0 : 0.0)
                                        : (1 - (page - i).abs()).clamp(
                                            0.0,
                                            1.0,
                                          ),
                                    scale: scale,
                                    enableFocusNavigation:
                                        LayeredKeyboardScope.of(
                                          context,
                                        ).enableFocusNavigation,
                                    onPressed: () => _goToPage(i),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One dot under the menu pages: a small button that turns to its
/// page, so a D-pad can reach pages whose items are not built yet.
class _PageDot extends StatefulWidget {
  const _PageDot({
    super.key,
    required this.page,
    required this.isCurrent,
    required this.activation,
    required this.scale,
    required this.enableFocusNavigation,
    required this.onPressed,
  });

  /// Zero-based page this dot turns to.
  final int page;

  /// Whether the menu is showing this page.
  final bool isCurrent;

  /// How much of the way from the neighbouring page to this one the
  /// menu is, from 0 to 1. Widens and brightens the dot.
  final double activation;

  /// The keyboard's scale.
  final double scale;

  /// Whether a remote can focus the dot.
  final bool enableFocusNavigation;

  /// Called when the dot is pressed.
  final VoidCallback onPressed;

  @override
  State<_PageDot> createState() => _PageDotState();
}

class _PageDotState extends State<_PageDot> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final theme = LayeredKeyboardScope.of(context).theme;
    final scale = widget.scale;
    Widget dot = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onPressed,
      child: SizedBox(
        width: 32.0 * scale,
        height: 24.0 * scale,
        child: Center(
          child: Container(
            key: ValueKey('menu-page-dot-visual-${widget.page}'),
            width: (8.0 + 14.0 * widget.activation) * scale,
            height: 8.0 * scale,
            decoration: BoxDecoration(
              color: theme.textColor.withValues(
                alpha: 0.35 + 0.55 * widget.activation,
              ),
              borderRadius: BorderRadius.circular(4.0 * scale),
              border: _isFocused
                  ? Border.all(color: theme.textColor, width: 2.0 * scale)
                  : null,
            ),
          ),
        ),
      ),
    );

    if (widget.enableFocusNavigation) {
      dot = FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed(),
          ),
        },
        child: dot,
      );
    }

    return Semantics(
      button: true,
      selected: widget.isCurrent,
      label:
          '${LayeredKeyboardScope.of(context).strings.page} ${widget.page + 1}',
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: dot,
    );
  }
}

/// What one menu row shows and does. A null [onPressed] is a feature
/// the keyboard does not have yet, shown dimmed and disabled.
class _MenuItemData {
  _MenuItemData({
    required this.icon,
    required this.label,
    this.hasSubmenu = false,
    this.isSelected = false,
    this.isEnabled = true,
    this.fill = 0,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool hasSubmenu;
  final bool isSelected;
  final bool isEnabled;

  /// How filled the icon glyph is, 0 (outline) to 1 (solid).
  final double fill;
  final VoidCallback? onPressed;
}

/// One row of the menu: a pill with an icon, a label, and a chevron
/// when it opens a panel of its own. It answers a press and a mouse
/// like a key.
class _MenuItem extends StatefulWidget {
  const _MenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.hasSubmenu = false,
    this.isSelected = false,
    this.isEnabled = true,
    this.fill = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool hasSubmenu;
  final bool isSelected;
  final bool isEnabled;

  /// How filled the icon glyph is, 0 (outline) to 1 (solid).
  final double fill;

  @override
  State<_MenuItem> createState() => _MenuItemState();
}

class _MenuItemState extends State<_MenuItem> {
  static const KeyBinding _key = KeyBinding(action: KeyboardAction.noop());

  bool _isPressed = false;
  bool _isHovered = false;
  bool _isFocused = false;
  Timer? _releaseTimer;

  bool get _isEnabled => widget.isEnabled && widget.onPressed != null;

  void _press() {
    if (!_isEnabled) return;
    _releaseTimer?.cancel();
    setState(() => _isPressed = true);
    widget.onPressed!();
  }

  void _release() {
    _releaseTimer?.cancel();
    _releaseTimer = Timer(const Duration(milliseconds: 60), () {
      if (mounted) setState(() => _isPressed = false);
    });
  }

  void _setHovered(bool value) {
    if (mounted && value != _isHovered) setState(() => _isHovered = value);
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = scope.theme;
    final scale = scope.scaleFactor;
    final isStill = MediaQuery.disableAnimationsOf(context);
    final rest = theme.actionKeyColor ?? theme.keyColor;
    final Color color;
    if (_isPressed && _isEnabled) {
      color = theme.keyPressedColor;
    } else if (widget.isSelected) {
      // Solid accent, not a tint: a switched-on row (private mode is
      // the one that selects) must read at a glance.
      color = theme.primaryKeyColor ?? theme.keyPressedColor;
    } else if (_isHovered && _isEnabled) {
      color = Color.alphaBlend(theme.textColor.withValues(alpha: 0.08), rest);
    } else {
      color = rest;
    }
    final foreground = widget.isSelected
        ? (theme.primaryKeyTextColor ?? theme.textColor).withValues(
            alpha: _isEnabled ? 1 : 0.4,
          )
        : _isEnabled
        ? theme.actionIconColor ?? theme.textColor
        : theme.textColor.withValues(alpha: 0.4);

    Widget item = KeyMotion(
      definition: _key,
      isEnabled: scope.enableKeyPressAnimation && !isStill,
      isPressed: _isPressed,
      slide: 0,
      depth: 1.5 * scale,
      builder: (context, _) => AnimatedContainer(
        duration: _isPressed || isStill
            ? Duration.zero
            : const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(28.0 * scale),
          border: Border.all(
            color: _isFocused
                ? (theme.focus?.border ??
                          BorderSide(color: theme.textColor, width: 2 * scale))
                      .color
                : const Color(0x00000000),
            width: 2.0 * scale,
          ),
        ),
        padding: EdgeInsets.symmetric(horizontal: 16.0 * scale),
        child: Row(
          children: [
            Icon(
              scope.resolveIcon(widget.icon),
              size: 24.0 * scale,
              color: foreground,
              fill: widget.fill,
            ),
            SizedBox(width: 12.0 * scale),
            Expanded(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontSize: 15.0 * scale,
                  fontWeight: widget.isSelected ? FontWeight.w600 : null,
                ),
              ),
            ),
            if (widget.hasSubmenu)
              Icon(
                scope.resolveIcon(KeyboardIcons.chevronRight),
                size: 20.0 * scale,
                color: foreground,
              )
            else if (widget.isSelected)
              Icon(
                scope.resolveIcon(KeyboardIcons.done),
                size: 20.0 * scale,
                color: foreground,
              ),
          ],
        ),
      ),
    );

    item = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      child: item,
    );

    if (scope.enableFocusNavigation) {
      item = FocusableActionDetector(
        enabled: _isEnabled,
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _press(),
          ),
        },
        child: item,
      );
    }

    return Semantics(
      button: true,
      enabled: _isEnabled,
      selected: widget.isSelected,
      label: widget.label,
      excludeSemantics: true,
      onTap: _isEnabled ? _press : null,
      child: MouseRegion(
        cursor: _isEnabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: item,
      ),
    );
  }
}
