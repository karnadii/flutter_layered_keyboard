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

/// One choice in the appearance panel's Themes tab: a [name] and the
/// [theme] it applies.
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

  /// What the option is called, shown on its preview.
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

/// One choice in the appearance panel's Fonts tab: a [name] and the
/// [textStyle] key labels are lettered with.
@immutable
class KeyboardFontOption {
  /// Creates a font option from a [TextStyle] (its family and weight).
  const KeyboardFontOption(this.name, this.textStyle);

  /// The ambient font, whatever the app's theme uses.
  const KeyboardFontOption.system() : name = 'System default', textStyle = null;

  /// What the option is called, shown above its preview.
  final String name;

  /// The style to merge into the keyboard theme's key text style, or
  /// null for the ambient font.
  final TextStyle? textStyle;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardFontOption &&
          other.name == name &&
          other.textStyle == textStyle;

  @override
  int get hashCode => Object.hash(name, textStyle);
}

/// One choice in the appearance panel's Emoji tab: a [name] and the
/// [fontFamily] emoji glyphs are drawn with.
@immutable
class KeyboardEmojiFontOption {
  /// Creates an emoji font option from a [fontFamily] name.
  const KeyboardEmojiFontOption(this.name, this.fontFamily);

  /// The platform's emoji font.
  const KeyboardEmojiFontOption.system() : name = 'System', fontFamily = null;

  /// What the option is called, shown on its preview.
  final String name;

  /// The emoji font family, or null for the platform's emoji font.
  final String? fontFamily;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardEmojiFontOption &&
          other.name == name &&
          other.fontFamily == fontFamily;

  @override
  int get hashCode => Object.hash(name, fontFamily);
}

/// One choice in the appearance panel's Icons tab: a set of key glyphs
/// drawn from one [fontFamily], or mapped by a [resolver] when the
/// pack's glyphs differ per key from the keyboard's own.
@immutable
class KeyboardIconPack {
  /// Creates an icon pack from a [name], its [fontFamily] and the
  /// [sampleIcons] its preview shows, with an optional [resolver]
  /// for packs whose glyphs are not their font's twins of the
  /// keyboard's.
  const KeyboardIconPack(
    this.name,
    this.fontFamily,
    this.sampleIcons, {
    this.resolver,
  });

  /// The Material Symbols styles: the keyboard's rounded glyphs and
  /// their outlined and sharp twins, which share their codepoints.
  static const List<KeyboardIconPack> builtIns = [
    KeyboardIconPack('Rounded', 'MaterialSymbolsRounded', [
      IconData(
        0xe5d8,
        fontFamily: 'MaterialSymbolsRounded',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe14a,
        fontFamily: 'MaterialSymbolsRounded',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe31b,
        fontFamily: 'MaterialSymbolsRounded',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xea07,
        fontFamily: 'MaterialSymbolsRounded',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xea22,
        fontFamily: 'MaterialSymbolsRounded',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe85d,
        fontFamily: 'MaterialSymbolsRounded',
        fontPackage: 'material_symbols_icons',
      ),
    ]),
    KeyboardIconPack('Outlined', 'MaterialSymbolsOutlined', [
      IconData(
        0xe5d8,
        fontFamily: 'MaterialSymbolsOutlined',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe14a,
        fontFamily: 'MaterialSymbolsOutlined',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe31b,
        fontFamily: 'MaterialSymbolsOutlined',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xea07,
        fontFamily: 'MaterialSymbolsOutlined',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xea22,
        fontFamily: 'MaterialSymbolsOutlined',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe85d,
        fontFamily: 'MaterialSymbolsOutlined',
        fontPackage: 'material_symbols_icons',
      ),
    ]),
    KeyboardIconPack('Sharp', 'MaterialSymbolsSharp', [
      IconData(
        0xe5d8,
        fontFamily: 'MaterialSymbolsSharp',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe14a,
        fontFamily: 'MaterialSymbolsSharp',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe31b,
        fontFamily: 'MaterialSymbolsSharp',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xea07,
        fontFamily: 'MaterialSymbolsSharp',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xea22,
        fontFamily: 'MaterialSymbolsSharp',
        fontPackage: 'material_symbols_icons',
      ),
      IconData(
        0xe85d,
        fontFamily: 'MaterialSymbolsSharp',
        fontPackage: 'material_symbols_icons',
      ),
    ]),
  ];

  /// What the pack is called, shown on its preview.
  final String name;

  /// The font family the pack's glyphs are drawn from.
  final String fontFamily;

  /// Glyphs the pack's preview shows.
  final List<IconData> sampleIcons;

  /// How this pack maps a keyboard glyph to its own, or null to use
  /// the font-family twins of [KeyboardIcons] (see [resolveIcon]).
  ///
  /// A pack drawn from another icon font, or one that replaces
  /// individual glyphs, carries its mapping here: the keyboard asks
  /// it for every key icon it draws, so the same key can show a
  /// different glyph — another codepoint, another font — per pack.
  final KeyboardIconResolver? resolver;

  /// The resolver to draw keys with for this pack: [resolver] when
  /// the pack carries one, else this pack's font-family twins.
  ///
  /// Pass it as the keyboard's `iconResolver` when the pack is
  /// picked; switching packs then needs no keymap rebuild.
  KeyboardIconResolver get resolveIcon =>
      resolver ?? (icon) => KeyboardIcons.inFontFamily(icon, fontFamily);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardIconPack &&
          other.name == name &&
          other.fontFamily == fontFamily;

  @override
  int get hashCode => Object.hash(name, fontFamily);
}

/// The appearance panel: themes, icons, emoji and fonts in one place,
/// like Gboard's and WMKeyboard's appearance screens.
///
/// A row of tabs across the top switches between the four kinds of
/// choice. Each kind is paged like the menu's items — two cards per
/// page, side by side, swiped sideways with dots under the pages —
/// because the keyboard is short. Every card previews its choice (a
/// little keyboard for a theme, glyphs for an icon pack, faces for an
/// emoji font, a pangram for a font) and tapping it calls the matching
/// callback given to [panels] and leaves the panel open, so the change
/// can be seen on the keyboard around the panel. Closing the panel
/// returns to the keyboard. An icon pack applied by swapping the
/// controller's keymap closes the panel instead, as every keymap swap
/// does, showing the restyled keys at once. A tab whose callback the
/// host did not give is shown dimmed and disabled.
///
/// Register it like the other panels, and open it from a key or toolbar
/// item with `KeyboardAction.openPanel(AppearancePanel.defaultPanelId)`
/// — the menu's Appearance item does exactly that:
///
/// ```dart
/// final panels = {
///   ...MenuPanel.panels(),
///   ...AppearancePanel.panels(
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
/// The options default to the built-in themes and icon packs and the
/// system fonts. Pass your own to offer themes derived from the app's
/// colors or a seed, fonts the app bundles, and emoji fonts by family
/// name. Applying an icon pack restyles the keymaps the host builds
/// (see `KeyboardKeymap.withIconFontFamily`); applying a font merges
/// its style into the theme's key text style; applying an emoji font
/// sets the emoji panel's `emojiFontFamily`.
class AppearancePanel extends StatefulWidget {
  /// Creates an appearance panel.
  const AppearancePanel({
    super.key,
    required this.panelContext,
    required this.onThemeSelected,
    this.themeOptions = KeyboardThemeOption.builtIns,
    this.iconPacks = KeyboardIconPack.builtIns,
    this.onIconPackSelected,
    this.selectedIconFontFamily,
    this.fontOptions = const [KeyboardFontOption.system()],
    this.onFontSelected,
    this.selectedFontFamily,
    this.emojiFontOptions = const [KeyboardEmojiFontOption.system()],
    this.onEmojiFontSelected,
    this.selectedEmojiFontFamily,
  });

  /// Builds a ready-to-register panel map holding [AppearancePanel].
  static Map<String, KeyboardPanel> panels({
    required ValueChanged<KeyboardTheme> onThemeSelected,
    List<KeyboardThemeOption> themeOptions = KeyboardThemeOption.builtIns,
    List<KeyboardIconPack> iconPacks = KeyboardIconPack.builtIns,
    ValueChanged<KeyboardIconPack>? onIconPackSelected,
    String? selectedIconFontFamily,
    List<KeyboardFontOption> fontOptions = const [KeyboardFontOption.system()],
    ValueChanged<KeyboardFontOption>? onFontSelected,
    String? selectedFontFamily,
    List<KeyboardEmojiFontOption> emojiFontOptions = const [
      KeyboardEmojiFontOption.system(),
    ],
    ValueChanged<KeyboardEmojiFontOption>? onEmojiFontSelected,
    String? selectedEmojiFontFamily,
  }) {
    return {
      defaultPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Appearance',
        builder: (context, panelContext) => AppearancePanel(
          panelContext: panelContext,
          onThemeSelected: onThemeSelected,
          themeOptions: themeOptions,
          iconPacks: iconPacks,
          onIconPackSelected: onIconPackSelected,
          selectedIconFontFamily: selectedIconFontFamily,
          fontOptions: fontOptions,
          onFontSelected: onFontSelected,
          selectedFontFamily: selectedFontFamily,
          emojiFontOptions: emojiFontOptions,
          onEmojiFontSelected: onEmojiFontSelected,
          selectedEmojiFontFamily: selectedEmojiFontFamily,
        ),
      ),
    };
  }

  /// Default panel id for the appearance panel.
  static const String defaultPanelId = 'appearance';

  /// How many choices a page shows, side by side.
  static const int choicesPerPage = 2;

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Called with the tapped theme.
  final ValueChanged<KeyboardTheme> onThemeSelected;

  /// Themes to offer, in the order they are shown.
  final List<KeyboardThemeOption> themeOptions;

  /// Icon packs to offer, in the order they are shown.
  final List<KeyboardIconPack> iconPacks;

  /// Called with the tapped icon pack, or null to disable the tab.
  final ValueChanged<KeyboardIconPack>? onIconPackSelected;

  /// Font family of the pack the keyboard currently shows, used to
  /// mark its card selected.
  final String? selectedIconFontFamily;

  /// Key fonts to offer, in the order they are shown.
  final List<KeyboardFontOption> fontOptions;

  /// Called with the tapped font, or null to disable the tab.
  final ValueChanged<KeyboardFontOption>? onFontSelected;

  /// Font family of the font key labels currently use, used to mark
  /// its card selected. Null when the ambient font is in use.
  final String? selectedFontFamily;

  /// Emoji fonts to offer, in the order they are shown.
  final List<KeyboardEmojiFontOption> emojiFontOptions;

  /// Called with the tapped emoji font, or null to disable the tab.
  final ValueChanged<KeyboardEmojiFontOption>? onEmojiFontSelected;

  /// Emoji font family glyphs currently use, used to mark its card
  /// selected. Null when the platform's emoji font is in use.
  final String? selectedEmojiFontFamily;

  @override
  State<AppearancePanel> createState() => _AppearancePanelState();
}

/// The theme picker panel, as [AppearancePanel] was first named while
/// it held only themes.
typedef ThemePanel = AppearancePanel;

enum _AppearanceTab { themes, icons, emoji, fonts }

class _AppearancePanelState extends State<AppearancePanel> {
  _AppearanceTab _tab = _AppearanceTab.themes;
  int _page = 0;
  final PageController _themePages = PageController();
  final PageController _iconPages = PageController();
  final PageController _emojiPages = PageController();
  final PageController _fontPages = PageController();

  @override
  void dispose() {
    _themePages.dispose();
    _iconPages.dispose();
    _emojiPages.dispose();
    _fontPages.dispose();
    super.dispose();
  }

  bool _enabled(_AppearanceTab tab) => switch (tab) {
    _AppearanceTab.themes => true,
    _AppearanceTab.icons =>
      widget.onIconPackSelected != null && widget.iconPacks.isNotEmpty,
    _AppearanceTab.emoji =>
      widget.onEmojiFontSelected != null && widget.emojiFontOptions.isNotEmpty,
    _AppearanceTab.fonts =>
      widget.onFontSelected != null && widget.fontOptions.isNotEmpty,
  };

  PageController get _activePages => switch (_tab) {
    _AppearanceTab.themes => _themePages,
    _AppearanceTab.icons => _iconPages,
    _AppearanceTab.emoji => _emojiPages,
    _AppearanceTab.fonts => _fontPages,
  };

  void _selectTab(_AppearanceTab tab) {
    if (tab == _tab || !_enabled(tab)) return;
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: KeyBinding(action: KeyboardAction.noop()),
      ),
    );
    setState(() {
      _tab = tab;
      _page = 0;
    });
  }

  /// Turns the active tab to page [page], as a tap on its dot does.
  void _goToPage(int page) {
    if (page == _page) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _activePages.jumpToPage(page);
    } else {
      _activePages.animateToPage(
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
    if (!_enabled(_tab)) _tab = _AppearanceTab.themes;

    return ColoredBox(
      color: theme.backgroundColor,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              8.0 * scale,
              6.0 * scale,
              8.0 * scale,
              4.0 * scale,
            ),
            child: Row(
              children: [
                KeyboardBarButton(
                  icon: KeyboardIcons.close,
                  semanticLabel: panel.strings.closeAppearance,
                  isProminent: true,
                  onPressed: panel.close,
                ),
                SizedBox(width: 6.0 * scale),
                Expanded(
                  child: Row(
                    children: [
                      for (final tab in _AppearanceTab.values) ...[
                        Expanded(
                          child: _TabPill(
                            label: switch (tab) {
                              _AppearanceTab.themes => panel.strings.themes,
                              _AppearanceTab.icons => panel.strings.icons,
                              _AppearanceTab.emoji => panel.strings.emoji,
                              _AppearanceTab.fonts => panel.strings.fonts,
                            },
                            isSelected: tab == _tab,
                            isEnabled: _enabled(tab),
                            scale: scale,
                            onPressed: () => _selectTab(tab),
                          ),
                        ),
                        SizedBox(width: 6.0 * scale),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (_tab) {
              _AppearanceTab.themes => _themesBody(theme, scale),
              _AppearanceTab.icons => _iconsBody(theme, scale),
              _AppearanceTab.emoji => _emojiBody(theme, scale),
              _AppearanceTab.fonts => _fontsBody(theme, scale),
            },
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

  /// A page of two side-by-side cards, or a column of one tall card
  /// when only one choice is left.
  Widget _cardPage(KeyboardTheme theme, double scale, List<Widget> cards) {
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
          Expanded(
            child: cards.isNotEmpty ? cards[0] : const SizedBox.shrink(),
          ),
          SizedBox(width: 10.0 * scale),
          Expanded(
            child: cards.length > 1 ? cards[1] : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  /// The paged body of one tab: pages of two cards, with dots below.
  Widget _pagedBody(
    KeyboardTheme theme,
    double scale,
    PageController controller,
    List<Widget> cards,
  ) {
    final pages = <List<Widget>>[
      for (var i = 0; i < cards.length; i += AppearancePanel.choicesPerPage)
        cards.sublist(
          i,
          i + AppearancePanel.choicesPerPage > cards.length
              ? cards.length
              : i + AppearancePanel.choicesPerPage,
        ),
    ];

    return Column(
      children: [
        Expanded(
          child: PageView(
            key: ValueKey('appearance-${_tab.name}-pages'),
            controller: controller,
            onPageChanged: (page) => setState(() => _page = page),
            children: [for (final page in pages) _cardPage(theme, scale, page)],
          ),
        ),
        if (pages.length > 1)
          Padding(
            padding: EdgeInsets.only(bottom: 8.0 * scale),
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                // The dot of the page being turned to widens as the
                // page turns, so the change is one motion, as in the
                // menu.
                final page = controller.hasClients
                    ? (controller.page ?? _page.toDouble())
                    : _page.toDouble();
                final current = page.round().clamp(0, pages.length - 1);
                final snap = MediaQuery.disableAnimationsOf(context);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      _AppearancePageDot(
                        key: ValueKey('appearance-page-dot-$i'),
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
    );
  }

  Widget _themesBody(KeyboardTheme theme, double scale) {
    final cards = [
      for (final option in widget.themeOptions)
        _AppearanceCard(
          key: ValueKey('theme-option-${option.name}'),
          label: option.name,
          isSelected: _sameColors(option.theme, theme),
          scale: scale,
          onSelected: () => widget.onThemeSelected(option.theme),
          childBuilder: (isPressed, isHovered) => _ThemePreview(
            theme: option.theme,
            scale: scale,
            name: option.name,
            isPressed: isPressed,
            isHovered: isHovered,
          ),
        ),
    ];
    return _pagedBody(theme, scale, _themePages, cards);
  }

  Widget _iconsBody(KeyboardTheme theme, double scale) {
    final cards = [
      for (final pack in widget.iconPacks)
        _AppearanceCard(
          key: ValueKey('icon-option-${pack.name}'),
          label: pack.name,
          isSelected: pack.fontFamily == widget.selectedIconFontFamily,
          scale: scale,
          onSelected: () => widget.onIconPackSelected!(pack),
          childBuilder: (isPressed, isHovered) => _IconPackPreview(
            pack: pack,
            theme: theme,
            scale: scale,
            name: pack.name,
          ),
        ),
    ];
    return _pagedBody(theme, scale, _iconPages, cards);
  }

  Widget _emojiBody(KeyboardTheme theme, double scale) {
    final cards = [
      for (final option in widget.emojiFontOptions)
        _AppearanceCard(
          key: ValueKey('emoji-option-${option.name}'),
          label: option.name,
          isSelected: option.fontFamily == widget.selectedEmojiFontFamily,
          scale: scale,
          onSelected: () => widget.onEmojiFontSelected!(option),
          childBuilder: (isPressed, isHovered) => _EmojiPreview(
            option: option,
            theme: theme,
            scale: scale,
            name: option.name,
          ),
        ),
    ];
    return _pagedBody(theme, scale, _emojiPages, cards);
  }

  Widget _fontsBody(KeyboardTheme theme, double scale) {
    final cards = [
      for (final option in widget.fontOptions)
        _AppearanceCard(
          key: ValueKey('font-option-${option.name}'),
          label: option.name,
          isSelected: option.textStyle?.fontFamily == widget.selectedFontFamily,
          scale: scale,
          onSelected: () => widget.onFontSelected!(option),
          childBuilder: (isPressed, isHovered) =>
              _FontPreview(option: option, theme: theme, scale: scale),
        ),
    ];
    return _pagedBody(theme, scale, _fontPages, cards);
  }
}

/// One pill of the appearance tab row. The selected tab is filled with
/// the primary color; a tab the host gave no callback for is dimmed.
class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.isSelected,
    required this.isEnabled,
    required this.scale,
    required this.onPressed,
  });

  /// What the tab is called.
  final String label;

  /// Whether this tab is showing.
  final bool isSelected;

  /// Whether the host gave this tab a callback.
  final bool isEnabled;

  /// The keyboard's scale.
  final double scale;

  /// Called when the pill is pressed.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = LayeredKeyboardScope.of(context).theme;
    final restingAlpha = isEnabled ? 1.0 : 0.35;
    final background = isSelected
        ? (theme.primaryKeyColor ?? theme.keyPressedColor)
        : theme.actionKeyColor ?? theme.keyColor;
    final foreground = isSelected
        ? (theme.primaryKeyTextColor ?? theme.textColor)
        : theme.actionIconColor ?? theme.textColor;

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: isEnabled,
      label: label,
      excludeSemantics: true,
      onTap: isEnabled ? onPressed : null,
      child: MouseRegion(
        cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isEnabled ? onPressed : null,
          child: Container(
            height: 36.0 * scale,
            padding: EdgeInsets.symmetric(horizontal: 14.0 * scale),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background.withValues(alpha: restingAlpha),
              borderRadius: BorderRadius.circular(18.0 * scale),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: foreground.withValues(alpha: restingAlpha),
                fontSize: 14.0 * scale,
                fontWeight: isSelected ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One dot under the appearance pages: a small button that turns to
/// its page, so a D-pad can reach pages a finger would swipe to.
class _AppearancePageDot extends StatefulWidget {
  const _AppearancePageDot({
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

  /// Whether this dot's page is the one showing.
  final bool isCurrent;

  /// How much of the way from the neighbouring page to this one the
  /// page view is, from 0 to 1. Widens and brightens the dot.
  final double activation;

  /// The keyboard's scale.
  final double scale;

  /// Whether a remote can focus the dot.
  final bool enableFocusNavigation;

  /// Called when the dot is pressed.
  final VoidCallback onPressed;

  @override
  State<_AppearancePageDot> createState() => _AppearancePageDotState();
}

class _AppearancePageDotState extends State<_AppearancePageDot> {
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
            key: ValueKey('appearance-page-dot-visual-${widget.page}'),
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

/// One card of the appearance pager, in whatever the active tab
/// previews. It answers a press and a mouse like a key.
class _AppearanceCard extends StatefulWidget {
  const _AppearanceCard({
    super.key,
    required this.label,
    required this.isSelected,
    required this.scale,
    required this.onSelected,
    required this.childBuilder,
  });

  /// Spoken name of the card's choice.
  final String label;

  /// Whether this card's choice is the one in use.
  final bool isSelected;

  /// The keyboard's scale.
  final double scale;

  /// Called when the card is pressed.
  final VoidCallback onSelected;

  /// Builds the card's preview from its pressed and hovered states.
  final Widget Function(bool isPressed, bool isHovered) childBuilder;

  @override
  State<_AppearanceCard> createState() => _AppearanceCardState();
}

class _AppearanceCardState extends State<_AppearanceCard> {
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
              widget.childBuilder(_isPressed, _isHovered),
              if (widget.isSelected)
                Positioned(
                  top: 8.0 * scale,
                  right: 8.0 * scale,
                  child: Container(
                    width: 20.0 * scale,
                    height: 20.0 * scale,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.primaryKeyColor ?? theme.keyPressedColor,
                    ),
                    child: Icon(
                      scope.resolveIcon(KeyboardIcons.done),
                      size: 13.0 * scale,
                      color: theme.primaryKeyTextColor ?? theme.textColor,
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
      label: widget.label,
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

/// An icon pack's sample glyphs in a grid on the keyboard's plate,
/// with the pack's [name] overlaid at the foot.
class _IconPackPreview extends StatelessWidget {
  const _IconPackPreview({
    required this.pack,
    required this.theme,
    required this.scale,
    required this.name,
  });

  /// The pack whose glyphs the preview shows.
  final KeyboardIconPack pack;

  /// The keyboard's theme, for the plate and glyph colors.
  final KeyboardTheme theme;

  /// The keyboard's scale.
  final double scale;

  /// The pack's name, overlaid at the foot of the plate.
  final String name;

  @override
  Widget build(BuildContext context) {
    final icons = pack.sampleIcons;
    final rows = <List<IconData>>[
      for (var i = 0; i < icons.length; i += 3)
        icons.sublist(i, i + 3 > icons.length ? icons.length : i + 3),
    ];

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(10.0 * scale),
      ),
      padding: EdgeInsets.all(10.0 * scale),
      child: Stack(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var r = 0; r < rows.length; r++) ...[
                if (r > 0) SizedBox(height: 10.0 * scale),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final icon in rows[r])
                      Icon(
                        icon,
                        size: 30.0 * scale,
                        color: theme.iconColor ?? theme.textColor,
                      ),
                  ],
                ),
              ],
            ],
          ),
          Positioned(
            left: 0,
            bottom: 0,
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

/// Emoji faces drawn with one emoji font, on the keyboard's plate,
/// with the font's [name] overlaid at the foot.
class _EmojiPreview extends StatelessWidget {
  const _EmojiPreview({
    required this.option,
    required this.theme,
    required this.scale,
    required this.name,
  });

  /// The emoji font the preview is drawn with.
  final KeyboardEmojiFontOption option;

  /// The keyboard's theme, for the plate and name colors.
  final KeyboardTheme theme;

  /// The keyboard's scale.
  final double scale;

  /// The font's name, overlaid at the foot of the plate.
  final String name;

  static const List<String> _faces = ['😀', '😂', '🥰', '😎', '👍', '🎉'];

  @override
  Widget build(BuildContext context) {
    final rows = <List<String>>[_faces.sublist(0, 3), _faces.sublist(3)];

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(10.0 * scale),
      ),
      padding: EdgeInsets.all(10.0 * scale),
      child: Stack(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var r = 0; r < rows.length; r++) ...[
                if (r > 0) SizedBox(height: 8.0 * scale),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final face in rows[r])
                      Text(
                        face,
                        style: TextStyle(
                          fontSize: 22.0 * scale,
                          fontFamily: option.fontFamily,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
          Positioned(
            left: 0,
            bottom: 0,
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

/// A font's name and a pangram in the font, on a key-colored plate.
class _FontPreview extends StatelessWidget {
  const _FontPreview({
    required this.option,
    required this.theme,
    required this.scale,
  });

  /// The font the preview is drawn with.
  final KeyboardFontOption option;

  /// The keyboard's theme, for the plate and text colors.
  final KeyboardTheme theme;

  /// The keyboard's scale.
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: theme.keyColor,
        borderRadius: BorderRadius.circular(10.0 * scale),
      ),
      padding: EdgeInsets.all(14.0 * scale),
      // A wide font (Roboto Mono in the example) wraps the pangram to
      // more lines than a short card holds. Fit the whole preview into
      // the card instead of overflowing it: full size whenever it fits,
      // scaled down only as far as it must.
      child: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  option.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.textColor,
                    fontSize: 14.0 * scale,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 6.0 * scale),
                Text(
                  'The quick brown fox jumps over the lazy dog',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: (option.textStyle ?? const TextStyle()).copyWith(
                    color: theme.textColor,
                    fontSize: 15.0 * scale,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
