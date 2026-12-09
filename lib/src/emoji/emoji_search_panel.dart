import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input.dart';
import '../input/text_editing_controller_target.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'emoji_data.dart';
import 'emoji_panel_controller.dart';

/// A Gboard-style emoji search panel shown above the letters layer.
///
/// Typing on the keyboard below edits the search box through
/// `KeyboardPanelContext.redirectTextTo` while the focused text field keeps
/// focus. Tapping a matching emoji inserts it into the focused text field and
/// records it in [controller].
class EmojiSearchPanel extends StatefulWidget {
  /// Creates an emoji search panel.
  const EmojiSearchPanel({
    super.key,
    required this.panelContext,
    this.controller,
    this.categories = EmojiCatalog.defaultCategories,
    this.onEmojiSelected,
  });

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Optional controller shared with `EmojiPanel` for recent emojis.
  final EmojiPanelController? controller;

  /// Emoji categories searched as the user types.
  final List<EmojiCategory> categories;

  /// Called when an emoji is tapped.
  final ValueChanged<EmojiEntry>? onEmojiSelected;

  @override
  State<EmojiSearchPanel> createState() => _EmojiSearchPanelState();
}

class _EmojiSearchPanelState extends State<EmojiSearchPanel> {
  static const KeyBinding _feedbackSample = KeyBinding(
    action: KeyboardAction.character(''),
  );

  final TextEditingController _search = TextEditingController();
  late final TextEditingControllerTarget _target;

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
  void dispose() {
    widget.panelContext.redirectTextTo(null);
    _target.dispose();
    _search.dispose();
    super.dispose();
  }

  void _selectEmoji(EmojiEntry entry) {
    LayeredKeyboardScope.maybeOf(context)?.feedback
        .perform(KeyboardFeedbackType.press, key: _feedbackSample);
    widget.onEmojiSelected?.call(entry);
    widget.controller?.record(entry);
    final target = LayeredKeyboardInput.maybeOf(context)?.textTarget.value;
    if (target != null) {
      target.commitText(entry.char);
    } else {
      widget.panelContext.controller.tapKey(
        KeyBinding(
          action: KeyboardAction.character(entry.char),
          label: entry.char,
        ),
      );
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
          return Column(
            children: [
              SizedBox(
                height: 40.0 * scale,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.0 * scale),
                  child: Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Back to emoji picker',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: const ValueKey('emoji-search-back'),
                          behavior: HitTestBehavior.opaque,
                          onTap: panel.close,
                          child: Container(
                            width: 32.0 * scale,
                            height: 32.0 * scale,
                            decoration: BoxDecoration(
                              color: theme.actionKeyColor,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              KeyboardIcons.arrowBack,
                              size: 18.0 * scale,
                              color: theme.actionIconColor ?? theme.textColor,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 10.0 * scale),
                      Text(
                        'Search emoji',
                        style: TextStyle(
                          color: theme.textColor,
                          fontSize: 15.0 * scale,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  margin: EdgeInsets.fromLTRB(
                    8.0 * scale,
                    2.0 * scale,
                    8.0 * scale,
                    6.0 * scale,
                  ),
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
                                  return Semantics(
                                    button: true,
                                    label: entry.name,
                                    excludeSemantics: true,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _selectEmoji(entry),
                                      child: Center(
                                        child: Text(
                                          entry.char,
                                          style: TextStyle(
                                            fontSize: 22.0 * scale,
                                          ),
                                        ),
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
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.0 * scale,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                KeyboardIcons.search,
                                size: 17.0 * scale,
                                color: hintColor,
                              ),
                              SizedBox(width: 10.0 * scale),
                              Expanded(
                                child: Text(
                                  value.text.isEmpty ? 'Search' : value.text,
                                  key: const ValueKey('emoji-search-query'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: value.text.isEmpty
                                        ? hintColor
                                        : theme.textColor,
                                    fontSize: 14.0 * scale,
                                  ),
                                ),
                              ),
                              if (value.text.isNotEmpty)
                                Semantics(
                                  button: true,
                                  label: 'Clear search',
                                  excludeSemantics: true,
                                  child: GestureDetector(
                                    key: const ValueKey('emoji-search-clear'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _search.clear,
                                    child: Padding(
                                      padding: EdgeInsets.all(4.0 * scale),
                                      child: Icon(
                                        KeyboardIcons.close,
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
