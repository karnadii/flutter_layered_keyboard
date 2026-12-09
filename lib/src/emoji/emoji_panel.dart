import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'emoji_data.dart';
import 'emoji_panel_controller.dart';
import 'emoji_search_panel.dart';

enum _EmojiPanelMode { emoji, kaomoji }

/// A Gboard-style emoji picker panel for `LayeredKeyboard`.
///
/// Features a top bar with a back button, a search pill that shrinks to an
/// icon button as the category strip is scrolled left, a vertically scrollable
/// categorized emoji grid with recent emojis, an optional kaomoji (`:-)`) tab,
/// and a bottom bar with `ABC` and repeating Backspace.
///
/// Register both the picker and its paired [EmojiSearchPanel] with [panels]:
///
/// ```dart
/// // Keep the map out of `build`, so the recent emoji are not reset.
/// final emojiPanels = EmojiPanel.panels();
///
/// LayeredKeyboard(controller: controller, panels: emojiPanels);
/// ```
class EmojiPanel extends StatefulWidget {
  /// Creates an emoji picker panel.
  const EmojiPanel({
    super.key,
    required this.panelContext,
    this.controller,
    this.categories = EmojiCatalog.defaultCategories,
    this.kaomoji = EmojiCatalog.defaultKaomoji,
    this.searchPanelId = defaultSearchPanelId,
    this.onEmojiSelected,
    this.showKaomojiTab = true,
  });

  /// Default panel id for the emoji picker.
  static const String defaultPanelId = 'emoji';

  /// Default panel id for the paired emoji search panel.
  static const String defaultSearchPanelId = 'emoji_search';

  /// Builds a ready-to-register panel map containing both [EmojiPanel] and
  /// [EmojiSearchPanel] sharing a single [EmojiPanelController].
  static Map<String, KeyboardPanel> panels({
    String emojiPanelId = defaultPanelId,
    String searchPanelId = defaultSearchPanelId,
    String searchKeyLayerName = 'default',
    double searchHeaderHeight = 164,
    EmojiPanelController? controller,
    List<EmojiCategory> categories = EmojiCatalog.defaultCategories,
    List<EmojiEntry> kaomoji = EmojiCatalog.defaultKaomoji,
    ValueChanged<EmojiEntry>? onEmojiSelected,
    bool showKaomojiTab = true,
  }) {
    final shared = controller ?? EmojiPanelController();
    return {
      emojiPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Emoji',
        builder: (context, panelContext) => EmojiPanel(
          panelContext: panelContext,
          controller: shared,
          categories: categories,
          kaomoji: kaomoji,
          searchPanelId: searchPanelId,
          onEmojiSelected: onEmojiSelected,
          showKaomojiTab: showKaomojiTab,
        ),
      ),
      searchPanelId: KeyboardPanel(
        keepsToolbar: false,
        keyLayerName: searchKeyLayerName,
        headerHeight: searchHeaderHeight,
        semanticLabel: 'Search emoji',
        builder: (context, panelContext) => EmojiSearchPanel(
          panelContext: panelContext,
          controller: shared,
          categories: categories,
          onEmojiSelected: onEmojiSelected,
        ),
      ),
    };
  }

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Optional controller holding shared recent emojis.
  final EmojiPanelController? controller;

  /// Emoji categories displayed as sections and top-bar tabs.
  final List<EmojiCategory> categories;

  /// Emoticons shown when the `:-)` tab is active.
  final List<EmojiEntry> kaomoji;

  /// Panel id opened when the search pill is tapped, or null to hide search.
  final String? searchPanelId;

  /// Called when an emoji or kaomoji is tapped.
  final ValueChanged<EmojiEntry>? onEmojiSelected;

  /// Whether the `:-)` kaomoji mode tab is shown in the bottom bar.
  final bool showKaomojiTab;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  static const int _columns = 9;
  static const double _sectionHeaderHeight = 28.0;
  static const double _collapseDistance = 48.0;
  static const double _topButtonSize = 36.0;
  static const double _searchPillWidth = 108.0;
  static const double _tabSpacing = 4.0;
  static const KeyBinding _feedbackSample = KeyBinding(
    action: KeyboardAction.character(''),
  );

  EmojiPanelController? _ownedController;

  /// The recents as they were when the panel opened.
  ///
  /// Following the controller live would insert rows above the grid and move
  /// the emoji under the user's finger after each tap.
  late List<EmojiEntry> _shownRecents;
  final ScrollController _categoryScrollController = ScrollController();
  final ScrollController _gridScrollController = ScrollController();

  double _categoryScrollOffset = 0.0;
  int _activeCategoryIndex = 0;
  _EmojiPanelMode _mode = _EmojiPanelMode.emoji;
  bool _isProgrammaticScroll = false;

  /// Whether the grid on show replaced another, and so fades in.
  bool _hasChangedMode = false;
  Timer? _backspaceDelayTimer;
  Timer? _backspaceRepeatTimer;

  EmojiPanelController get _emojiController =>
      widget.controller ?? (_ownedController ??= EmojiPanelController());

  @override
  void initState() {
    super.initState();
    _shownRecents = List.of(_emojiController.recentEmojis);
    _categoryScrollController.addListener(_onCategoryScroll);
    _gridScrollController.addListener(_onGridScroll);
  }

  @override
  void didUpdateWidget(EmojiPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _shownRecents = List.of(_emojiController.recentEmojis);
    }
  }

  @override
  void dispose() {
    _stopBackspaceRepeat();
    _categoryScrollController.removeListener(_onCategoryScroll);
    _gridScrollController.removeListener(_onGridScroll);
    _categoryScrollController.dispose();
    _gridScrollController.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  void _onCategoryScroll() {
    if (!_categoryScrollController.hasClients) return;
    final offset = _categoryScrollController.offset.clamp(0.0, double.infinity);
    if (offset != _categoryScrollOffset) {
      setState(() => _categoryScrollOffset = offset);
    }
  }

  List<_EmojiSection> _buildSections() {
    return [
      if (_shownRecents.isNotEmpty)
        _EmojiSection(
          id: 'recent',
          label: 'Recent Emoji',
          icon: KeyboardIcons.schedule,
          emojis: _shownRecents,
        ),
      for (final category in widget.categories)
        _EmojiSection(
          id: category.id,
          label: category.label,
          icon: category.icon,
          emojis: category.emojis,
        ),
    ];
  }

  double _cellExtent(double gridWidth, double scale) {
    final horizontalPadding = 8.0 * scale * 2;
    final usable = (gridWidth - horizontalPadding).clamp(90.0, double.infinity);
    return usable / _columns;
  }

  List<double> _sectionOffsets(
    List<_EmojiSection> sections,
    double cellExtent,
    double scale,
  ) {
    final headerHeight = _sectionHeaderHeight * scale;
    final offsets = <double>[];
    var y = 0.0;
    for (final section in sections) {
      offsets.add(y);
      final rows = (section.emojis.length + _columns - 1) ~/ _columns;
      y += headerHeight + rows * cellExtent;
    }
    return offsets;
  }

  double _lastGridWidth = 390.0;

  void _onGridScroll() {
    if (_isProgrammaticScroll || !_gridScrollController.hasClients) return;
    final scale = widget.panelContext.scaleFactor;
    final sections = _buildSections();
    if (sections.isEmpty) return;

    final cell = _cellExtent(_lastGridWidth, scale);
    final offsets = _sectionOffsets(sections, cell, scale);
    final scrollY = _gridScrollController.offset + (12.0 * scale);

    var index = 0;
    for (var i = 0; i < offsets.length; i++) {
      if (scrollY >= offsets[i]) {
        index = i;
      } else {
        break;
      }
    }
    if (index != _activeCategoryIndex) {
      setState(() => _activeCategoryIndex = index);
      _revealCategoryTab(index);
    }
  }

  /// Scrolls the category strip so that tab [index] is in its middle.
  ///
  /// The search pill gives up its room while the strip scrolls, so the target
  /// is worked out for the widest strip. Aiming with the present width would
  /// stop short.
  void _revealCategoryTab(int index) {
    if (!_categoryScrollController.hasClients) return;
    final scale = widget.panelContext.scaleFactor;
    final position = _categoryScrollController.position;
    final collapse = (_categoryScrollOffset / (_collapseDistance * scale))
        .clamp(0.0, 1.0);
    final roomLeft = widget.searchPanelId == null
        ? 0.0
        : (_searchPillWidth - _topButtonSize) * scale * (1 - collapse);
    final viewport = position.viewportDimension + roomLeft;
    final maxOffset = math.max(0.0, position.maxScrollExtent - roomLeft);
    final tabCenter =
        (index * (_topButtonSize + _tabSpacing) + _topButtonSize / 2) * scale;
    final target = (tabCenter - viewport / 2).clamp(0.0, maxOffset);
    if ((target - position.pixels).abs() < 0.5) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      unawaited(
        position.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _jumpToSection(int index) async {
    final scale = widget.panelContext.scaleFactor;
    final sections = _buildSections();
    if (index < 0 || index >= sections.length) return;

    final isGridMissing = _mode != _EmojiPanelMode.emoji;
    setState(() {
      _hasChangedMode |= isGridMissing;
      _mode = _EmojiPanelMode.emoji;
      _activeCategoryIndex = index;
    });
    _revealCategoryTab(index);
    if (isGridMissing) {
      // The emoji grid has no scroll position until it is laid out again.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }

    if (!_gridScrollController.hasClients) return;
    final cell = _cellExtent(_lastGridWidth, scale);
    final offsets = _sectionOffsets(sections, cell, scale);
    final maxExtent = _gridScrollController.position.maxScrollExtent;
    final target = offsets[index].clamp(0.0, maxExtent);

    _isProgrammaticScroll = true;
    try {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      if (disableAnimations) {
        _gridScrollController.jumpTo(target);
      } else {
        await _gridScrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        );
      }
    } finally {
      _isProgrammaticScroll = false;
    }
  }

  void _selectEmoji(EmojiEntry entry, {bool recordRecent = true}) {
    LayeredKeyboardScope.maybeOf(context)?.feedback
        .perform(KeyboardFeedbackType.press, key: _feedbackSample);
    widget.onEmojiSelected?.call(entry);
    if (recordRecent) {
      _emojiController.record(entry);
    }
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

  void _triggerBackspace({bool isRepeat = false}) {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      isRepeat ? KeyboardFeedbackType.repeat : KeyboardFeedbackType.press,
      key: const KeyBinding.backspace(),
    );
    final target = LayeredKeyboardInput.maybeOf(context)?.textTarget.value;
    if (target != null) {
      target.deleteSurrounding(1, 0);
    } else {
      widget.panelContext.controller.tapKey(const KeyBinding.backspace());
    }
  }

  void _startBackspaceRepeat() {
    _stopBackspaceRepeat();
    _triggerBackspace();
    _backspaceDelayTimer = Timer(const Duration(milliseconds: 400), () {
      _backspaceRepeatTimer = Timer.periodic(
        const Duration(milliseconds: 55),
        (_) => _triggerBackspace(isRepeat: true),
      );
    });
  }

  void _showMode(_EmojiPanelMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _hasChangedMode = true;
    });
  }

  void _stopBackspaceRepeat() {
    _backspaceDelayTimer?.cancel();
    _backspaceDelayTimer = null;
    _backspaceRepeatTimer?.cancel();
    _backspaceRepeatTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;

    final sections = _buildSections();
    final activeIndex = sections.isEmpty
        ? 0
        : _activeCategoryIndex.clamp(0, sections.length - 1);

    return ColoredBox(
      color: theme.backgroundColor,
      child: Column(
        children: [
          _buildTopBar(theme, scale, sections, activeIndex),
          Expanded(
            child: _FadeIn(
              key: ValueKey(_mode),
              isEnabled: _hasChangedMode,
              child: _mode == _EmojiPanelMode.emoji
                  ? _buildEmojiGrid(theme, scale, sections)
                  : _buildKaomojiGrid(theme, scale),
            ),
          ),
          _buildBottomBar(theme, scale),
        ],
      ),
    );
  }

  Widget _buildTopBar(
    KeyboardTheme theme,
    double scale,
    List<_EmojiSection> sections,
    int activeIndex,
  ) {
    final buttonSize = _topButtonSize * scale;
    final collapseDistance = _collapseDistance * scale;
    final collapse = (_categoryScrollOffset / collapseDistance).clamp(0.0, 1.0);
    final expandedWidth = _searchPillWidth * scale;
    final searchWidth = expandedWidth - (expandedWidth - buttonSize) * collapse;
    final labelOpacity = (1.0 - collapse * 2.0).clamp(0.0, 1.0);
    final hintColor =
        theme.hintColor ?? theme.textColor.withValues(alpha: 0.65);
    final actionSurface = theme.actionKeyColor ?? theme.keyColor;

    return SizedBox(
      height: 48.0 * scale,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.0 * scale),
        child: Row(
          children: [
            _CircleIconButton(
              key: const ValueKey('emoji-panel-back'),
              size: buttonSize,
              backgroundColor: actionSurface,
              icon: KeyboardIcons.arrowBack,
              iconColor: theme.actionIconColor ?? theme.textColor,
              iconSize: 20.0 * scale,
              semanticLabel: 'Close emoji panel',
              onTap: widget.panelContext.close,
            ),
            if (widget.searchPanelId != null) ...[
              SizedBox(width: 8.0 * scale),
              Semantics(
                button: true,
                label: 'Search emoji',
                child: GestureDetector(
                  key: const ValueKey('emoji-panel-search-pill'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.panelContext.controller.openPanel(
                    widget.searchPanelId!,
                  ),
                  child: Container(
                    width: searchWidth,
                    height: buttonSize,
                    padding: EdgeInsets.symmetric(
                      horizontal: (10.0 - 2.0 * collapse) * scale,
                    ),
                    decoration: BoxDecoration(
                      color: theme.actionKeyColor,
                      borderRadius: BorderRadius.circular(buttonSize / 2),
                    ),
                    child: ClipRect(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            KeyboardIcons.search,
                            size: 18.0 * scale,
                            color: theme.actionIconColor ?? theme.textColor,
                          ),
                          if (labelOpacity > 0.01)
                            Flexible(
                              child: Padding(
                                padding: EdgeInsets.only(left: 6.0 * scale),
                                child: Opacity(
                                  opacity: labelOpacity,
                                  child: Text(
                                    'Search',
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                      color: hintColor,
                                      fontSize: 14.0 * scale,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            SizedBox(width: 6.0 * scale),
            Expanded(
              child: ListView.separated(
                key: const ValueKey('emoji-panel-categories'),
                controller: _categoryScrollController,
                scrollDirection: Axis.horizontal,
                primary: false,
                itemCount: sections.length,
                separatorBuilder: (_, _) =>
                    SizedBox(width: _tabSpacing * scale),
                itemBuilder: (context, index) {
                  final section = sections[index];
                  final isSelected =
                      _mode == _EmojiPanelMode.emoji && index == activeIndex;
                  return Center(
                    child: _CircleIconButton(
                      key: ValueKey('emoji-category-${section.id}'),
                      size: buttonSize,
                      backgroundColor: isSelected
                          ? actionSurface
                          : const Color(0x00000000),
                      icon: section.icon,
                      iconColor: isSelected
                          ? theme.textColor
                          : (theme.actionIconColor ?? theme.textColor)
                                .withValues(alpha: 0.7),
                      iconSize: 20.0 * scale,
                      semanticLabel: section.label,
                      selected: isSelected,
                      onTap: () => _jumpToSection(index),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmojiGrid(
    KeyboardTheme theme,
    double scale,
    List<_EmojiSection> sections,
  ) {
    final headerColor =
        theme.hintColor ?? theme.textColor.withValues(alpha: 0.65);

    return LayoutBuilder(
      builder: (context, constraints) {
        _lastGridWidth = constraints.maxWidth;
        final cell = _cellExtent(constraints.maxWidth, scale);
        final emojiFontSize = (cell * 0.62).clamp(16.0, 32.0);

        return CustomScrollView(
          key: const ValueKey('emoji-panel-grid'),
          controller: _gridScrollController,
          primary: false,
          slivers: [
            for (final section in sections) ...[
              SliverToBoxAdapter(
                child: SizedBox(
                  height: _sectionHeaderHeight * scale,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0 * scale),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        section.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: headerColor,
                          fontSize: 12.0 * scale,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 8.0 * scale),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _columns,
                    mainAxisExtent: cell,
                  ),
                  delegate: SliverChildBuilderDelegate((context, i) {
                    final entry = section.emojis[i];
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
                            style: TextStyle(fontSize: emojiFontSize),
                          ),
                        ),
                      ),
                    );
                  }, childCount: section.emojis.length),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildKaomojiGrid(KeyboardTheme theme, double scale) {
    return GridView.builder(
      key: const ValueKey('emoji-panel-kaomoji-grid'),
      primary: false,
      padding: EdgeInsets.all(8.0 * scale),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6.0 * scale,
        crossAxisSpacing: 6.0 * scale,
        childAspectRatio: 2.6,
      ),
      itemCount: widget.kaomoji.length,
      itemBuilder: (context, index) {
        final entry = widget.kaomoji[index];
        return Semantics(
          button: true,
          label: entry.name,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _selectEmoji(entry, recordRecent: false),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.keyColor,
                borderRadius: BorderRadius.circular(10.0 * scale),
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6.0 * scale),
                  child: Text(
                    entry.char,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: 13.0 * scale,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar(KeyboardTheme theme, double scale) {
    final pillHeight = 32.0 * scale;
    final actionSurface = theme.actionKeyColor ?? theme.keyColor;
    final inactiveColor = (theme.actionIconColor ?? theme.textColor).withValues(
      alpha: 0.7,
    );

    return SizedBox(
      height: 44.0 * scale,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 10.0 * scale),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Return to letters',
              child: GestureDetector(
                key: const ValueKey('emoji-panel-abc'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.panelContext.close,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.0 * scale,
                    vertical: 6.0 * scale,
                  ),
                  child: Text(
                    'ABC',
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: 13.0 * scale,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ModePill(
                    key: const ValueKey('emoji-mode-emoji'),
                    height: pillHeight,
                    scale: scale,
                    selected: _mode == _EmojiPanelMode.emoji,
                    activeColor: actionSurface,
                    inactiveColor: theme.keyColor,
                    semanticLabel: 'Emoji',
                    onTap: () => _showMode(_EmojiPanelMode.emoji),
                    child: Icon(
                      KeyboardIcons.sentimentSatisfied,
                      size: 18.0 * scale,
                      color: _mode == _EmojiPanelMode.emoji
                          ? theme.textColor
                          : inactiveColor,
                    ),
                  ),
                  if (widget.showKaomojiTab && widget.kaomoji.isNotEmpty) ...[
                    SizedBox(width: 8.0 * scale),
                    _ModePill(
                      key: const ValueKey('emoji-mode-kaomoji'),
                      height: pillHeight,
                      scale: scale,
                      selected: _mode == _EmojiPanelMode.kaomoji,
                      activeColor: actionSurface,
                      inactiveColor: theme.keyColor,
                      semanticLabel: 'Emoticons',
                      onTap: () => _showMode(_EmojiPanelMode.kaomoji),
                      child: Text(
                        ':-)',
                        style: TextStyle(
                          color: _mode == _EmojiPanelMode.kaomoji
                              ? theme.textColor
                              : inactiveColor,
                          fontSize: 13.0 * scale,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Semantics(
              button: true,
              label: 'Backspace',
              onTap: _triggerBackspace,
              child: Listener(
                key: const ValueKey('emoji-panel-backspace'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _startBackspaceRepeat(),
                onPointerUp: (_) => _stopBackspaceRepeat(),
                onPointerCancel: (_) => _stopBackspaceRepeat(),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.0 * scale,
                    vertical: 6.0 * scale,
                  ),
                  child: Icon(
                    KeyboardIcons.backspace,
                    size: 20.0 * scale,
                    color: theme.actionIconColor ?? theme.textColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmojiSection {
  const _EmojiSection({
    required this.id,
    required this.label,
    required this.icon,
    required this.emojis,
  });

  final String id;
  final String label;
  final IconData icon;
  final List<EmojiEntry> emojis;
}

/// How long the panel's own buttons and grids take to change.
const Duration _changeDuration = Duration(milliseconds: 160);

/// Fades [child] in once, when it first appears.
class _FadeIn extends StatelessWidget {
  const _FadeIn({super.key, required this.isEnabled, required this.child});

  final bool isEnabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: isEnabled ? 0 : 1, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _changeDuration,
    curve: Curves.easeOut,
    builder: (context, opacity, child) =>
        Opacity(opacity: opacity, child: child),
    child: child,
  );
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    super.key,
    required this.size,
    required this.backgroundColor,
    required this.icon,
    required this.iconColor,
    required this.iconSize,
    required this.semanticLabel,
    required this.onTap,
    this.selected = false,
  });

  final double size;
  final Color backgroundColor;
  final IconData icon;
  final Color iconColor;
  final double iconSize;
  final String semanticLabel;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : _changeDuration,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    super.key,
    required this.height,
    required this.scale,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
  });

  final double height;
  final double scale;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final String semanticLabel;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : _changeDuration,
          height: height,
          width: 56.0 * scale,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(
              selected ? height / 2 : 10.0 * scale,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
