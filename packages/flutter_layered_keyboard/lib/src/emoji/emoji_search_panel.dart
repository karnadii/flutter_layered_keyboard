import 'dart:async';

import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input.dart';
import '../input/text_editing_controller_target.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'emoji_button.dart';
import 'emoji_data.dart';
import 'emoji_panel_controller.dart';

/// A Gboard-style emoji search panel shown above the letters layer.
///
/// Typing on the keyboard below edits the search box through
/// `KeyboardPanelContext.redirectTextTo` while the focused text field keeps
/// focus. The header button gives the keys back to the text field instead,
/// and tapping the search box aims them here again; the caret shows which
/// one they go to. Tapping a matching emoji inserts it into the focused
/// text field and records it in [controller].
class EmojiSearchPanel extends StatefulWidget {
  /// Creates an emoji search panel.
  const EmojiSearchPanel({
    super.key,
    required this.panelContext,
    this.controller,
    this.categories = EmojiCatalog.defaultCategories,
    this.onEmojiSelected,
    this.emojiFontFamily,
  });

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Optional controller shared with `EmojiPanel` for recent emojis.
  final EmojiPanelController? controller;

  /// Emoji categories searched as the user types.
  final List<EmojiCategory> categories;

  /// Called when an emoji is tapped.
  final ValueChanged<EmojiEntry>? onEmojiSelected;

  /// Font family emoji glyphs are drawn with, or null for the
  /// platform's emoji font.
  final String? emojiFontFamily;

  @override
  State<EmojiSearchPanel> createState() => _EmojiSearchPanelState();
}

class _EmojiSearchPanelState extends State<EmojiSearchPanel> {
  static const KeyBinding _feedbackSample = KeyBinding(
    action: KeyboardAction.character(''),
  );

  final TextEditingController _search = TextEditingController();
  late final TextEditingControllerTarget _target;

  /// Whether the keys currently go to the search box. Derived from the
  /// controller, so tapping the text field (which gives the keys back)
  /// shows here without the panel having to be told.
  bool get _typingInPanel =>
      identical(widget.panelContext.controller.redirectedTextTarget, _target);

  bool _caretVisible = true;
  Timer? _caretTimer;

  @override
  void initState() {
    super.initState();
    _target = TextEditingControllerTarget(
      _search,
      onAction: (_) => widget.panelContext.close(),
    );
    widget.panelContext.redirectTextTo(_target);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caretTimer == null && !MediaQuery.disableAnimationsOf(context)) {
      _caretTimer = Timer.periodic(const Duration(milliseconds: 530), (_) {
        if (mounted) setState(() => _caretVisible = !_caretVisible);
      });
    }
  }

  @override
  void dispose() {
    _caretTimer?.cancel();
    widget.panelContext.redirectTextTo(null);
    _target.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Aims the keys at the search box, or gives them back to the field.
  void _setTypingInPanel(bool inPanel) {
    if (_typingInPanel == inPanel) return;
    widget.panelContext.redirectTextTo(inPanel ? _target : null);
    if (mounted) setState(() {});
  }

  void _selectEmoji(EmojiEntry entry) {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: _feedbackSample,
      ),
    );
    widget.onEmojiSelected?.call(entry);
    if (!widget.panelContext.controller.isPrivate) {
      widget.controller?.record(entry);
    }
    final target = LayeredKeyboardInput.maybeOf(context)?.textTarget.value;
    if (target != null) {
      target.commitText(entry.char);
      return;
    }
    // No input above us to commit to: send the emoji as a key tap, but
    // not into our own search box, so suspend the redirect meanwhile.
    final wasRedirected = _typingInPanel;
    if (wasRedirected) widget.panelContext.redirectTextTo(null);
    try {
      widget.panelContext.controller.tapKey(
        KeyBinding(
          action: KeyboardAction.character(entry.char),
          label: entry.char,
        ),
      );
    } finally {
      if (wasRedirected && mounted) {
        widget.panelContext.redirectTextTo(_target);
      }
    }
  }

  List<EmojiEntry> _resultsFor(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      final recents = widget.controller?.recentEmojis;
      if (recents != null && recents.isNotEmpty) {
        return recents;
      }
      return widget.categories.isNotEmpty
          ? widget.categories.first.emojis
          : const [];
    }
    return EmojiCatalog.search(trimmed, categories: widget.categories);
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final hintColor =
        theme.hintColor ?? theme.textColor.withValues(alpha: 0.65);

    return ColoredBox(
      color: theme.backgroundColor,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _search,
        builder: (context, value, _) {
          final results = _resultsFor(value.text);
          // The caret blinks at the end of the query, or before the hint
          // while it is still empty.
          Widget caret({bool leading = false}) => Opacity(
            opacity: _caretVisible ? 1 : 0,
            child: Container(
              width: 2.0 * scale,
              height: 14.0 * scale,
              margin: EdgeInsets.only(
                left: leading ? 0 : 2.0 * scale,
                right: leading ? 2.0 * scale : 0,
              ),
              color: theme.textColor,
            ),
          );
          return Column(
            children: [
              KeyboardPanelHeader(
                backSemanticLabel: panel.strings.back,
                title: panel.strings.searchEmoji,
                onBack: panel.close,
                children: [
                  KeyboardBarButton(
                    key: const ValueKey('emoji-search-target-toggle'),
                    semanticLabel: _typingInPanel
                        ? 'Typing in search. Activate to type in the text field'
                        : 'Typing in the text field. Activate to type in search',
                    label: _typingInPanel
                        ? panel.strings.panel
                        : panel.strings.field,
                    selected: _typingInPanel,
                    onPressed: () => _setTypingInPanel(!_typingInPanel),
                  ),
                ],
              ),
              Expanded(
                child: Container(
                  // As wide as the keys below.
                  margin:
                      KeyboardBarMetrics.keycapInsets(
                        LayeredKeyboardScope.of(context),
                      ) +
                      EdgeInsets.only(bottom: 6.0 * scale),
                  decoration: BoxDecoration(
                    color: theme.keyColor,
                    borderRadius: BorderRadius.circular(14.0 * scale),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Expanded(
                        child: results.isEmpty
                            ? Center(
                                child: Text(
                                  'No emoji found',
                                  style: TextStyle(
                                    color: hintColor,
                                    fontSize: 13.0 * scale,
                                  ),
                                ),
                              )
                            : GridView.builder(
                                key: const ValueKey('emoji-search-results'),
                                scrollDirection: Axis.horizontal,
                                primary: false,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6.0 * scale,
                                  vertical: 4.0 * scale,
                                ),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisExtent: 40.0 * scale,
                                    ),
                                itemCount: results.length,
                                itemBuilder: (context, index) {
                                  final entry = results[index];
                                  return EmojiButton(
                                    semanticLabel: entry.name,
                                    scale: scale,
                                    onPressed: () => _selectEmoji(entry),
                                    child: Text(
                                      entry.char,
                                      style: TextStyle(
                                        fontSize: 22.0 * scale,
                                        fontFamily: widget.emojiFontFamily,
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Container(
                        height: 1.0,
                        color: theme.backgroundColor.withValues(alpha: 0.45),
                      ),
                      SizedBox(
                        height: 36.0 * scale,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _setTypingInPanel(true),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.0 * scale,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LayeredKeyboardScope.of(
                                    context,
                                  ).resolveIcon(KeyboardIcons.search),
                                  size: 17.0 * scale,
                                  color: hintColor,
                                ),
                                SizedBox(width: 10.0 * scale),
                                Expanded(
                                  child: Row(
                                    children: [
                                      if (_typingInPanel && value.text.isEmpty)
                                        caret(leading: true),
                                      Flexible(
                                        child: Text(
                                          value.text.isEmpty
                                              ? panel.strings.search
                                              : value.text,
                                          key: const ValueKey(
                                            'emoji-search-query',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color:
                                                value.text.isEmpty ||
                                                    !_typingInPanel
                                                ? hintColor
                                                : theme.textColor,
                                            fontSize: 14.0 * scale,
                                          ),
                                        ),
                                      ),
                                      if (_typingInPanel &&
                                          value.text.isNotEmpty)
                                        caret(),
                                    ],
                                  ),
                                ),
                                if (value.text.isNotEmpty)
                                  Semantics(
                                    button: true,
                                    label: panel.strings.clearSearch,
                                    excludeSemantics: true,
                                    child: GestureDetector(
                                      key: const ValueKey('emoji-search-clear'),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _search.clear,
                                      child: Padding(
                                        padding: EdgeInsets.all(4.0 * scale),
                                        child: Icon(
                                          LayeredKeyboardScope.of(
                                            context,
                                          ).resolveIcon(KeyboardIcons.close),
                                          size: 16.0 * scale,
                                          color: hintColor,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
