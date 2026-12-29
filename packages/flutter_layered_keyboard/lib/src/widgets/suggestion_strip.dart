import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../models/keyboard_strings.dart';
import '../suggestions/suggestion.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_bar.dart';
import 'layered_keyboard_scope.dart';

/// A row of word suggestions that shares the toolbar slot.
///
/// `LayeredKeyboard` shows it in place of its toolbar while a word is being
/// typed and a `SuggestionProvider` has candidates, as its own bar with a
/// back button in place of the toolbar that was there. It can also be placed
/// anywhere below a [LayeredKeyboardScope], for example in a
/// `KeyboardToolbar` slot of your own.
///
/// The middle suggestion is emphasized, as on Gboard. Up to three suggestions
/// share the width evenly; more scroll sideways.
///
/// Suggestions are dismissed, never closed: the strip goes away on its
/// own when there is nothing to suggest, unlike a panel, which closes.
///
/// ```dart
/// SuggestionStrip(
///   suggestions: const [Suggestion('hello'), Suggestion('help')],
///   onSelected: (suggestion) => print(suggestion.text),
/// )
/// ```
final class SuggestionStrip extends StatelessWidget {
  /// Creates a strip showing [suggestions].
  ///
  /// [onSelected] runs with the tapped suggestion. [height] is the height
  /// before the keyboard's scale factor, matching `KeyboardToolbar.height`.
  /// [theme] overrides the keyboard theme's suggestion styling.
  const SuggestionStrip({
    super.key,
    required this.suggestions,
    required this.onSelected,
    this.onBack,
    this.backSemanticLabel,
    this.height = keyboardBarHeight,
    this.theme,
  });

  /// The words to show, best first.
  final List<Suggestion> suggestions;

  /// Called with the suggestion the user tapped.
  final ValueChanged<Suggestion> onSelected;

  /// Called when the back button is pressed, showing it before the
  /// suggestions like a panel's close button. Null hides it.
  final VoidCallback? onBack;

  /// Spoken name of the back button. Null takes [KeyboardStrings.back].
  final String? backSemanticLabel;

  /// The height of the strip before the keyboard's scale factor.
  final double height;

  /// Styling for this strip only. Null uses [KeyboardTheme.effectiveSuggestion].
  final KeyboardSuggestionTheme? theme;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final scope = LayeredKeyboardScope.of(context);
    final style = theme ?? scope.theme.effectiveSuggestion;
    final metrics = KeyboardBarMetrics.of(scope, height: height);
    final buttons = <Widget>[
      for (var i = 0; i < suggestions.length; i++)
        _SuggestionButton(
          suggestion: suggestions[i],
          isEmphasized: _isEmphasized(i, suggestions.length),
          theme: style,
          keyFontFamily: scope.theme.keyTextStyle?.fontFamily,
          keyFontFamilyFallback: scope.theme.keyTextStyle?.fontFamilyFallback,
          metrics: metrics,
          focusBorder:
              scope.theme.focus?.border ??
              BorderSide(color: scope.theme.textColor, width: 2),
          isFocusable: scope.enableFocusNavigation,
          onPressed: () {
            scope.feedback.perform(
              const KeyboardFeedbackEvent(KeyboardFeedbackType.press),
            );
            onSelected(suggestions[i]);
          },
        ),
    ];
    // A hairline between neighbours, as Gboard divides its words.
    final divider = Align(
      alignment: Alignment.center,
      child: Container(
        key: const ValueKey('suggestion-divider'),
        width: metrics.scale,
        height: metrics.buttonSize * 0.5,
        color: (style.textColor ?? scope.theme.textColor).withValues(
          alpha: 0.18,
        ),
      ),
    );
    final divided = <Widget>[
      for (var i = 0; i < buttons.length; i++) ...[
        if (i > 0) divider,
        buttons[i],
      ],
    ];
    final Widget row = suggestions.length <= 3
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) divider,
                Expanded(child: buttons[i]),
              ],
            ],
          )
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: divided,
            ),
          );
    return SizedBox(
      height: metrics.height,
      child: ColoredBox(
        color: style.backgroundColor ?? const Color(0x00000000),
        child: Padding(
          padding: metrics.padding,
          child: Row(
            children: [
              if (onBack != null)
                KeyboardBarButton(
                  key: const ValueKey('suggestion-strip-back'),
                  icon: KeyboardIcons.arrowBack,
                  semanticLabel: backSemanticLabel ?? scope.strings.back,
                  isProminent: true,
                  onPressed: onBack!,
                ),
              Expanded(child: ClipRect(child: row)),
            ],
          ),
        ),
      ),
    );
  }

  /// The middle of an odd list, and the one before the middle of an even one.
  static bool _isEmphasized(int index, int count) => index == (count - 1) ~/ 2;
}

class _SuggestionButton extends StatefulWidget {
  const _SuggestionButton({
    required this.suggestion,
    required this.isEmphasized,
    required this.theme,
    required this.metrics,
    required this.focusBorder,
    required this.isFocusable,
    required this.onPressed,
    this.keyFontFamily,
    this.keyFontFamilyFallback,
  });

  final Suggestion suggestion;
  final bool isEmphasized;
  final KeyboardSuggestionTheme theme;

  /// The key font's family, inherited when this strip's own styles
  /// set none: suggestions are typed words, lettered as keys are.
  final String? keyFontFamily;
  final List<String>? keyFontFamilyFallback;
  final KeyboardBarMetrics metrics;
  final BorderSide focusBorder;

  /// Whether a remote can reach the button.
  final bool isFocusable;
  final VoidCallback onPressed;

  @override
  State<_SuggestionButton> createState() => _SuggestionButtonState();
}

class _SuggestionButtonState extends State<_SuggestionButton> {
  bool _pressed = false;
  bool _isFocused = false;

  @override
  void didUpdateWidget(_SuggestionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isFocusable) _isFocused = false;
  }

  void _setPressed(bool value) {
    if (mounted && _pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final metrics = widget.metrics;
    final scale = metrics.scale;
    final isEmphasized = widget.isEmphasized;
    final color = isEmphasized ? theme.emphasisTextColor : theme.textColor;
    final ownStyle = isEmphasized ? theme.emphasisTextStyle : theme.textStyle;
    final style =
        ownStyle?.copyWith(
          color: ownStyle.color ?? color,
          fontFamily: ownStyle.fontFamily ?? widget.keyFontFamily,
          fontFamilyFallback:
              ownStyle.fontFamilyFallback ?? widget.keyFontFamilyFallback,
        ) ??
        TextStyle(
          color: color,
          fontSize: 14 * scale,
          fontWeight: isEmphasized ? FontWeight.w600 : FontWeight.w500,
          fontFamily: widget.keyFontFamily,
          fontFamilyFallback: widget.keyFontFamilyFallback,
        );
    final radius = theme.borderRadius ?? BorderRadius.circular(10 * scale);
    final label = widget.suggestion.displayText;
    final Color? background;
    if (isEmphasized) {
      // No pill at rest: a brief wash only while pressed, unless the
      // theme asks for a background of its own.
      background = _pressed
          ? (theme.emphasisBackgroundColor?.withValues(alpha: 0.9) ??
                (theme.textColor ?? theme.emphasisTextColor)?.withValues(
                  alpha: 0.12,
                ))
          : theme.emphasisBackgroundColor;
    } else {
      background = _pressed ? theme.textColor?.withValues(alpha: 0.08) : null;
    }

    Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onPressed,
      child: Padding(
        padding: metrics.buttonMargin,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: 88 * scale),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: background,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: _isFocused ? widget.focusBorder : BorderSide.none,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10 * scale),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: style,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.isFocusable) {
      button = FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed(),
          ),
        },
        child: button,
      );
    }
    return Semantics(
      button: true,
      label: label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: button,
    );
  }
}
