import 'dart:async';

import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'keyboard_theme.dart';
import 'keyboard_themes.dart';

/// One choice in a [ThemePanel]: a [name] and the [theme] it applies.
@immutable
class KeyboardThemeOption {
  /// Creates a theme option.
  const KeyboardThemeOption(this.name, this.theme);

  /// The built-in themes, Material first.
  static const List<KeyboardThemeOption> builtIns = [
    KeyboardThemeOption('Material Light', KeyboardThemes.materialLight),
    KeyboardThemeOption('Material Dark', KeyboardThemes.materialDark),
    KeyboardThemeOption('iOS Light', KeyboardThemes.iosLight),
    KeyboardThemeOption('iOS Dark', KeyboardThemes.iosDark),
    KeyboardThemeOption('Windows Light', KeyboardThemes.windowsLight),
    KeyboardThemeOption('Windows Dark', KeyboardThemes.windowsDark),
  ];

  /// What the option is called, shown beside its preview.
  final String name;

  /// The theme tapping the option applies.
  final KeyboardTheme theme;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardThemeOption &&
          other.name == name &&
          other.theme == theme;

  @override
  int get hashCode => Object.hash(name, theme);
}

/// A picker of keyboard themes, opened in place of the keys like the
/// clipboard and emoji panels.
///
/// The keyboard is short, so the themes are paged like the menu's items:
/// two per page, side by side, swiped sideways, with dots under the
/// pages. Each card previews its theme as a little keyboard in its own
/// colors, its name overlaid at the preview's foot, like Gboard's theme
/// picker. Tapping a card calls the `onThemeSelected` given to [panels]
/// with that card's theme and leaves the panel open, so the change can
/// be seen on the keyboard around the panel; closing the panel returns
/// to the keyboard. The card whose colors the keyboard currently shows
/// is outlined and checked.
///
/// Register it like the other panels, and open it from a key or toolbar
/// item with `KeyboardAction.openPanel(ThemePanel.defaultPanelId)` —
/// the menu's Theme item does exactly that:
///
/// ```dart
/// final panels = {
///   ...MenuPanel.panels(),
///   ...ThemePanel.panels(
///     onThemeSelected: (theme) => setState(() => keyboardTheme = theme),
///   ),
/// };
///
/// LayeredKeyboard(
///   controller: controller,
///   theme: keyboardTheme,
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
/// [options] defaults to the built-in themes; pass your own to offer
/// themes derived from the app's colors or a seed instead.
class ThemePanel extends StatefulWidget {
  /// Creates a theme panel.
  const ThemePanel({
    super.key,
    required this.panelContext,
    required this.onThemeSelected,
    this.options = KeyboardThemeOption.builtIns,
  });

  /// Builds a ready-to-register panel map holding [ThemePanel].
  static Map<String, KeyboardPanel> panels({
    required ValueChanged<KeyboardTheme> onThemeSelected,
    List<KeyboardThemeOption> options = KeyboardThemeOption.builtIns,
  }) {
    return {
      defaultPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Theme',
        builder: (context, panelContext) => ThemePanel(
          panelContext: panelContext,
          onThemeSelected: onThemeSelected,
          options: options,
        ),
      ),
    };
  }

  /// Default panel id for the theme panel.
  static const String defaultPanelId = 'theme';

  /// How many themes a page shows, side by side.
  static const int themesPerPage = 2;

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Called with the tapped option's theme.
  final ValueChanged<KeyboardTheme> onThemeSelected;

  /// The themes to offer, in the order they are shown.
  final List<KeyboardThemeOption> options;

  @override
  State<ThemePanel> createState() => _ThemePanelState();
}

class _ThemePanelState extends State<ThemePanel> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Turns to page [page], as a tap on its dot does.
  void _goToPage(int page) {
    if (page == _page) return;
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

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final options = widget.options;

    final pages = <List<KeyboardThemeOption>>[
      for (var i = 0; i < options.length; i += ThemePanel.themesPerPage)
        options.sublist(
          i,
          i + ThemePanel.themesPerPage > options.length
              ? options.length
              : i + ThemePanel.themesPerPage,
        ),
    ];

    Widget pageOf(List<KeyboardThemeOption> pageOptions) {
      // Two cards side by side, like Gboard's theme grid: the pair
      // shares the page's full height, so each preview is a tall little
      // keyboard rather than three crushed rows. A short last page
      // keeps its empty cell empty, so its card keeps the size of the
      // full pages' cards.
      Widget cell(KeyboardThemeOption? option) => Expanded(
        child: option == null
            ? const SizedBox.shrink()
            : _ThemeOptionCard(
                key: ValueKey('theme-option-${option.name}'),
                option: option,
                isSelected: _sameColors(option.theme, theme),
                scale: scale,
                onSelected: () => widget.onThemeSelected(option.theme),
              ),
      );

      return Padding(
        padding: EdgeInsets.fromLTRB(
          12.0 * scale,
          12.0 * scale,
          12.0 * scale,
          4.0 * scale,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cell(pageOptions.isNotEmpty ? pageOptions[0] : null),
            SizedBox(width: 10.0 * scale),
            cell(pageOptions.length > 1 ? pageOptions[1] : null),
          ],
        ),
      );
    }

    return ColoredBox(
      color: theme.backgroundColor,
      child: Column(
        children: [
          KeyboardPanelHeader(
            backIcon: KeyboardIcons.close,
            backSemanticLabel: 'Close themes',
            onBack: panel.close,
            title: 'Theme',
          ),
          Expanded(
            child: PageView(
              key: const ValueKey('theme-panel-pages'),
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
                  // The dot of the page being turned to widens as the
                  // page turns, so the change is one motion, as in the
                  // menu.
                  final page = _pageController.hasClients
                      ? (_pageController.page ?? _page.toDouble())
                      : _page.toDouble();
                  final current = page.round().clamp(0, pages.length - 1);
                  final snap = MediaQuery.disableAnimationsOf(context);
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        _ThemePageDot(
                          key: ValueKey('theme-page-dot-$i'),
                          page: i,
                          isCurrent: i == current,
                          activation: snap
                              ? (i == current ? 1.0 : 0.0)
                              : (1 - (page - i).abs()).clamp(0.0, 1.0),
                          scale: scale,
                          enableFocusNavigation: LayeredKeyboardScope.of(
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
      ),
    );
  }

  /// Whether two themes show the same colors.
  ///
  /// The keyboard's theme reaches a panel scaled for the width, which
  /// changes its spacing and elevation but never its colors, so colors
  /// are what an option is matched by.
  static bool _sameColors(KeyboardTheme a, KeyboardTheme b) =>
      a.backgroundColor == b.backgroundColor &&
      a.keyColor == b.keyColor &&
      a.textColor == b.textColor &&
      a.primaryKeyColor == b.primaryKeyColor;
}

/// One dot under the theme pages: a small button that turns to its
/// page, so a D-pad can reach pages a finger would swipe to.
class _ThemePageDot extends StatefulWidget {
  const _ThemePageDot({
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

  /// Whether a remote can focus the dot.
  final bool enableFocusNavigation;

  /// Called when the dot is pressed.
  final VoidCallback onPressed;

  /// Whether this dot's page is the one showing.
  final bool isCurrent;

  /// How much of the way from the neighbouring page to this one the
  /// page view is, from 0 to 1. Widens and brightens the dot.
  final double activation;

  /// The keyboard's scale.
  final double scale;

  @override
  State<_ThemePageDot> createState() => _ThemePageDotState();
}

class _ThemePageDotState extends State<_ThemePageDot> {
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
            key: ValueKey('theme-page-dot-visual-${widget.page}'),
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
      label: 'Page ${widget.page + 1}',
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: dot,
    );
  }
}

/// One card of the theme pager: a preview strip in its theme's colors,
/// its name, and a check while it is the theme the keyboard shows. It
/// answers a press and a mouse like a key.
class _ThemeOptionCard extends StatefulWidget {
  const _ThemeOptionCard({
    super.key,
    required this.option,
    required this.isSelected,
    required this.scale,
    required this.onSelected,
  });

  /// The theme this card offers.
  final KeyboardThemeOption option;

  /// Whether this card's theme is the one the keyboard shows.
  final bool isSelected;

  /// The keyboard's scale.
  final double scale;

  /// Called when the card is pressed.
  final VoidCallback onSelected;

  @override
  State<_ThemeOptionCard> createState() => _ThemeOptionCardState();
}

class _ThemeOptionCardState extends State<_ThemeOptionCard> {
  static const KeyBinding _key = KeyBinding(action: KeyboardAction.noop());

  bool _isPressed = false;
  bool _isHovered = false;
  bool _isFocused = false;
  Timer? _releaseTimer;

  void _select() {
    if (_isPressed) return;
    _releaseTimer?.cancel();
    setState(() => _isPressed = true);
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(KeyboardFeedbackType.press, key: _key),
    );
    widget.onSelected();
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
    final scale = widget.scale;
    final option = widget.option;
    final optionTheme = option.theme;

    final borderColor = _isFocused
        ? (theme.focus?.border ??
                  BorderSide(color: theme.textColor, width: 2.0 * scale))
              .color
        : widget.isSelected
        ? (theme.primaryKeyColor ?? theme.textColor)
        : const Color(0x00000000);

    Widget card = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _select,
      child: AnimatedContainer(
        duration: _isPressed || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.0 * scale),
          border: Border.all(color: borderColor, width: 2.5 * scale),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10.0 * scale),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _ThemePreview(
                theme: optionTheme,
                scale: scale,
                name: option.name,
                isPressed: _isPressed,
                isHovered: _isHovered,
              ),
              if (widget.isSelected)
                Positioned(
                  top: 8.0 * scale,
                  right: 8.0 * scale,
                  child: Container(
                    width: 20.0 * scale,
                    height: 20.0 * scale,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          optionTheme.primaryKeyColor ??
                          optionTheme.keyPressedColor,
                    ),
                    child: Icon(
                      KeyboardIcons.done,
                      size: 13.0 * scale,
                      color:
                          optionTheme.primaryKeyTextColor ??
                          optionTheme.textColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (scope.enableFocusNavigation) {
      card = FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _select(),
          ),
        },
        child: card,
      );
    }

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: option.name,
      excludeSemantics: true,
      onTap: _select,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: card,
      ),
    );
  }
}

/// A little keyboard painted in a theme's own colors, filling its
/// card: three rows of keycaps, the last with an action key and a
/// primary key, so the character, action and Enter colors can be told
/// apart at a glance, with the theme's [name] overlaid at the foot of
/// the plate, as in Gboard's picker. While pressed or hovered the caps
/// take the theme's pressed or hover colors, as the real keys do.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({
    required this.theme,
    required this.scale,
    required this.name,
    this.isPressed = false,
    this.isHovered = false,
  });

  /// The theme whose colors the keyboard shows.
  final KeyboardTheme theme;

  /// The keyboard's scale.
  final double scale;

  /// The theme's name, overlaid at the foot of the plate.
  final String name;

  /// Whether the card is pressed, showing its pressed colors.
  final bool isPressed;

  /// Whether the card is hovered, showing its hover color.
  final bool isHovered;

  @override
  Widget build(BuildContext context) {
    Widget cap(Color color, {int flex = 1}) => Expanded(
      flex: flex,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4.0 * scale),
        ),
      ),
    );

    final key = isPressed
        ? theme.keyPressedColor
        : isHovered
        ? (theme.hoverColor ?? theme.keyColor)
        : theme.keyColor;
    final action = isPressed
        ? (theme.actionKeyPressedColor ?? theme.keyPressedColor)
        : (theme.actionKeyColor ?? theme.keyPressedColor);
    final primary = isPressed
        ? (theme.primaryKeyPressedColor ??
              theme.primaryKeyColor ??
              theme.keyPressedColor)
        : (theme.primaryKeyColor ?? theme.keyPressedColor);

    List<Widget> keyRow(int count, Color color) => [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) SizedBox(width: 4.0 * scale),
        cap(color),
      ],
    ];

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(10.0 * scale),
      ),
      padding: EdgeInsets.all(8.0 * scale),
      child: Stack(
        children: [
          Column(
            children: [
              Expanded(child: Row(children: keyRow(5, key))),
              SizedBox(height: 5.0 * scale),
              Expanded(child: Row(children: keyRow(4, key))),
              SizedBox(height: 5.0 * scale),
              Expanded(
                child: Row(
                  children: [
                    cap(action),
                    SizedBox(width: 4.0 * scale),
                    cap(key, flex: 3),
                    SizedBox(width: 4.0 * scale),
                    cap(primary, flex: 2),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            left: 5.0 * scale,
            bottom: 2.0 * scale,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.textColor,
                fontSize: 11.0 * scale,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
