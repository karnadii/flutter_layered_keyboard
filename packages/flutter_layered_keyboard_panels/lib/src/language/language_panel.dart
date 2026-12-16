import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A picker of languages, opened in place of the keys.
///
/// Lists the [registry]'s languages — native name first, English name
/// under it, an RTL mark where the language reads right to left — with
/// a check on the selected one. Tapping a row calls
/// [onLanguageSelected] and closes the panel, so the new letters are
/// seen at once.
///
/// When [onFollowSystem] is given, a first row offers it: checked while
/// [selectedLanguageId] is null, meaning the host follows the device's
/// language. Tapping it calls [onFollowSystem] and closes the panel.
///
/// Register it like the other panels. A long press of the spacebar
/// opens it by itself (the keyboard checks the panel is registered
/// before offering the gesture), which is how Gboard does it:
///
/// ```dart
/// final languages = KeyboardLanguageRegistry([
///   KeyboardLanguage.usEnglish,
///   ...myLanguages,
/// ]);
/// final panels = {
///   ...LanguagePanel.panels(
///     registry: languages,
///     selectedLanguageId: languageId,
///     onLanguageSelected: (language) =>
///         setState(() => languageId = language.id),
///   ),
/// };
/// ```
///
/// The host owns the selection: it keeps the id (and saves it where it
/// likes), passes it to the resolver as the language, and rebuilds.
class LanguagePanel extends StatelessWidget {
  /// Creates a language panel.
  const LanguagePanel({
    super.key,
    required this.panelContext,
    required this.registry,
    required this.selectedLanguageId,
    required this.onLanguageSelected,
    this.onFollowSystem,
  });

  /// Builds a ready-to-register panel map holding [LanguagePanel].
  static Map<String, KeyboardPanel> panels({
    required KeyboardLanguageRegistry registry,
    required String? selectedLanguageId,
    required ValueChanged<KeyboardLanguage> onLanguageSelected,
    VoidCallback? onFollowSystem,
  }) {
    return {
      KeyboardPanelIds.language: KeyboardPanel(
        showToolbar: false,
        semanticLabelBuilder: (strings) => strings.languages,
        builder: (context, panelContext) => LanguagePanel(
          panelContext: panelContext,
          registry: registry,
          selectedLanguageId: selectedLanguageId,
          onLanguageSelected: onLanguageSelected,
          onFollowSystem: onFollowSystem,
        ),
      ),
    };
  }

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// The languages to offer, in the order they are shown.
  final KeyboardLanguageRegistry registry;

  /// The id of the language the keyboard currently types in.
  final String? selectedLanguageId;

  /// Called with the tapped language, before the panel closes.
  final ValueChanged<KeyboardLanguage> onLanguageSelected;

  /// Called when the follow-system row is tapped, before the panel
  /// closes. The row is left out when this is null.
  final VoidCallback? onFollowSystem;

  @override
  Widget build(BuildContext context) {
    final panel = panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final languages = registry.languages;
    final followSystem = onFollowSystem;
    final rowCount = languages.length + (followSystem == null ? 0 : 1);

    return ColoredBox(
      color: theme.board.backgroundColor,
      child: Column(
        children: [
          KeyboardPanelHeader(
            backIcon: KeyboardIcons.arrowBack,
            backSemanticLabel: panel.strings.back,
            onBack: panel.close,
            title: panel.strings.languages,
          ),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(
                12.0 * scale,
                12.0 * scale,
                12.0 * scale,
                16.0 * scale,
              ),
              itemCount: rowCount,
              separatorBuilder: (context, index) =>
                  SizedBox(height: 8.0 * scale),
              itemBuilder: (context, index) {
                if (followSystem != null && index == 0) {
                  return _LanguageRow(
                    title: panel.strings.followSystem,
                    isSelected: selectedLanguageId == null,
                    scale: scale,
                    onSelected: () {
                      followSystem();
                      panel.close();
                    },
                  );
                }
                final language =
                    languages[index - (followSystem == null ? 0 : 1)];
                final nativeName = language.nativeName;
                return _LanguageRow(
                  title: nativeName ?? language.name,
                  subtitle: nativeName != null && nativeName != language.name
                      ? language.name
                      : null,
                  isSelected: language.id == selectedLanguageId,
                  showRtlMark: language.direction == TextDirection.rtl,
                  scale: scale,
                  onSelected: () {
                    onLanguageSelected(language);
                    panel.close();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of the language picker: a title, an optional subtitle, an RTL
/// mark where the language reads right to left, and a check while it is
/// selected. It answers a press and a mouse like a key.
class _LanguageRow extends StatefulWidget {
  const _LanguageRow({
    required this.title,
    this.subtitle,
    required this.isSelected,
    this.showRtlMark = false,
    required this.scale,
    required this.onSelected,
  });

  /// The row's main text, such as a language's native name.
  final String title;

  /// The row's second line, or null for a single-line row.
  final String? subtitle;

  /// Whether this row is the one in use.
  final bool isSelected;

  /// Whether to mark the row as reading right to left.
  final bool showRtlMark;

  /// The keyboard's scale.
  final double scale;

  /// Called when the row is pressed.
  final VoidCallback onSelected;

  @override
  State<_LanguageRow> createState() => _LanguageRowState();
}

class _LanguageRowState extends State<_LanguageRow> {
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
    final title = widget.title;
    final subtitle = widget.subtitle;

    final Color color;
    if (_isPressed) {
      color = theme.keyPressedColor;
    } else if (widget.isSelected) {
      color = Color.alphaBlend(
        (theme.primaryKeyColor ?? theme.keyPressedColor).withValues(
          alpha: 0.14,
        ),
        theme.board.backgroundColor,
      );
    } else if (_isHovered) {
      color = Color.alphaBlend(
        theme.textColor.withValues(alpha: 0.08),
        theme.board.backgroundColor,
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
        // A minimum, not a fixed height: a large text scale grows the row
        // instead of overflowing it.
        constraints: BoxConstraints(minHeight: 56.0 * scale),
        padding: EdgeInsets.symmetric(
          horizontal: 14.0 * scale,
          vertical: 8.0 * scale,
        ),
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
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: 16.0 * scale,
                      fontWeight: widget.isSelected ? FontWeight.w600 : null,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.textColor.withValues(alpha: 0.65),
                        fontSize: 13.0 * scale,
                      ),
                    ),
                ],
              ),
            ),
            if (widget.showRtlMark) ...[
              Text(
                'RTL',
                style: TextStyle(
                  color: theme.textColor.withValues(alpha: 0.6),
                  fontSize: 11.0 * scale,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 10.0 * scale),
            ],
            if (widget.isSelected)
              Icon(
                scope.resolveIcon(KeyboardIcons.done),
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
      label: title,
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
