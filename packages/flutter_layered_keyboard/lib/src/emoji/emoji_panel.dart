import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'emoji_button.dart';
import 'emoji_data.dart';
import 'emoji_panel_controller.dart';
import 'emoji_search_panel.dart';

enum _EmojiPanelMode { emoji, kaomoji }

/// A Gboard-style emoji picker panel for `LayeredKeyboard`.
///
/// Features a top bar with a back button, a search pill that shrinks to an
/// icon button as the category strip is scrolled left, a vertically scrollable
/// categorized emoji grid with recent emojis, an optional kaomoji (`:-)`) mode
/// with its own categorized grid, text tabs and no search, and a bottom bar
/// with `ABC` and repeating Backspace that hides while the grid scrolls down.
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
    this.kaomojiCategories = EmojiCatalog.defaultKaomojiCategories,
    this.searchPanelId = defaultSearchPanelId,
    this.onEmojiSelected,
    this.showKaomojiTab = true,
    this.emojiFontFamily,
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
    double searchHeaderHeight = 172,
    EmojiPanelController? controller,
    List<EmojiCategory> categories = EmojiCatalog.defaultCategories,
    List<EmojiCategory> kaomojiCategories =
        EmojiCatalog.defaultKaomojiCategories,
    ValueChanged<EmojiEntry>? onEmojiSelected,
    bool showKaomojiTab = true,
    String? emojiFontFamily,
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
          kaomojiCategories: kaomojiCategories,
          searchPanelId: searchPanelId,
          onEmojiSelected: onEmojiSelected,
          showKaomojiTab: showKaomojiTab,
          emojiFontFamily: emojiFontFamily,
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
          emojiFontFamily: emojiFontFamily,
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

  /// Emoticon categories shown as sections when the `:-)` tab is active.
  final List<EmojiCategory> kaomojiCategories;

  /// Panel id opened when the search pill is tapped, or null to hide search.
  final String? searchPanelId;

  /// Called when an emoji or kaomoji is tapped.
  final ValueChanged<EmojiEntry>? onEmojiSelected;

  /// Whether the `:-)` kaomoji mode tab is shown in the bottom bar.
  final bool showKaomojiTab;

  /// Font family emoji glyphs are drawn with, or null for the platform's
  /// emoji font. Kaomoji are text and always use the ambient font.
  final String? emojiFontFamily;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  static const int _columns = 9;
  static const double _sectionHeaderHeight = 28.0;
  static const double _collapseDistance = 48.0;
  static const double _searchPillWidth = 108.0;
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
  final ScrollController _kaomojiScrollController = ScrollController();

  /// Global keys of the kaomoji text tabs, to reveal the active one.
  final Map<String, GlobalKey> _kaomojiTabKeys = {};

  /// How far the search pill has shrunk to its icon, from 0 to 1.
  double _searchCollapse = 0.0;
  int _activeCategoryIndex = 0;
  int _activeKaomojiIndex = 0;
  _EmojiPanelMode _mode = _EmojiPanelMode.emoji;
  bool _isProgrammaticScroll = false;

  /// Whether the grid on show replaced another, and so fades in.
  bool _hasChangedMode = false;

  /// Whether the bottom bar is out of the way of a grid scrolled down.
  bool _isBottomBarHidden = false;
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
    _kaomojiScrollController.addListener(_onKaomojiScroll);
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
    _kaomojiScrollController.removeListener(_onKaomojiScroll);
    _categoryScrollController.dispose();
    _gridScrollController.dispose();
    _kaomojiScrollController.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  void _onCategoryScroll() {
    if (!_categoryScrollController.hasClients) return;
    final offset = _categoryScrollController.offset;
    final metrics = KeyboardBarMetrics.of(
      LayeredKeyboardScope.of(context),
      placement: KeyboardBarPlacement.panelTop,
    );
    // A strip with little to scroll still shrinks the pill to its icon at the
    // end. The lower limit keeps the pill from jumping there.
    final distance = _collapsedScrollExtent(metrics).clamp(
      _collapseDistance / 2 * metrics.scale,
      _collapseDistance * metrics.scale,
    );
    final collapse = (offset / distance).clamp(0.0, 1.0);
    if (collapse != _searchCollapse) {
      setState(() => _searchCollapse = collapse);
    }
  }

  /// The room that the search pill has yet to give up to the strip.
  double _remainingSearchRoom(KeyboardBarMetrics metrics) =>
      widget.searchPanelId == null
      ? 0.0
      : (_searchPillWidth * metrics.scale - metrics.buttonSize) *
            (1 - _searchCollapse);

  /// How far the category strip scrolls once the pill is only its icon.
  double _collapsedScrollExtent(KeyboardBarMetrics metrics) => math.max(
    0.0,
    _categoryScrollController.position.maxScrollExtent -
        _remainingSearchRoom(metrics),
  );

  /// Every kaomoji character the panel knows, to tell recents apart:
  /// kaomoji recents show in the kaomoji mode, emoji recents in the
  /// emoji mode, though both come from the one recent list.
  Set<String> get _kaomojiChars => {
    for (final category in widget.kaomojiCategories)
      for (final entry in category.emojis) entry.char,
  };

  List<_EmojiSection> _buildSections() {
    final kaomojiChars = _kaomojiChars;
    final recents = [
      for (final entry in _shownRecents)
        if (!kaomojiChars.contains(entry.char)) entry,
    ];
    return [
      if (recents.isNotEmpty)
        _EmojiSection(
          id: 'recent',
          label: 'Recent Emoji',
          icon: KeyboardIcons.schedule,
          emojis: recents,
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

  /// Hides the bottom bar while the user scrolls down, and shows it again on
  /// the way up and at the top.
  ///
  /// This runs for screen reader users too: the bar excludes focus while
  /// hidden, so a remote cannot land on it, and scrolling up or reaching
  /// the top always brings it back.
  bool _onGridNotification(ScrollNotification notification) {
    final isHidden = switch (notification) {
      UserScrollNotification(direction: ScrollDirection.reverse) => true,
      UserScrollNotification(direction: ScrollDirection.forward) => false,
      ScrollUpdateNotification() when notification.metrics.extentBefore <= 0 =>
        false,
      _ => _isBottomBarHidden,
    };
    if (isHidden != _isBottomBarHidden) {
      setState(() => _isBottomBarHidden = isHidden);
    }
    return false;
  }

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
    final metrics = KeyboardBarMetrics.of(
      LayeredKeyboardScope.of(context),
      placement: KeyboardBarPlacement.panelTop,
    );
    final tabWidth = metrics.buttonSize + metrics.buttonMargin.horizontal;
    final position = _categoryScrollController.position;
    final viewport = position.viewportDimension + _remainingSearchRoom(metrics);
    final maxOffset = _collapsedScrollExtent(metrics);
    final tabCenter = (index + 0.5) * tabWidth;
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
      _isBottomBarHidden = false;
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

  /// The kaomoji sections that have anything to show: recent kaomoji
  /// first when there are any, then the categories.
  List<_EmojiSection> get _kaomojiSections {
    final kaomojiChars = _kaomojiChars;
    final recents = [
      for (final entry in _shownRecents)
        if (kaomojiChars.contains(entry.char)) entry,
    ];
    return [
      if (recents.isNotEmpty)
        _EmojiSection(
          id: 'kaomoji-recent',
          label: 'Recent',
          icon: KeyboardIcons.schedule,
          emojis: recents,
        ),
      for (final category in widget.kaomojiCategories)
        if (category.emojis.isNotEmpty)
          _EmojiSection(
            id: category.id,
            label: category.label,
            icon: category.icon,
            emojis: category.emojis,
          ),
    ];
  }

  double _lastKaomojiWidth = 390.0;

  /// The height of one kaomoji cell at [width]: three across, the
  /// height of their text line.
  double _kaomojiCellHeight(double width, double scale) {
    final usable = (width - 28.0 * scale).clamp(90.0, double.infinity);
    return usable / 3 / 2.6;
  }

  List<double> _kaomojiOffsets(
    List<_EmojiSection> sections,
    double cellHeight,
    double scale,
  ) {
    final headerHeight = _sectionHeaderHeight * scale;
    final spacing = 6.0 * scale;
    final offsets = <double>[];
    var y = 0.0;
    for (final section in sections) {
      offsets.add(y);
      final rows = (section.emojis.length + 2) ~/ 3;
      y += headerHeight + rows * cellHeight + (rows - 1) * spacing;
    }
    return offsets;
  }

  void _onKaomojiScroll() {
    if (_isProgrammaticScroll || !_kaomojiScrollController.hasClients) {
      return;
    }
    final scale = widget.panelContext.scaleFactor;
    final sections = _kaomojiSections;
    if (sections.isEmpty) return;

    final cell = _kaomojiCellHeight(_lastKaomojiWidth, scale);
    final offsets = _kaomojiOffsets(sections, cell, scale);
    final scrollY = _kaomojiScrollController.offset + (12.0 * scale);

    var index = 0;
    for (var i = 0; i < offsets.length; i++) {
      if (scrollY >= offsets[i]) {
        index = i;
      } else {
        break;
      }
    }
    if (index != _activeKaomojiIndex) {
      setState(() => _activeKaomojiIndex = index);
      _revealKaomojiTab(index);
    }
  }

  GlobalKey _kaomojiTabKey(String id) =>
      _kaomojiTabKeys.putIfAbsent(id, () => GlobalKey());

  /// Scrolls the text tabs so that tab [index] is in view.
  void _revealKaomojiTab(int index) {
    final sections = _kaomojiSections;
    if (index < 0 || index >= sections.length) return;
    final key = _kaomojiTabKeys[sections[index].id];
    final tabContext = key?.currentContext;
    if (tabContext == null) return;
    Scrollable.ensureVisible(
      tabContext,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _jumpToKaomojiSection(int index) async {
    final scale = widget.panelContext.scaleFactor;
    final sections = _kaomojiSections;
    if (index < 0 || index >= sections.length) return;
    setState(() => _activeKaomojiIndex = index);
    _revealKaomojiTab(index);
    if (!_kaomojiScrollController.hasClients) return;

    final cell = _kaomojiCellHeight(_lastKaomojiWidth, scale);
    final offsets = _kaomojiOffsets(sections, cell, scale);
    final target = offsets[index].clamp(
      0.0,
      _kaomojiScrollController.position.maxScrollExtent,
    );

    _isProgrammaticScroll = true;
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        _kaomojiScrollController.jumpTo(target);
      } else {
        await _kaomojiScrollController.animateTo(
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
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: _feedbackSample,
      ),
    );
    widget.onEmojiSelected?.call(entry);
    if (recordRecent && !widget.panelContext.controller.isPrivate) {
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
      KeyboardFeedbackEvent(
        isRepeat ? KeyboardFeedbackType.repeat : KeyboardFeedbackType.press,
        key: const KeyBinding.backspace(),
      ),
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
      _isBottomBarHidden = false;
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

    final barHeight = KeyboardBarMetrics.of(
      LayeredKeyboardScope.of(context),
      placement: KeyboardBarPlacement.panelBottom,
    ).height;

    return ColoredBox(
      color: theme.backgroundColor,
      child: Column(
        children: [
          _buildTopBar(theme, sections, activeIndex),
          Expanded(
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onGridNotification,
                      child: _FadeIn(
                        key: ValueKey(_mode),
                        isEnabled: _hasChangedMode,
                        child: _mode == _EmojiPanelMode.emoji
                            ? _buildEmojiGrid(theme, scale, sections, barHeight)
                            : _buildKaomojiGrid(theme, scale, barHeight),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _HidingBar(
                      isHidden: _isBottomBarHidden,
                      child: ColoredBox(
                        color: theme.backgroundColor,
                        child: _buildBottomBar(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(
    KeyboardTheme theme,
    List<_EmojiSection> sections,
    int activeIndex,
  ) {
    final metrics = KeyboardBarMetrics.of(
      LayeredKeyboardScope.of(context),
      placement: KeyboardBarPlacement.panelTop,
    );
    if (_mode == _EmojiPanelMode.kaomoji) {
      // Kaomoji have text tabs and no search: the categories by name
      // instead of the search pill and the icon strip.
      final kaomojiSections = _kaomojiSections;
      final active = kaomojiSections.isEmpty
          ? 0
          : _activeKaomojiIndex.clamp(0, kaomojiSections.length - 1);
      return KeyboardPanelHeader(
        backSemanticLabel: 'Close emoji panel',
        onBack: widget.panelContext.close,
        children: [
          Expanded(
            child: ListView.builder(
              key: const ValueKey('emoji-panel-kaomoji-tabs'),
              scrollDirection: Axis.horizontal,
              primary: false,
              itemCount: kaomojiSections.length,
              itemBuilder: (context, index) {
                final section = kaomojiSections[index];
                return KeyedSubtree(
                  key: _kaomojiTabKey(section.id),
                  child: KeyboardBarButton(
                    key: ValueKey('emoji-kaomoji-tab-${section.id}'),
                    label: section.label,
                    semanticLabel: section.label,
                    selected: index == active,
                    onPressed: () => _jumpToKaomojiSection(index),
                  ),
                );
              },
            ),
          ),
        ],
      );
    }
    return KeyboardPanelHeader(
      backSemanticLabel: 'Close emoji panel',
      onBack: widget.panelContext.close,
      children: [
        if (widget.searchPanelId case final searchPanelId?)
          _SearchPill(
            theme: theme,
            metrics: metrics,
            expandedWidth: _searchPillWidth * metrics.scale,
            collapse: _searchCollapse,
            onTap: () =>
                widget.panelContext.controller.openPanel(searchPanelId),
          ),
        Expanded(
          child: ListView.builder(
            key: const ValueKey('emoji-panel-categories'),
            controller: _categoryScrollController,
            scrollDirection: Axis.horizontal,
            primary: false,
            itemCount: sections.length,
            itemBuilder: (context, index) {
              final section = sections[index];
              return KeyboardBarButton(
                key: ValueKey('emoji-category-${section.id}'),
                icon: section.icon,
                semanticLabel: section.label,
                selected:
                    _mode == _EmojiPanelMode.emoji && index == activeIndex,
                onPressed: () => _jumpToSection(index),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmojiGrid(
    KeyboardTheme theme,
    double scale,
    List<_EmojiSection> sections,
    double barHeight,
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
                    return EmojiButton(
                      semanticLabel: entry.name,
                      scale: scale,
                      onPressed: () => _selectEmoji(entry),
                      child: Text(
                        entry.char,
                        style: TextStyle(
                          fontSize: emojiFontSize,
                          fontFamily: widget.emojiFontFamily,
                        ),
                      ),
                    );
                  }, childCount: section.emojis.length),
                ),
              ),
            ],
            // The last row can scroll clear of the bar.
            SliverToBoxAdapter(child: SizedBox(height: barHeight)),
          ],
        );
      },
    );
  }

  Widget _buildKaomojiGrid(
    KeyboardTheme theme,
    double scale,
    double barHeight,
  ) {
    final headerColor =
        theme.hintColor ?? theme.textColor.withValues(alpha: 0.65);
    final sections = _kaomojiSections;

    return LayoutBuilder(
      builder: (context, constraints) {
        _lastKaomojiWidth = constraints.maxWidth;
        final cellHeight = _kaomojiCellHeight(constraints.maxWidth, scale);

        return CustomScrollView(
          key: const ValueKey('emoji-panel-kaomoji-grid'),
          controller: _kaomojiScrollController,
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
                    crossAxisCount: 3,
                    mainAxisSpacing: 6.0 * scale,
                    crossAxisSpacing: 6.0 * scale,
                    mainAxisExtent: cellHeight,
                  ),
                  delegate: SliverChildBuilderDelegate((context, i) {
                    final entry = section.emojis[i];
                    return EmojiButton(
                      semanticLabel: entry.name,
                      scale: scale,
                      color: theme.keyColor,
                      onPressed: () => _selectEmoji(entry),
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
                    );
                  }, childCount: section.emojis.length),
                ),
              ),
            ],
            // The last row can scroll clear of the bar.
            SliverToBoxAdapter(child: SizedBox(height: barHeight)),
          ],
        );
      },
    );
  }

  Widget _buildBottomBar() {
    return KeyboardBar(
      placement: KeyboardBarPlacement.panelBottom,
      children: [
        KeyboardBarButton(
          key: const ValueKey('emoji-panel-abc'),
          label: 'ABC',
          semanticLabel: widget.panelContext.strings.returnToLetters,
          onPressed: widget.panelContext.close,
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              KeyboardBarButton(
                key: const ValueKey('emoji-mode-emoji'),
                icon: KeyboardIcons.sentimentSatisfied,
                semanticLabel: widget.panelContext.strings.emoji,
                selected: _mode == _EmojiPanelMode.emoji,
                onPressed: () => _showMode(_EmojiPanelMode.emoji),
              ),
              if (widget.showKaomojiTab &&
                  widget.kaomojiCategories.any(
                    (category) => category.emojis.isNotEmpty,
                  ))
                KeyboardBarButton(
                  key: const ValueKey('emoji-mode-kaomoji'),
                  label: ':-)',
                  semanticLabel: widget.panelContext.strings.emoticons,
                  selected: _mode == _EmojiPanelMode.kaomoji,
                  onPressed: () => _showMode(_EmojiPanelMode.kaomoji),
                ),
            ],
          ),
        ),
        KeyboardBarButton(
          key: const ValueKey('emoji-panel-backspace'),
          icon: KeyboardIcons.backspace,
          semanticLabel: widget.panelContext.strings.backspace,
          onPressed: _triggerBackspace,
          onHoldChanged: (isHeld) =>
              isHeld ? _startBackspaceRepeat() : _stopBackspaceRepeat(),
        ),
      ],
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

/// Slides [child] down out of view while [isHidden].
class _HidingBar extends StatelessWidget {
  const _HidingBar({required this.isHidden, required this.child});

  final bool isHidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: isHidden,
    child: ExcludeFocus(
      excluding: isHidden,
      child: AnimatedSlide(
        offset: Offset(0, isHidden ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: child,
      ),
    ),
  );
}

/// The button that opens the search, which shrinks to its icon as the
/// categories beside it scroll.
class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.theme,
    required this.metrics,
    required this.expandedWidth,
    required this.collapse,
    required this.onTap,
  });

  final KeyboardTheme theme;
  final KeyboardBarMetrics metrics;
  final double expandedWidth;

  /// How far it has shrunk, from 0 to 1.
  final double collapse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scale = metrics.scale;
    final size = metrics.buttonSize;
    final labelOpacity = (1.0 - collapse * 2.0).clamp(0.0, 1.0);
    return Semantics(
      button: true,
      label: LayeredKeyboardScope.of(context).strings.searchEmoji,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: metrics.buttonMargin,
          child: Container(
            key: const ValueKey('emoji-panel-search-pill'),
            width: expandedWidth - (expandedWidth - size) * collapse,
            height: size,
            padding: EdgeInsets.symmetric(
              horizontal: (10.0 - 2.0 * collapse) * scale,
            ),
            decoration: ShapeDecoration(
              color: theme.actionKeyColor ?? theme.keyColor,
              shape: const StadiumBorder(),
            ),
            child: ClipRect(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LayeredKeyboardScope.of(
                      context,
                    ).resolveIcon(KeyboardIcons.search),
                    size: 20.0 * scale,
                    color: theme.actionIconColor ?? theme.textColor,
                  ),
                  if (labelOpacity > 0.01)
                    Flexible(
                      child: Padding(
                        padding: EdgeInsets.only(left: 6.0 * scale),
                        child: Opacity(
                          opacity: labelOpacity,
                          child: Text(
                            LayeredKeyboardScope.of(context).strings.search,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              color:
                                  theme.hintColor ??
                                  theme.textColor.withValues(alpha: 0.65),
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
    );
  }
}
