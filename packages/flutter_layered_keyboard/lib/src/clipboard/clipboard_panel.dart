import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input.dart';
import '../input/text_editing_controller_target.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_panel.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/key_motion.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'clipboard_panel_controller.dart';

/// A panel of the texts cut or copied with the keyboard.
///
/// Register it yourself with [panels]; the keyboard does not add it:
///
/// ```dart
/// // Keep the map and the controller out of `build`.
/// final clipboard = ClipboardPanelController(store: myStore);
/// final clipboardPanels = ClipboardPanel.panels(controller: clipboard);
///
/// LayeredKeyboardInput(
///   clipboard: clipboard,
///   keyboardBuilder: (context, details) => LayeredKeyboard(
///     controller: details.controller,
///     panels: clipboardPanels,
///     toolbar: KeyboardToolbar(
///       items: [
///         KeyboardToolbarItem(
///           semanticLabel: 'Clipboard',
///           icon: KeyboardIcons.assignment,
///           action: const KeyboardAction.openPanel(
///             ClipboardPanel.defaultPanelId,
///           ),
///         ),
///       ],
///     ),
///   ),
///   child: child,
/// );
/// ```
///
/// Tapping a card inserts its text into the focused field, without closing
/// the panel. A long press starts selecting cards instead: in that mode a
/// tap selects or deselects, and the header deletes or pins the selection
/// at once. Pinning and deleting one card are also custom semantics actions
/// on it. The header switch turns keeping off, which shows what the
/// clipboard does and a button to turn it on again, and keeps pinned
/// entries for then. While the keyboard is private nothing is added, and
/// the panel says so in one line; entries from before stay usable.
class ClipboardPanel extends StatefulWidget {
  /// Creates a clipboard panel.
  const ClipboardPanel({
    super.key,
    required this.panelContext,
    this.controller,
  });

  /// Builds a ready-to-register panel map holding [ClipboardPanel] sharing
  /// [controller], or one it creates when left out.
  ///
  /// The map also holds the panel behind the Add buttons, above the keys
  /// of the layer named [keyLayerName], where a preset can be typed.
  static Map<String, KeyboardPanel> panels({
    ClipboardPanelController? controller,
    String keyLayerName = 'default',
  }) {
    final shared = controller ?? ClipboardPanelController();
    return {
      defaultPanelId: KeyboardPanel(
        keepsToolbar: false,
        semanticLabel: 'Clipboard',
        builder: (context, panelContext) =>
            ClipboardPanel(panelContext: panelContext, controller: shared),
      ),
      addPanelId: KeyboardPanel(
        keepsToolbar: false,
        keyLayerName: keyLayerName,
        headerHeight: _addHeaderHeight,
        semanticLabel: 'Add to clipboard',
        builder: (context, panelContext) =>
            _ClipboardAddPanel(panelContext: panelContext, controller: shared),
      ),
    };
  }

  /// Default panel id for the clipboard panel.
  static const String defaultPanelId = 'clipboard';

  /// Panel id of the panel behind the Add buttons.
  static const String addPanelId = 'clipboard-add';

  /// Height of the add panel above the keys, before scaling.
  static const double _addHeaderHeight = 124;

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// Optional controller holding the entries.
  final ClipboardPanelController? controller;

  @override
  State<ClipboardPanel> createState() => _ClipboardPanelState();
}

class _ClipboardPanelState extends State<ClipboardPanel> {
  static const KeyBinding _feedbackSample = KeyBinding(
    action: KeyboardAction.character(''),
  );

  ClipboardPanelController? _ownedController;

  /// Whether cards are being selected for a batch pin or delete.
  bool _isEditing = false;

  /// Texts of the selected cards, in no particular order.
  final Set<String> _selectedTexts = <String>{};

  ClipboardPanelController get _clipboardController =>
      widget.controller ?? (_ownedController ??= ClipboardPanelController());

  @override
  void didUpdateWidget(ClipboardPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.panelContext;
    final now = widget.panelContext;
    if (!identical(before.controller, now.controller) ||
        before.panelId != now.panelId) {
      before.controller.setPanelBackHandler(before.panelId, null);
      _syncBackHandler();
    }
  }

  @override
  void dispose() {
    // A plain field assignment on the controller, so nothing here can
    // notify while the keyboard is being torn down.
    widget.panelContext.controller.setPanelBackHandler(
      widget.panelContext.panelId,
      null,
    );
    _ownedController?.dispose();
    super.dispose();
  }

  /// Lets back leave selecting mode before it closes the panel.
  void _syncBackHandler() {
    widget.panelContext.controller.setPanelBackHandler(
      widget.panelContext.panelId,
      _isEditing ? _handlePanelBack : null,
    );
  }

  bool _handlePanelBack() {
    if (!_isEditing || !mounted) return false;
    _exitEditMode();
    return true;
  }

  void _exitEditMode() {
    setState(() {
      _isEditing = false;
      _selectedTexts.clear();
    });
    _syncBackHandler();
  }

  /// Turns keeping on or off. Turning off also leaves selecting mode.
  void _setEnabled(bool value) {
    _clipboardController.isEnabled = value;
    if (!value && (_isEditing || _selectedTexts.isNotEmpty)) {
      setState(() {
        _isEditing = false;
        _selectedTexts.clear();
      });
      _syncBackHandler();
    }
  }

  void _insert(ClipboardEntry entry) {
    LayeredKeyboardScope.maybeOf(context)?.feedback.perform(
      const KeyboardFeedbackEvent(
        KeyboardFeedbackType.press,
        key: _feedbackSample,
      ),
    );
    final panel = widget.panelContext;
    final redirected = panel.controller.redirectedTextTarget;
    final target =
        redirected ?? LayeredKeyboardInput.maybeOf(context)?.textTarget.value;
    if (target != null) {
      target.commitText(entry.text);
    } else {
      panel.controller.tapKey(
        KeyBinding(
          action: KeyboardAction.character(entry.text),
          label: entry.text,
        ),
      );
    }
  }

  void _performFeedback(KeyboardFeedbackType type) {
    LayeredKeyboardScope.maybeOf(
      context,
    )?.feedback.perform(KeyboardFeedbackEvent(type));
  }

  /// Starts selecting, with [entry] selected.
  void _enterEditMode(ClipboardEntry entry) {
    _performFeedback(KeyboardFeedbackType.longPress);
    setState(() {
      _isEditing = true;
      _selectedTexts
        ..clear()
        ..add(entry.text);
    });
    _syncBackHandler();
  }

  /// Selects [entry] without leaving selecting mode.
  void _select(ClipboardEntry entry) {
    _performFeedback(KeyboardFeedbackType.longPress);
    setState(() => _selectedTexts.add(entry.text));
  }

  /// Selects or deselects [entry], as a tap in selecting mode does.
  void _toggleSelection(ClipboardEntry entry) {
    _performFeedback(KeyboardFeedbackType.press);
    setState(() {
      if (!_selectedTexts.remove(entry.text)) {
        _selectedTexts.add(entry.text);
      }
    });
  }

  /// Deletes the [selected] entries at once. Leaving selecting mode when
  /// nothing is left, as there is nothing more to select.
  void _deleteSelected(List<ClipboardEntry> selected) {
    _clipboardController.removeAll(selected);
    if (!mounted) return;
    if (_clipboardController.entries.isEmpty) {
      _exitEditMode();
    } else {
      setState(() => _selectedTexts.clear());
    }
  }

  /// Pins the [selected] entries, or unpins them when every one is pinned.
  void _pinOrUnpinSelected(List<ClipboardEntry> selected) {
    final controller = _clipboardController;
    if (selected.every((entry) => entry.isPinned)) {
      controller.unpinAll(selected);
    } else {
      controller.pinAll(selected);
    }
    if (mounted) setState(() => _selectedTexts.clear());
  }

  void _pinOrUnpin(ClipboardEntry entry) {
    final controller = _clipboardController;
    if (entry.isPinned) {
      controller.unpin(entry);
    } else {
      controller.pin(entry);
    }
  }

  /// Opens the panel above the keys where a preset can be typed and
  /// saved as a pinned entry, to insert later and again.
  void _openAddPanel() {
    if (widget.panelContext.controller.isPrivate) return;
    widget.panelContext.controller.openPanel(ClipboardPanel.addPanelId);
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final strings = panel.strings;

    return ColoredBox(
      color: theme.backgroundColor,
      child: ListenableBuilder(
        listenable: _clipboardController,
        builder: (context, _) {
          final clipboard = _clipboardController;
          final isEnabled = clipboard.isEnabled;
          final entries = clipboard.entries;
          final isPrivate = panel.controller.isPrivate;
          if (_selectedTexts.isNotEmpty) {
            // Entries can leave under the selection, by expiring or by an
            // action on one card; the selection follows what is left.
            final present = {for (final entry in entries) entry.text};
            _selectedTexts.removeWhere((text) => !present.contains(text));
          }
          final editing = _isEditing && isEnabled && entries.isNotEmpty;
          final selected = [
            for (final entry in entries)
              if (_selectedTexts.contains(entry.text)) entry,
          ];
          return Column(
            children: [
              if (editing)
                _buildEditHeader(selected, isPrivate)
              else
                KeyboardPanelHeader(
                  backSemanticLabel: strings.closeClipboardPanel,
                  onBack: panel.close,
                  title: strings.clipboard,
                  children: [
                    _buildSwitchButton(isEnabled),
                    if (isEnabled)
                      KeyboardBarButton(
                        key: const ValueKey('clipboard-panel-edit'),
                        icon: KeyboardIcons.edit,
                        semanticLabel: strings.editClipboard,
                        isProminent: true,
                        enabled: entries.isNotEmpty,
                        onPressed: () {
                          setState(() => _isEditing = true);
                          _syncBackHandler();
                        },
                      ),
                  ],
                ),
              if (isPrivate && isEnabled)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.0 * scale,
                    vertical: 4.0 * scale,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      strings.privateCopiesNotKept,
                      key: const ValueKey('clipboard-panel-private'),
                      style: TextStyle(
                        color:
                            theme.hintColor ??
                            theme.textColor.withValues(alpha: 0.65),
                        fontSize: 12.0 * scale,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: !isEnabled
                    ? _buildOff(theme, scale)
                    : entries.isEmpty
                    ? _buildEmpty(theme, scale, isPrivate)
                    : _buildCards(theme, scale, entries, editing),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The on/off switch of the header, as a toggle. Selected while keeping
  /// is on, and filled like the other header buttons of this panel.
  Widget _buildSwitchButton(bool isEnabled) {
    return KeyboardBarButton(
      key: const ValueKey('clipboard-panel-switch'),
      icon: isEnabled ? KeyboardIcons.toggleOn : KeyboardIcons.toggleOff,
      semanticLabel: isEnabled
          ? widget.panelContext.strings.turnClipboardOff
          : widget.panelContext.strings.turnClipboardOn,
      selected: isEnabled,
      isProminent: true,
      onPressed: () => _setEnabled(!isEnabled),
    );
  }

  /// The header while selecting: close instead of back, how many are
  /// selected, and delete, pin or unpin and add on the right.
  Widget _buildEditHeader(List<ClipboardEntry> selected, bool isPrivate) {
    final allPinned =
        selected.isNotEmpty && selected.every((entry) => entry.isPinned);
    return KeyboardPanelHeader(
      backIcon: KeyboardIcons.close,
      backSemanticLabel: widget.panelContext.strings.closeSelection,
      onBack: _exitEditMode,
      title: selected.isEmpty
          ? widget.panelContext.strings.selectItems
          : '${selected.length} ${widget.panelContext.strings.selected}',
      children: [
        KeyboardBarButton(
          key: const ValueKey('clipboard-panel-delete'),
          icon: KeyboardIcons.delete,
          semanticLabel: widget.panelContext.strings.deleteSelectedItems,
          isProminent: true,
          enabled: selected.isNotEmpty,
          onPressed: () => _deleteSelected(selected),
        ),
        KeyboardBarButton(
          key: const ValueKey('clipboard-panel-pin'),
          icon: KeyboardIcons.pushPin,
          semanticLabel: allPinned
              ? widget.panelContext.strings.unpinSelectedItems
              : widget.panelContext.strings.pinSelectedItems,
          isProminent: true,
          enabled: selected.isNotEmpty,
          onPressed: () => _pinOrUnpinSelected(selected),
        ),
        KeyboardBarButton(
          key: const ValueKey('clipboard-panel-add'),
          icon: KeyboardIcons.add,
          semanticLabel: widget.panelContext.strings.addFromClipboard,
          enabled: !isPrivate,
          onPressed: _openAddPanel,
        ),
      ],
    );
  }

  /// What keeping off shows: what the clipboard does, and turning it on.
  Widget _buildOff(KeyboardTheme theme, double scale) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(16.0 * scale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.panelContext.strings.clipboardKeepsForHour,
              key: const ValueKey('clipboard-panel-disabled'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    theme.hintColor ?? theme.textColor.withValues(alpha: 0.65),
                fontSize: 14.0 * scale,
              ),
            ),
            SizedBox(height: 12.0 * scale),
            KeyboardBarButton(
              key: const ValueKey('clipboard-panel-turn-on'),
              label: widget.panelContext.strings.turnOn,
              semanticLabel: widget.panelContext.strings.turnOnClipboard,
              isProminent: true,
              onPressed: () => _setEnabled(true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(KeyboardTheme theme, double scale, bool isPrivate) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(16.0 * scale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.panelContext.strings.noCopiedTextYet,
              key: const ValueKey('clipboard-panel-empty'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    theme.hintColor ?? theme.textColor.withValues(alpha: 0.65),
                fontSize: 14.0 * scale,
              ),
            ),
            SizedBox(height: 12.0 * scale),
            KeyboardBarButton(
              key: const ValueKey('clipboard-panel-add'),
              label: widget.panelContext.strings.add,
              semanticLabel: widget.panelContext.strings.addFromClipboard,
              isProminent: true,
              enabled: !isPrivate,
              onPressed: _openAddPanel,
            ),
          ],
        ),
      ),
    );
  }

  /// The cards under section headers: pinned entries under "Pinned" when
  /// there are any, the rest under "Recent". Within a section, two
  /// columns each fill from the top and the next card goes to the shorter
  /// one, by the height its text needs.
  Widget _buildCards(
    KeyboardTheme theme,
    double scale,
    List<ClipboardEntry> entries,
    bool editing,
  ) {
    final spacing = 10.0 * scale;
    final padding = 12.0 * scale;
    final pinned = [
      for (final entry in entries)
        if (entry.isPinned) entry,
    ];
    final recent = [
      for (final entry in entries)
        if (!entry.isPinned) entry,
    ];
    final sections = <(String, List<ClipboardEntry>)>[
      if (pinned.isNotEmpty) (widget.panelContext.strings.pinned, pinned),
      if (recent.isNotEmpty) (widget.panelContext.strings.recent, recent),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth - 2 * padding - spacing) / 2;
        double heightOf(ClipboardEntry entry) =>
            _cardHeight(context, entry, columnWidth, scale);
        Widget masonry(List<ClipboardEntry> sectionEntries) {
          final columns = <List<ClipboardEntry>>[[], []];
          final heights = [0.0, 0.0];
          for (final entry in sectionEntries) {
            final shorter = heights[0] <= heights[1] ? 0 : 1;
            columns[shorter].add(entry);
            heights[shorter] += heightOf(entry) + spacing;
          }
          Widget column(List<ClipboardEntry> columnEntries) {
            return Column(
              children: [
                for (var i = 0; i < columnEntries.length; i++) ...[
                  if (i > 0) SizedBox(height: spacing),
                  _buildCard(theme, scale, columnEntries[i], editing),
                ],
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: column(columns[0])),
              SizedBox(width: spacing),
              Expanded(child: column(columns[1])),
            ],
          );
        }

        return SingleChildScrollView(
          key: const ValueKey('clipboard-panel-grid'),
          primary: false,
          padding: EdgeInsets.all(padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < sections.length; i++) ...[
                if (i > 0) SizedBox(height: 20.0 * scale),
                Text(
                  sections[i].$1,
                  style: TextStyle(
                    color:
                        theme.hintColor ??
                        theme.textColor.withValues(alpha: 0.6),
                    fontSize: 13.0 * scale,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 8.0 * scale),
                masonry(sections[i].$2),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCard(
    KeyboardTheme theme,
    double scale,
    ClipboardEntry entry,
    bool editing,
  ) {
    return _ClipboardCard(
      key: ValueKey(entry.text),
      entry: entry,
      theme: theme,
      scale: scale,
      isSelected: editing && _selectedTexts.contains(entry.text),
      isSelecting: editing,
      onTap: editing ? () => _toggleSelection(entry) : () => _insert(entry),
      onLongPress: editing ? () => _select(entry) : () => _enterEditMode(entry),
      onPinOrUnpin: () => _pinOrUnpin(entry),
      onDelete: () => _clipboardController.remove(entry),
    );
  }

  /// The height [entry]'s card takes in a column [width] wide: its text at
  /// up to five lines, plus the card's padding.
  double _cardHeight(
    BuildContext context,
    ClipboardEntry entry,
    double width,
    double scale,
  ) {
    final fontSize = 15.0 * scale;
    var textWidth = width - 24.0 * scale;
    if (entry.isPinned) textWidth -= 18.0 * scale;
    if (textWidth <= 0) return 24.0 * scale;
    final painter = TextPainter(
      text: TextSpan(
        text: entry.text,
        style: TextStyle(fontSize: fontSize, height: 1.35),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 5,
    )..layout(maxWidth: textWidth);
    final height = painter.height + 24.0 * scale;
    painter.dispose();
    return height;
  }
}

/// One copied text. A tap inserts it, or selects it while the panel is
/// selecting; a long press starts or extends that selection. Pinning and
/// deleting the one card are custom semantics actions on it too.
///
/// It answers a press and a mouse like a key.
class _ClipboardCard extends StatefulWidget {
  const _ClipboardCard({
    super.key,
    required this.entry,
    required this.theme,
    required this.scale,
    required this.isSelected,
    required this.isSelecting,
    required this.onTap,
    required this.onLongPress,
    required this.onPinOrUnpin,
    required this.onDelete,
  });

  final ClipboardEntry entry;
  final KeyboardTheme theme;
  final double scale;

  /// Whether the card is among the selected ones.
  final bool isSelected;

  /// Whether the panel is selecting. While it is, every card shows a
  /// circle at its trailing edge: empty, or filled with a check when
  /// [isSelected]. The circle is overlaid, so nothing moves when the
  /// selection changes.
  final bool isSelecting;

  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onPinOrUnpin;
  final VoidCallback onDelete;

  @override
  State<_ClipboardCard> createState() => _ClipboardCardState();
}

class _ClipboardCardState extends State<_ClipboardCard> {
  static const KeyBinding _key = KeyBinding(action: KeyboardAction.noop());

  bool _isPressed = false;
  bool _isHovered = false;
  bool _isFocused = false;
  Timer? _releaseTimer;

  void _press() {
    _releaseTimer?.cancel();
    setState(() => _isPressed = true);
  }

  /// Ends the press a moment later, for a tap a scrolling grid reports
  /// only once it is over.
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
    final strings = scope.strings;
    final theme = widget.theme;
    final entry = widget.entry;
    final scale = widget.scale;
    final isStill = MediaQuery.disableAnimationsOf(context);
    final tint = theme.textColor.withValues(alpha: 0.08);
    final rest = theme.keyColor;
    final color = _isPressed
        ? theme.keyPressedColor
        : !_isHovered
        ? rest
        : Color.alphaBlend(tint, rest);
    final focusBorder =
        theme.focus?.border ??
        BorderSide(color: theme.textColor, width: 2 * scale);
    final region = theme.effectiveRegion;
    final accent = region.accentColor ?? theme.textColor;
    final onAccent = region.onAccentColor ?? theme.textColor;
    // The border is always drawn at the same width, transparent until the
    // card is focused, so selecting never moves a card.
    final borderColor = _isFocused
        ? focusBorder.color
        : const Color(0x00000000);

    Widget card = KeyMotion(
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
          borderRadius: BorderRadius.circular(14 * scale),
          border: Border.all(color: borderColor, width: 2 * scale),
        ),
        alignment: AlignmentDirectional.topStart,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.all(12.0 * scale),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (entry.isPinned) ...[
                    Icon(
                      scope.resolveIcon(KeyboardIcons.pushPin),
                      size: 14.0 * scale,
                      color:
                          theme.hintColor ??
                          theme.textColor.withValues(alpha: 0.65),
                    ),
                    SizedBox(width: 4.0 * scale),
                  ],
                  Expanded(
                    child: Text(
                      entry.text,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        color: theme.textColor,
                        fontSize: 15.0 * scale,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.isSelecting)
              PositionedDirectional(
                top: 0,
                bottom: 0,
                end: 10.0 * scale,
                child: Center(
                  child: Container(
                    width: 28.0 * scale,
                    height: 28.0 * scale,
                    decoration: BoxDecoration(
                      color: widget.isSelected
                          ? accent
                          : const Color(0x00000000),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.isSelected
                            ? accent
                            : theme.textColor.withValues(alpha: 0.45),
                        width: 2.0 * scale,
                      ),
                    ),
                    child: widget.isSelected
                        ? Icon(
                            scope.resolveIcon(KeyboardIcons.done),
                            size: 16.0 * scale,
                            color: onAccent,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    card = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      onTap: widget.onTap,
      onLongPress: () {
        _release();
        widget.onLongPress();
      },
      child: card,
    );

    if (scope.enableFocusNavigation) {
      card = FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap(),
          ),
        },
        child: card,
      );
    }

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: entry.text,
      excludeSemantics: true,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      customSemanticsActions: {
        CustomSemanticsAction(
          label: entry.isPinned ? strings.unpin : strings.pin,
        ): widget.onPinOrUnpin,
        CustomSemanticsAction(label: strings.delete): widget.onDelete,
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: card,
      ),
    );
  }
}

/// The panel behind the Add buttons, above the keys: type a preset text
/// and save it pinned in the clipboard, for inserting later and again.
///
/// Typing on the keyboard below edits the draft through
/// [KeyboardPanelContext.redirectTextTo] while the focused field keeps
/// focus, as in the emoji search panel. The header button gives the keys
/// back to the text field instead, and tapping the draft aims them here
/// again; the caret shows which one they go to. Saving or closing returns
/// to the clipboard panel below it in the stack.
class _ClipboardAddPanel extends StatefulWidget {
  const _ClipboardAddPanel({
    required this.panelContext,
    required this.controller,
  });

  /// Context provided by `LayeredKeyboard`.
  final KeyboardPanelContext panelContext;

  /// The controller that receives the saved preset.
  final ClipboardPanelController controller;

  @override
  State<_ClipboardAddPanel> createState() => _ClipboardAddPanelState();
}

class _ClipboardAddPanelState extends State<_ClipboardAddPanel> {
  final TextEditingController _preset = TextEditingController();

  late final TextEditingControllerTarget _target;

  /// Whether the keys currently go to the draft. Derived from the
  /// controller, so tapping the text field (which gives the keys back)
  /// shows here without the panel having to be told.
  bool get _typingInPanel =>
      identical(widget.panelContext.controller.redirectedTextTarget, _target);

  bool _caretVisible = true;
  Timer? _caretTimer;

  @override
  void initState() {
    super.initState();
    _target = TextEditingControllerTarget(_preset, onAction: (_) => _save());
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
    _preset.dispose();
    super.dispose();
  }

  /// Aims the keys at the draft, or gives them back to the field.
  void _setTypingInPanel(bool inPanel) {
    if (_typingInPanel == inPanel) return;
    widget.panelContext.redirectTextTo(inPanel ? _target : null);
    if (mounted) setState(() {});
  }

  /// Saves the draft as a pinned entry and returns to the clipboard
  /// panel. While private nothing is saved.
  void _save() {
    final text = _preset.text;
    if (text.trim().isEmpty) return;
    if (!widget.panelContext.controller.isPrivate) {
      final clipboard = widget.controller;
      clipboard.add(text);
      if (clipboard.isEnabled) {
        for (final entry in clipboard.entries) {
          if (entry.text == text && !entry.isPinned) {
            clipboard.pin(entry);
            break;
          }
        }
      }
    }
    widget.panelContext.close();
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    final strings = panel.strings;
    final hintColor = theme.hintColor ?? theme.textColor.withValues(alpha: 0.6);
    return ColoredBox(
      color: theme.backgroundColor,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _preset,
        builder: (context, value, _) {
          final draft = value.text;
          // The caret blinks at the end of the draft, or before the hint
          // while it is still empty.
          WidgetSpan caretSpan({bool leading = false}) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Opacity(
              opacity: _caretVisible ? 1 : 0,
              child: Container(
                width: 2.0 * scale,
                height: 15.0 * scale,
                margin: EdgeInsets.only(
                  left: leading ? 0 : 2.0 * scale,
                  right: leading ? 2.0 * scale : 0,
                ),
                color: theme.textColor,
              ),
            ),
          );
          return Column(
            children: [
              KeyboardPanelHeader(
                backIcon: KeyboardIcons.close,
                backSemanticLabel: strings.cancel,
                onBack: panel.close,
                title: strings.addToClipboard,
                children: [
                  KeyboardBarButton(
                    key: const ValueKey('clipboard-add-target-toggle'),
                    semanticLabel: _typingInPanel
                        ? 'Typing in the preset. Activate to type in the text field'
                        : 'Typing in the text field. Activate to type in the preset',
                    label: _typingInPanel ? strings.panel : strings.field,
                    selected: _typingInPanel,
                    onPressed: () => _setTypingInPanel(!_typingInPanel),
                  ),
                  KeyboardBarButton(
                    key: const ValueKey('clipboard-add-save'),
                    label: strings.save,
                    semanticLabel: strings.saveClipboardEntry,
                    isProminent: true,
                    enabled: draft.trim().isNotEmpty,
                    onPressed: _save,
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    12.0 * scale,
                    4.0 * scale,
                    12.0 * scale,
                    12.0 * scale,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setTypingInPanel(true),
                    child: Container(
                      alignment: AlignmentDirectional.topStart,
                      decoration: BoxDecoration(
                        color: theme.keyColor,
                        borderRadius: BorderRadius.circular(12.0 * scale),
                      ),
                      padding: EdgeInsets.all(12.0 * scale),
                      child: Text.rich(
                        TextSpan(
                          text: draft.isEmpty ? null : draft,
                          children: [
                            if (_typingInPanel && draft.isEmpty)
                              caretSpan(leading: true),
                            if (draft.isEmpty)
                              const TextSpan(
                                text: 'Type a preset to keep here',
                              ),
                            if (_typingInPanel && draft.isNotEmpty) caretSpan(),
                          ],
                        ),
                        key: const ValueKey('clipboard-add-field'),
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: draft.isEmpty || !_typingInPanel
                              ? hintColor
                              : theme.textColor,
                          fontSize: 15.0 * scale,
                        ),
                      ),
                    ),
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
