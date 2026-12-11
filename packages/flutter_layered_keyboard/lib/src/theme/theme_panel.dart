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
/// Each row previews its theme as a strip of keycaps in its own colors.
/// Tapping a row calls the `onThemeSelected` given to [panels] with that
/// row's theme and leaves the panel open, so the change can be seen on
/// the keyboard around the panel; closing the panel returns to the
/// keyboard. The row whose colors the keyboard currently shows carries
/// a check.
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
class ThemePanel extends StatelessWidget {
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

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Called with the tapped option's theme.
  final ValueChanged<KeyboardTheme> onThemeSelected;

  /// The themes to offer, in the order they are shown.
  final List<KeyboardThemeOption> options;

  @override
  Widget build(BuildContext context) {
    final panel = panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;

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
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(
                12.0 * scale,
                12.0 * scale,
                12.0 * scale,
                16.0 * scale,
              ),
              itemCount: options.length,
              separatorBuilder: (context, index) =>
                  SizedBox(height: 10.0 * scale),
              itemBuilder: (context, index) {
                final option = options[index];
                return _ThemeOptionRow(
                  key: ValueKey('theme-option-${option.name}'),
                  option: option,
                  isSelected: _sameColors(option.theme, theme),
                  scale: scale,
                  onSelected: () => onThemeSelected(option.theme),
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

/// One row of the theme picker: a preview strip, the theme's name, and
/// a check while it is the theme the keyboard shows. It answers a press
/// and a mouse like a key.
class _ThemeOptionRow extends StatefulWidget {
  const _ThemeOptionRow({
    super.key,
    required this.option,
    required this.isSelected,
    required this.scale,
    required this.onSelected,
  });

  /// The theme this row offers.
  final KeyboardThemeOption option;

  /// Whether this row's theme is the one the keyboard shows.
  final bool isSelected;

  /// The keyboard's scale.
  final double scale;

  /// Called when the row is pressed.
  final VoidCallback onSelected;

  @override
  State<_ThemeOptionRow> createState() => _ThemeOptionRowState();
}

class _ThemeOptionRowState extends State<_ThemeOptionRow> {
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

    final Color color;
    if (_isPressed) {
      color = theme.keyPressedColor;
    } else if (widget.isSelected) {
      // A tint, not a solid fill: the selected row is still readable as
      // one of the list, with the check marking it.
      color = Color.alphaBlend(
        (theme.primaryKeyColor ?? theme.keyPressedColor).withValues(
          alpha: 0.14,
        ),
        theme.backgroundColor,
      );
    } else if (_isHovered) {
      color = Color.alphaBlend(
        theme.textColor.withValues(alpha: 0.08),
        theme.backgroundColor,
      );
    } else {
      color = const Color(0x00000000);
    }

    Widget row = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _select,
      child: AnimatedContainer(
        duration: _isPressed || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 140),
        height: 64.0 * scale,
        padding: EdgeInsets.symmetric(horizontal: 14.0 * scale),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14.0 * scale),
          border: Border.all(
            color: _isFocused
                ? (theme.focus?.border ??
                          BorderSide(
                            color: theme.textColor,
                            width: 2.0 * scale,
                          ))
                      .color
                : const Color(0x00000000),
            width: 2.0 * scale,
          ),
        ),
        child: Row(
          children: [
            _ThemePreview(theme: option.theme, scale: scale),
            SizedBox(width: 14.0 * scale),
            Expanded(
              child: Text(
                option.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.textColor,
                  fontSize: 16.0 * scale,
                  fontWeight: widget.isSelected ? FontWeight.w600 : null,
                ),
              ),
            ),
            if (widget.isSelected)
              Icon(
                KeyboardIcons.done,
                size: 22.0 * scale,
                color: theme.primaryKeyColor ?? theme.textColor,
              ),
          ],
        ),
      ),
    );

    if (scope.enableFocusNavigation) {
      row = FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _select(),
          ),
        },
        child: row,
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
        child: row,
      ),
    );
  }
}

/// A strip of keycaps painted in a theme's own colors: two rows, the
/// second with an action key and a primary key, so the character,
/// action and Enter colors can be told apart at a glance.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.theme, required this.scale});

  /// The theme whose colors the strip shows.
  final KeyboardTheme theme;

  /// The keyboard's scale.
  final double scale;

  @override
  Widget build(BuildContext context) {
    Widget cap(Color color, {int flex = 1}) => Expanded(
      flex: flex,
      child: Container(
        height: 13.0 * scale,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3.5 * scale),
        ),
      ),
    );

    final action = theme.actionKeyColor ?? theme.keyPressedColor;
    final primary = theme.primaryKeyColor ?? theme.keyPressedColor;

    return Container(
      width: 92.0 * scale,
      padding: EdgeInsets.all(7.0 * scale),
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(10.0 * scale),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              cap(theme.keyColor),
              SizedBox(width: 4.0 * scale),
              cap(theme.keyColor),
              SizedBox(width: 4.0 * scale),
              cap(theme.keyColor),
              SizedBox(width: 4.0 * scale),
              cap(theme.keyColor),
            ],
          ),
          SizedBox(height: 5.0 * scale),
          Row(
            children: [
              cap(action),
              SizedBox(width: 4.0 * scale),
              cap(theme.keyColor, flex: 2),
              SizedBox(width: 4.0 * scale),
              cap(primary, flex: 2),
            ],
          ),
        ],
      ),
    );
  }
}
