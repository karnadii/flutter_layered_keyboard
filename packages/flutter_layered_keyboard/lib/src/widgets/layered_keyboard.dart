import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../emoji/emoji_panel.dart';
import '../emoji/emoji_panel_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../gestures/key_press_owner.dart';
import '../icons/keyboard_icons.dart';
import '../input/text_target.dart';
import '../gestures/region_press_owner.dart';
import '../layout/key_shape.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_geometry_cache.dart';
import '../models/key_alternate.dart';
import '../models/keyboard_keymap.dart';
import '../models/keyboard_strings.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_panel.dart';
import '../models/layered_keyboard_event.dart';
import '../popup/popup_overlay_manager.dart';
import '../popup/popup_types.dart';
import '../suggestions/suggestion.dart';
import '../suggestions/suggestion_session.dart';
import '../theme/keyboard_themes.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_announcement.dart';
import 'keyboard_body.dart';
import 'key_area_transition.dart';
import 'keyboard_toolbar.dart';
import 'layered_keyboard_scope.dart';
import 'panel_transition.dart';
import 'suggestion_strip.dart';

export 'keyboard_body.dart' show KeyBuilder;

/// An on-screen keyboard made of layers.
///
/// It shows the current layer of [controller] and reports key presses through
/// the controller's events. It does not change any text by itself; see
/// `TextInputHandler`.
///
/// A [controller] may drive only one mounted [LayeredKeyboard] at a time.
///
/// ```dart
/// LayeredKeyboard(
///   controller: controller,
///   theme: KeyboardThemes.materialLight,
///   spacebarLabel: 'English',
/// )
/// ```
class LayeredKeyboard extends StatefulWidget {
  /// Creates a keyboard driven by [controller].
  const LayeredKeyboard({
    super.key,
    required this.controller,
    this.theme,
    this.strings,
    this.iconResolver,
    this.isVisible = true,
    this.animationDuration = const Duration(milliseconds: 300),
    this.animationCurve = Curves.easeOutCubic,
    this.width,
    this.height,
    this.bodyUnits,
    this.minWidth = 320,
    this.maxWidth = 960,
    this.baseWidth = 400,
    this.minScale = 0.85,
    this.maxScale = 1.4,
    this.feedback = const KeyboardHapticFeedback(),
    this.showPressPopups = true,
    this.showKeyHints = true,
    this.showKeyCaptions = true,
    this.alternatePopupOrientation = AlternatePopupOrientation.horizontal,
    this.dimOnAlternatePopup = true,
    this.enableAlternateSlide = true,
    this.alternateSlideThreshold,
    this.enableSpacebarTrackpad = true,
    this.enableKeyPressAnimation = true,
    this.enableFocusNavigation = false,
    this.shapeHitPolicy = KeyShapeHitPolicy.nearest,
    this.longPressDuration = const Duration(milliseconds: 300),
    this.textInputAction,
    this.textInputActionLabel,
    this.spacebarLabel,
    this.revealCursor = true,
    this.tapRegionGroupId,
    this.toolbar,
    this.footer,
    this.suggestionProvider,
    this.suggestionTarget,
    this.panels = const {},
    this.keyBuilder,
    this.pressPopupBuilder,
    this.semanticLabelBuilder,
  }) : assert(bodyUnits == null || bodyUnits > 0, 'bodyUnits must be positive'),
       assert(height == null || height >= 0, 'height must not be negative');

  /// The layers, Shift state and key events of the keyboard.
  final LayeredKeyboardController controller;

  /// How the keyboard looks. Null picks [KeyboardThemes.forPlatform].
  final KeyboardTheme? theme;

  /// The keyboard's own words (panel titles, button labels, spoken
  /// labels) in the language this keyboard shows. Null uses English.
  /// Pass the selected language's `KeyboardLanguage.strings` here.
  final KeyboardStrings? strings;

  /// Maps each key's icon to the selected icon pack's glyph, or
  /// null to draw the icon its keymap chose.
  ///
  /// Asked for every icon a key draws — its own, its active toggle
  /// icon, the Enter key's action icon, and the icons in its press
  /// preview and alternates popup — so a pack whose glyphs differ
  /// per key (another font or codepoint) resolves here, at render
  /// time, with no keymap rebuild when the selection changes. Pass
  /// a `KeyboardIconPack`'s `resolveIcon` for the picked pack, or
  /// your own mapping. Icons elsewhere (your toolbar, a panel's own
  /// buttons) are widgets; they draw what they are given.
  final KeyboardIconResolver? iconResolver;

  /// Whether the keyboard is shown. Changing it slides the keyboard in or out.
  final bool isVisible;

  /// How long showing or hiding takes.
  final Duration animationDuration;

  /// The curve of the show and hide animation.
  final Curve animationCurve;

  /// The width of the keyboard. Null fills the available width.
  final double? width;

  /// The exact total height. Null sizes the keyboard from its rows.
  final double? height;

  /// The least height of the key area, in layout units.
  ///
  /// Layouts with fewer units share that height, so switching between them does
  /// not resize the keyboard. One with more units never squeezes its keys: the
  /// keyboard grows for it, and shrinks back after. A layout with pinned rows
  /// scrolls its other rows in that height instead. Null gives each layout its
  /// own height. Ignored when [height] is set.
  final double? bodyUnits;

  /// Keys are never scaled for a width below this.
  ///
  /// A narrower parent or [width] still narrows the key area.
  final double minWidth;

  /// The widest the key area gets. Extra width is filled with
  /// [KeyboardTheme.outerBackgroundColor].
  final double maxWidth;

  /// The width at which nothing is scaled.
  final double baseWidth;

  /// The smallest scale used on narrow keyboards.
  final double minScale;

  /// The largest scale used on wide keyboards.
  final double maxScale;

  /// Haptics and sounds. Use [KeyboardFeedback.none] to turn them off.
  final KeyboardFeedback feedback;

  /// Whether a preview appears above a pressed character key.
  final bool showPressPopups;

  /// Whether keys show their corner hints.
  final bool showKeyHints;

  /// Whether `KeyBinding.caption` is drawn under key labels, where a key
  /// has room for it.
  final bool showKeyCaptions;

  /// How alternates popups arrange their options.
  ///
  /// [AlternatePopupOrientation.horizontal] is the default row grid.
  /// [AlternatePopupOrientation.vertical] stacks them in a column that opens
  /// above the key, or below when there is no room. A key's own
  /// `alternatePopupOrientation` overrides it.
  final AlternatePopupOrientation alternatePopupOrientation;

  /// Whether the keyboard darkens while an alternates popup is open.
  ///
  /// With false, watch [LayeredKeyboardController.shouldDim] to draw your own.
  final bool dimOnAlternatePopup;

  /// Whether sliding down on a key with alternates previews and types its
  /// first alternate.
  ///
  /// It is on by default: it needs a deliberate downward slide and only
  /// applies to keys that already offer alternates, so ordinary taps and keys
  /// without alternates are unchanged. Backspace, spacebar, hold-tap and
  /// momentary layer keys keep their own gestures either way.
  final bool enableAlternateSlide;

  /// How far a finger must slide down, before the keyboard's scale
  /// factor, before that first alternate is shown. Null uses the
  /// built-in distance (16 before scaling, below touch slop, so a
  /// slide is decided before the tap gives up on the press).
  final double? alternateSlideThreshold;

  /// Whether sliding along the spacebar moves the cursor.
  final bool enableSpacebarTrackpad;

  /// Whether keys move: they sink when pressed and spring back, and sliding
  /// down on one draws its first alternate into the place of the label.
  ///
  /// Keys never move while the system asks for reduced motion.
  final bool enableKeyPressAnimation;

  /// Whether keys can take focus, for remotes and D-pads.
  final bool enableFocusNavigation;

  /// What a touch does when it is in a key's cell but outside its shape.
  ///
  /// A key without a shape is a plain rectangle that keeps its whole cell
  /// tappable. This applies to keys with a shape such as a circle or an
  /// L-shaped path. The default goes to the nearest key, which keeps the gaps
  /// between keys responsive; [KeyShapeHitPolicy.none] makes the touch do
  /// nothing instead.
  final KeyShapeHitPolicy shapeHitPolicy;

  /// How long a key must be held to count as a long press.
  final Duration longPressDuration;

  /// The text field action to show on Enter keys, such as search or send.
  final TextInputAction? textInputAction;

  /// A label supplied by the field for its Enter key.
  ///
  /// It wins over [textInputAction] when set, and is shown as text instead of
  /// an action icon.
  final String? textInputActionLabel;

  /// Text shown on a spacebar that has no label, such as the language.
  final String? spacebarLabel;

  /// Whether each key press scrolls the focused text field to its cursor.
  final bool revealCursor;

  /// The [TapRegion] group the keyboard and its popups belong to.
  ///
  /// Null joins the group of text fields, so typing never unfocuses one. Set
  /// it to keep focus in an editor that has its own tap region.
  final Object? tapRegionGroupId;

  /// A strip above the keys, usually a `KeyboardToolbar`.
  final Widget? toolbar;

  /// A strip below the keys, usually a `KeyboardFooter`.
  ///
  /// It takes the place of the safe area at the bottom, so it has to keep clear
  /// of the home indicator itself, as `KeyboardFooter` does. It is part of
  /// [height].
  final Widget? footer;

  /// Supplies word suggestions for the toolbar slot.
  ///
  /// While a word is being typed and this provider has candidates, a
  /// [SuggestionStrip] replaces [toolbar]. Picking one replaces the word in
  /// [suggestionTarget] and reports it to the provider.
  ///
  /// Suggestions are never queried, shown or learned for obscured fields, when
  /// the field forbids learning, or for email, URL, number, phone, date and
  /// password input. While the controller is private they still appear, but
  /// picking one teaches the provider nothing. See [SuggestionProvider].
  final SuggestionProvider? suggestionProvider;

  /// The field the suggestion strip reads and edits.
  ///
  /// Under `LayeredKeyboardInput` the focused field's target is passed in
  /// automatically. A host that drives its own field passes one here, for
  /// example a `TextEditingControllerTarget` over its controller. Null shows
  /// no strip.
  final TextTarget? suggestionTarget;

  /// The panels that keys and toolbar items can open, by id.
  ///
  /// Open one with `KeyboardAction.openPanel(id)`. The panel on top of the
  /// controller's stack is shown, in place of the keys. A panel whose id is no
  /// longer in this map is closed after the frame.
  ///
  /// `EmojiPanel` and its search are always available, under
  /// `EmojiPanel.defaultPanelId` and `EmojiPanel.defaultSearchPanelId`, so the
  /// emoji key of `UsEnKeymap` works without setup. An entry here with the
  /// same id replaces the built-in one; pass `EmojiPanel.panels()` with your
  /// own `EmojiPanelController` to store the recent emoji.
  final Map<String, KeyboardPanel> panels;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  /// Replaces the default press preview.
  final PressPopupBuilder? pressPopupBuilder;

  /// Replaces the spoken label of each key.
  final KeySemanticLabelBuilder? semanticLabelBuilder;

  @override
  State<LayeredKeyboard> createState() => _LayeredKeyboardState();
}

class _LayeredKeyboardState extends State<LayeredKeyboard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey<PopupOverlayManagerState> _popupManagerKey =
      GlobalKey<PopupOverlayManagerState>();

  final GlobalKey _topBarKey = GlobalKey();
  double? _topBarHeight;

  late AnimationController _animationController;
  late CurvedAnimation _visibilityAnimation;
  bool _isDismissed = false;
  late final AnimationStatusListener _visibilityStatusListener;
  late final FocusScopeNode _focusNode;

  /// Holds the focus of an open panel, so D-pad focus moves into it.
  late final FocusScopeNode _panelFocusNode;

  String? _previousLayerName;
  bool _previousIsCapsLocked = false;
  bool _previousShouldDim = false;
  String? _previousTopPanelId;
  KeyboardKeymap? _previousKeymap;
  KeyboardTheme? _cachedScaledTheme;
  double? _cachedScaleFactor;
  KeyboardTheme? _cachedBaseTheme;

  final EmojiPanelController _emojiController = EmojiPanelController();

  late final Map<String, KeyboardPanel> _builtInPanels = EmojiPanel.panels(
    controller: _emojiController,
  );

  KeyboardPanel? _panelFor(String id) =>
      widget.panels[id] ?? _builtInPanels[id];

  final LayoutGeometryCache _geometryCache = LayoutGeometryCache();

  SuggestionSession? _suggestionSession;
  TextTarget? _suggestionTarget;
  TextTarget? _watchedSuggestionTarget;
  StreamSubscription<TextEditingValue>? _suggestionChanges;
  Locale? _suggestionLocale;
  bool _suggestionRefreshScheduled = false;
  bool _suggestionRebuildScheduled = false;

  /// The keyboard-level owner of pointer bindings, shared by every key below.
  final KeyPressOwner _keyPressOwner = KeyPressOwner();

  /// The keyboard-level owner of region pointer bindings.
  ///
  /// It is separate from [_keyPressOwner], so a pointer bound to a region can
  /// never type a key.
  final RegionPressOwner _regionPressOwner = RegionPressOwner();

  /// Where each pointer down in the scrolling key area is, by pointer.
  ///
  /// The scroll notification names no pointer, so a drag is matched to its
  /// pointer by position. Only pointers that started in the grid are here: a
  /// press in a pinned row is never part of the scroll.
  final Map<int, Offset> _gridPointerPositions = {};

  /// The scroll controller of each scroll strip, by strip id.
  ///
  /// A strip keeps its position across rebuilds and layer changes while it is
  /// shown; [_pruneStripControllers] drops the ones whose strip is gone.
  final Map<String, ScrollController> _stripControllers = {};

  @override
  void initState() {
    super.initState();
    _syncRegisteredPanels();
    WidgetsBinding.instance.addObserver(this);
    _animationController = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
      value: widget.isVisible ? 1.0 : 0.0,
    );
    _visibilityAnimation = CurvedAnimation(
      parent: _animationController,
      curve: widget.animationCurve,
    );
    _isDismissed = !widget.isVisible;
    _visibilityStatusListener = (status) {
      final dismissed = status == AnimationStatus.dismissed;
      if (_isDismissed != dismissed) {
        setState(() => _isDismissed = dismissed);
      }
    };
    _animationController.addStatusListener(_visibilityStatusListener);
    _focusNode = FocusScopeNode(debugLabel: 'LayeredKeyboard scope');
    _panelFocusNode = FocusScopeNode(debugLabel: 'LayeredKeyboard panel');
    _syncControllerSnapshot();
    _syncSuggestionProvider();
    widget.controller.addListener(_onControllerChanged);
    widget.controller.addKeyEventListener(_handleKeyEvent);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationController.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : widget.animationDuration;
    if (MediaQuery.disableAnimationsOf(context)) {
      _animationController.value = widget.isVisible ? 1.0 : 0.0;
    }
    final locale = Localizations.maybeLocaleOf(context);
    final localeChanged = locale != _suggestionLocale;
    _suggestionLocale = locale;
    _bindSuggestionTarget();
    if (localeChanged) _scheduleSuggestionRefresh();
  }

  void _syncControllerSnapshot() {
    _previousLayerName = widget.controller.currentLayerName;
    _previousIsCapsLocked = widget.controller.isCapsLockShown;
    _previousShouldDim = widget.controller.shouldDim;
    _previousTopPanelId = widget.controller.topPanelId;
    _previousKeymap = widget.controller.keymap;
  }

  /// Tells the controller which panels this widget can show, so a
  /// gesture can ask before opening one.
  void _syncRegisteredPanels() {
    widget.controller.setRegisteredPanelIds({
      ..._builtInPanels.keys,
      ...widget.panels.keys,
    });
  }

  @override
  void didUpdateWidget(covariant LayeredKeyboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRegisteredPanels();
    if (oldWidget.suggestionProvider != widget.suggestionProvider) {
      _syncSuggestionProvider();
    }
    if (oldWidget.suggestionTarget != widget.suggestionTarget) {
      _bindSuggestionTarget();
    }
    // The field's configuration can change without a new target, such as when
    // it turns into a password field.
    _scheduleSuggestionRefresh();
    if (oldWidget.isVisible != widget.isVisible) {
      if (!widget.isVisible) {
        _popupManagerKey.currentState?.dismissAll();
      }
      if (MediaQuery.disableAnimationsOf(context)) {
        _animationController.duration = Duration.zero;
        _animationController.value = widget.isVisible ? 1.0 : 0.0;
      } else {
        _animationController.duration = widget.animationDuration;
        if (widget.isVisible) {
          _animationController.forward();
        } else {
          _animationController.reverse();
        }
      }
      // A zero-length animation may not notify the status listener.
      _isDismissed = _animationController.isDismissed;
    }
    if (oldWidget.animationDuration != widget.animationDuration &&
        !MediaQuery.disableAnimationsOf(context)) {
      _animationController.duration = widget.animationDuration;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      oldWidget.controller.removeKeyEventListener(_handleKeyEvent);
      final oldFocus = oldWidget.controller.focusedKey;
      if (oldFocus != null) {
        oldWidget.controller.replaceFocusedKey(oldFocus, null);
      }
      _popupManagerKey.currentState?.dismissAll(
        dimController: oldWidget.controller,
      );
      _keyPressOwner.releaseForController(oldWidget.controller);
      _regionPressOwner.releaseForController(oldWidget.controller);

      widget.controller.addListener(_onControllerChanged);
      widget.controller.addKeyEventListener(_handleKeyEvent);
      _syncControllerSnapshot();
    }
    if (oldWidget.animationCurve != widget.animationCurve) {
      _visibilityAnimation.dispose();
      _visibilityAnimation = CurvedAnimation(
        parent: _animationController,
        curve: widget.animationCurve,
      );
    }
    if (!mapEquals(oldWidget.panels, widget.panels)) {
      // A panel that the new map no longer has cannot be shown, so close it
      // instead of leaving the stack pointing at nothing.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        var top = widget.controller.topPanelId;
        while (top != null && _panelFor(top) == null) {
          widget.controller.closePanel();
          top = widget.controller.topPanelId;
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    widget.controller.removeKeyEventListener(_handleKeyEvent);

    _animationController.removeStatusListener(_visibilityStatusListener);
    _visibilityAnimation.dispose();
    _animationController.dispose();
    _focusNode.dispose();
    _panelFocusNode.dispose();
    _emojiController.dispose();
    _keyPressOwner.dispose();
    _regionPressOwner.dispose();
    _gridPointerPositions.clear();
    _suggestionChanges?.cancel();
    _suggestionSession?.dispose();
    for (final controller in _stripControllers.values) {
      controller.dispose();
    }
    _stripControllers.clear();
    super.dispose();
  }

  /// Releases every held device input when the app leaves the foreground.
  ///
  /// The OS may suspend the app at any moment after this, so a held key or
  /// button must not stay down on the other side of the emulated connection.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        widget.controller.releaseAllDevices();
      case AppLifecycleState.resumed:
      case AppLifecycleState.detached:
        break;
    }
  }

  bool _focusIsInsideKeyboard() {
    if (_focusNode.hasFocus) return true;
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return false;
    for (final ancestor in primary.ancestors) {
      if (identical(ancestor, _focusNode)) return true;
    }
    return false;
  }

  /// How tall the toolbar slot is while a panel hides it.
  double get _hiddenTopBarHeight {
    final toolbar = widget.toolbar;
    return _topBarHeight ?? (toolbar is KeyboardToolbar ? toolbar.height : 0);
  }

  /// Remembers the height of the toolbar slot, before a panel hides it.
  ///
  /// The slot may hold any widget, so only its laid out size says how tall it
  /// is.
  void _measureTopBar() {
    final box = _topBarKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      _topBarHeight = box.size.height;
    } else if (_previousTopPanelId == null) {
      _topBarHeight = null;
    }
  }

  void _onControllerChanged() {
    final c = widget.controller;
    final layerChanged = c.currentLayerName != _previousLayerName;
    final capsChanged = c.isCapsLockShown != _previousIsCapsLocked;
    final keymapChanged = c.keymap != _previousKeymap;
    final closedPanelId = _previousTopPanelId;
    final panelChanged = c.topPanelId != closedPanelId;
    if (panelChanged) _measureTopBar();
    if (layerChanged || keymapChanged || panelChanged) {
      _popupManagerKey.currentState?.dismissAll();
    }

    final shouldRestoreFocus =
        (layerChanged || panelChanged) && _focusIsInsideKeyboard();

    if (mounted &&
        widget.isVisible &&
        (layerChanged || capsChanged || panelChanged)) {
      final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
      final view = View.of(context);
      final sender = debugKeyboardAnnouncementSender;
      void announce(String message) {
        if (sender != null) {
          sender(view, message, direction);
        } else {
          SemanticsService.sendAnnouncement(view, message, direction);
        }
      }

      if (layerChanged) announce('${c.currentLayerName} layer');
      if (capsChanged) {
        announce(c.isCapsLockShown ? 'Caps Lock on' : 'Caps Lock off');
      }
      if (panelChanged) {
        final opened = c.topPanelId;
        announce(
          opened != null
              ? '${_panelName(opened)} panel opened'
              : '${_panelName(closedPanelId!)} panel closed',
        );
      }
    }

    final needsRebuild =
        layerChanged ||
        keymapChanged ||
        panelChanged ||
        c.shouldDim != _previousShouldDim;
    _syncControllerSnapshot();
    if (needsRebuild) setState(() {});

    if (panelChanged && widget.enableFocusNavigation && c.hasOpenPanel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _panelFocusNode.requestFocus();
      });
    } else if (shouldRestoreFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final primary = FocusManager.instance.primaryFocus;
        if (primary == null || !_focusIsInsideKeyboard()) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  /// The name of the panel [panelId] shows to screen readers.
  String _panelName(String panelId) =>
      _panelFor(panelId)?.semanticLabel ?? panelId;

  KeyboardTheme _resolveScaledTheme(KeyboardTheme base, double scaleFactor) {
    if (scaleFactor == 1.0) return base;
    if (identical(base, _cachedBaseTheme) &&
        _cachedScaleFactor == scaleFactor &&
        _cachedScaledTheme != null) {
      return _cachedScaledTheme!;
    }
    final scaled = base.scaled(scaleFactor);
    _cachedBaseTheme = base;
    _cachedScaleFactor = scaleFactor;
    _cachedScaledTheme = scaled;
    return scaled;
  }

  EditableTextState? _focusedField() => FocusManager
      .instance
      .primaryFocus
      ?.context
      ?.findAncestorStateOfType<EditableTextState>();

  /// Scrolls the focused text field to its cursor, as typing on the system
  /// keyboard would. Fields don't do this for programmatic value changes.
  void _revealCursor() {
    if (_focusedField() == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final field = _focusedField();
        if (field == null || !field.mounted) return;
        final selection = field.textEditingValue.selection;
        if (selection.isValid) field.bringIntoView(selection.extent);
      })
      ..ensureVisualUpdate();
  }

  void _handleKeyEvent(LayeredKeyboardEvent event) {
    if (widget.revealCursor &&
        (event.type == LayeredKeyboardEventType.keyTap ||
            event.type == LayeredKeyboardEventType.keyRepeat)) {
      _revealCursor();
    }
    _scheduleSuggestionRefresh();
  }

  // Suggestions.

  void _syncSuggestionProvider() {
    final provider = widget.suggestionProvider;
    final session = _suggestionSession;
    if (provider == null) {
      session?.dispose();
      _suggestionSession = null;
      return;
    }
    if (session == null) {
      _suggestionSession = SuggestionSession(provider)
        ..addListener(_onSuggestionsChanged);
    } else {
      session.setProvider(provider);
    }
  }

  /// Follows [LayeredKeyboard.suggestionTarget] and its outside edits.
  void _bindSuggestionTarget() {
    final target = widget.suggestionTarget;
    if (identical(target, _watchedSuggestionTarget)) return;
    _watchedSuggestionTarget = target;
    _suggestionChanges?.cancel();
    _suggestionChanges = null;
    _suggestionTarget = target;
    // Never leave the old field's words over a new one, even for a frame.
    _suggestionSession?.update(null);
    if (target == null) return;
    _suggestionChanges = target.externalChanges.listen(
      (_) => _scheduleSuggestionRefresh(),
      onDone: () {
        _suggestionChanges = null;
        if (!identical(_suggestionTarget, target)) return;
        // The field is gone: never show its words against another one.
        _suggestionTarget = null;
        _scheduleSuggestionRefresh();
      },
    );
    _scheduleSuggestionRefresh();
  }

  /// Reads the target after the current frame, when a key has already edited it.
  ///
  /// The keyboard may hear a key event before the host that types it, so the
  /// text is read once the event has been through every listener.
  void _scheduleSuggestionRefresh() {
    if (_suggestionRefreshScheduled) return;
    _suggestionRefreshScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _suggestionRefreshScheduled = false;
        if (mounted) _refreshSuggestions();
      })
      ..ensureVisualUpdate();
  }

  void _refreshSuggestions() {
    final session = _suggestionSession;
    if (session == null) return;
    final target = _suggestionTarget;
    if (target == null || !allowsSuggestions(target.hints)) {
      session.update(null);
      return;
    }
    session.update(
      SuggestionQuery.forValue(target.value, locale: _suggestionLocale),
    );
  }

  void _onSuggestionsChanged() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_suggestionRebuildScheduled) return;
      _suggestionRebuildScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _suggestionRebuildScheduled = false;
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  /// Replaces the current word with [suggestion] and a trailing space.
  void _selectSuggestion(Suggestion suggestion) {
    final target = _suggestionTarget;
    if (target == null) return;
    final hints = target.hints;
    if (!allowsSuggestions(hints)) return;
    final range = SuggestionQuery.wordRange(target.value);
    if (range.isCollapsed) return;
    final insert = suggestion.text.endsWith(' ')
        ? suggestion.text
        : '${suggestion.text} ';
    target.replaceRange(range, insert);
    if (hints.isLearningAllowed && !widget.controller.isPrivate) {
      _suggestionSession?.learn(suggestion.text);
    }
    _suggestionSession?.update(null);
  }

  /// The pointer down in the scrolling grid at [position], if any.
  ///
  /// A drag start names no pointer, only where it started. The tracking
  /// listener has already seen the same event, so the positions match;
  /// touch slop covers any rounding between the two.
  int? _gridPointerAt(Offset position) {
    int? nearest;
    var best = double.infinity;
    for (final entry in _gridPointerPositions.entries) {
      final distance = (entry.value - position).distance;
      if (distance == 0) return entry.key;
      if (distance < best) {
        best = distance;
        nearest = entry.key;
      }
    }
    return best <= kTouchSlop ? nearest : null;
  }

  /// The scroll controller of strip [id], kept for as long as it is shown.
  ScrollController _stripController(String id) =>
      _stripControllers.putIfAbsent(id, () => _KeepOffsetScrollController());

  /// Forgets the strips that are no longer in the layout.
  ///
  /// Disposal waits for the end of the frame, when their widgets are gone and
  /// their positions are detached from the controllers.
  void _pruneStripControllers(Set<String> liveIds) {
    final gone = [
      for (final id in _stripControllers.keys)
        if (!liveIds.contains(id)) id,
    ];
    if (gone.isEmpty) return;
    final removed = [for (final id in gone) _stripControllers.remove(id)!];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in removed) {
        controller.dispose();
      }
    });
  }

  Color _getTonalColor(Color base) {
    final hsl = HSLColor.fromColor(base);
    final isDark = hsl.lightness < 0.5;
    final newLightness = isDark
        ? (hsl.lightness + 0.10).clamp(0.0, 1.0)
        : (hsl.lightness - 0.10).clamp(0.0, 1.0);
    return hsl.withLightness(newLightness).toColor();
  }

  KeyboardTheme get _effectiveTheme =>
      widget.theme ??
      KeyboardThemes.forPlatform(
        defaultTargetPlatform,
        MediaQuery.platformBrightnessOf(context),
      );

  @override
  Widget build(BuildContext context) {
    final layer = widget.controller.currentLayer;
    // A validated keymap has a layout for every layer.
    final layout = widget.controller.keymap.layoutFor(layer.layoutId)!;
    final theme = _effectiveTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final suggestions = _suggestionSession?.suggestions ?? const <Suggestion>[];
    final toolbar = widget.toolbar;
    // The strip takes the toolbar's place and its height as its own bar,
    // with a back button where a panel's close button would be. Back
    // dismisses the strip until the word changes, bringing the toolbar
    // (and its permanent ends) back.
    final Widget? suggestionStrip = suggestions.isEmpty
        ? null
        : SuggestionStrip(
            suggestions: suggestions,
            onSelected: _selectSuggestion,
            onBack: () => _suggestionSession?.dismiss(),
            height: toolbar is KeyboardToolbar
                ? toolbar.height
                : KeyboardToolbar.defaultHeight,
          );

    // Taps on the keyboard count as taps inside the focused text field, so
    // they never unfocus it.
    final keyboard = AnimatedBuilder(
      animation: _visibilityAnimation,
      builder: (context, child) {
        final sizeFactor = _visibilityAnimation.value;
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: sizeFactor,
            child: child,
          ),
        );
      },
      child: FadeTransition(
        opacity: _visibilityAnimation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.2),
            end: Offset.zero,
          ).animate(_visibilityAnimation),
          child: Offstage(
            offstage: !widget.isVisible && _isDismissed,
            child: IgnorePointer(
              ignoring: !widget.isVisible,
              child: ExcludeSemantics(
                excluding: !widget.isVisible,
                child: FocusScope(
                  node: _focusNode,
                  canRequestFocus: widget.isVisible,
                  skipTraversal: !widget.isVisible,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      double rawWidth =
                          widget.width ??
                          (constraints.maxWidth.isFinite
                              ? constraints.maxWidth
                              : widget.maxWidth);
                      if (constraints.maxWidth.isFinite &&
                          rawWidth > constraints.maxWidth) {
                        rawWidth = constraints.maxWidth;
                      }
                      final double clampLow = widget.minWidth <= widget.maxWidth
                          ? widget.minWidth
                          : widget.maxWidth;
                      final double clampHigh =
                          widget.minWidth <= widget.maxWidth
                          ? widget.maxWidth
                          : widget.minWidth;
                      final double effectiveWidth = rawWidth.clamp(
                        clampLow,
                        clampHigh,
                      );

                      final scaleFactor = (effectiveWidth / widget.baseWidth)
                          .clamp(widget.minScale, widget.maxScale);

                      final scaledTheme = _resolveScaledTheme(
                        theme,
                        scaleFactor,
                      );

                      final Color effectiveOuterColor =
                          theme.outerBackgroundColor ??
                          _getTonalColor(theme.backgroundColor);

                      final double bodyWidth =
                          widget.width ??
                          (constraints.maxWidth.isFinite
                              ? double.infinity
                              : effectiveWidth);

                      final bool hasExplicitHeight = widget.height != null;

                      final double? bodyUnits = hasExplicitHeight
                          ? null
                          : _bodyUnitsFor(layout);

                      // The key area resolves its geometry from the room it
                      // finally gets, after the toolbar.
                      final Widget keyArea = _buildKeyArea(
                        layer: layer,
                        layout: layout,
                        scaledTheme: scaledTheme,
                        scaleFactor: scaleFactor,
                        hasExplicitHeight: hasExplicitHeight,
                        bodyUnits: bodyUnits,
                      );

                      final String? panelId = widget.controller.topPanelId;
                      final KeyboardPanel? panel = panelId == null
                          ? null
                          : _panelFor(panelId);
                      // The toolbar and the suggestion strip share one
                      // slot; switching between them fades and slides
                      // instead of snapping.
                      final Widget topSlot;
                      if (panel == null && suggestionStrip != null) {
                        topSlot = KeyedSubtree(
                          key: const ValueKey('suggestion-strip-slot'),
                          child: suggestionStrip,
                        );
                      } else if (toolbar != null &&
                          (panel == null || panel.keepsToolbar)) {
                        topSlot = KeyedSubtree(
                          key: const ValueKey('toolbar-slot'),
                          child: toolbar,
                        );
                      } else {
                        topSlot = const SizedBox.shrink(
                          key: ValueKey('empty-slot'),
                        );
                      }

                      final Widget bodySlot = panel == null
                          ? keyArea
                          : _buildPanelArea(
                              panel: panel,
                              panelId: panelId!,
                              layout: layout,
                              scaledTheme: scaledTheme,
                              scaleFactor: scaleFactor,
                              hasExplicitHeight: hasExplicitHeight,
                              bodyUnits: bodyUnits,
                            );

                      final Widget keyboardBody = Container(
                        key: const ValueKey('layered-keyboard-body'),
                        width: bodyWidth,
                        height: widget.height,
                        color: theme.backgroundColor,
                        child: SafeArea(
                          top: false,
                          bottom: widget.footer == null,
                          child: FocusTraversalGroup(
                            child: Listener(
                              onPointerMove: (event) {
                                _keyPressOwner.handlePointerMove(event);
                                _regionPressOwner.handlePointerMove(event);
                              },
                              onPointerUp: (event) {
                                _gridPointerPositions.remove(event.pointer);
                                _keyPressOwner.handlePointerUp(event);
                                _regionPressOwner.handlePointerUp(event);
                              },
                              onPointerCancel: (event) {
                                _gridPointerPositions.remove(event.pointer);
                                _keyPressOwner.handlePointerCancel(event);
                                _regionPressOwner.handlePointerCancel(event);
                              },
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    fit: hasExplicitHeight
                                        ? FlexFit.tight
                                        : FlexFit.loose,
                                    child: PanelTransition(
                                      panelId: panel == null ? null : panelId,
                                      depth:
                                          widget.controller.panelStack.length,
                                      child: Column(
                                        key: const ValueKey(
                                          'layered-keyboard-column',
                                        ),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // A panel's own content owns the area, so the strip waits
                                          // until no panel is open.
                                          KeyedSubtree(
                                            key: _topBarKey,
                                            // While a panel is involved the
                                            // strip swaps at once: the panel
                                            // transition fades the whole
                                            // column, toolbar included, and a
                                            // switcher here would keep the
                                            // outgoing strip's height alive
                                            // until it ends, making the
                                            // column taller than either side
                                            // and snapping back in the last
                                            // frame. The switcher remains for
                                            // toolbar-to-suggestion swaps with
                                            // no panel, whose heights match.
                                            child: panel == null
                                                ? AnimatedSwitcher(
                                                    duration: disableAnimations
                                                        ? Duration.zero
                                                        : theme
                                                                  .effectiveMotion
                                                                  .suggestionSwapDuration ??
                                                              const Duration(
                                                                milliseconds:
                                                                    180,
                                                              ),
                                                    switchInCurve:
                                                        Curves.easeOut,
                                                    switchOutCurve:
                                                        Curves.easeIn,
                                                    transitionBuilder:
                                                        (
                                                          child,
                                                          animation,
                                                        ) => FadeTransition(
                                                          opacity: animation,
                                                          child: SlideTransition(
                                                            position:
                                                                Tween<Offset>(
                                                                  begin:
                                                                      const Offset(
                                                                        0,
                                                                        0.15,
                                                                      ),
                                                                  end: Offset
                                                                      .zero,
                                                                ).animate(
                                                                  animation,
                                                                ),
                                                            child: child,
                                                          ),
                                                        ),
                                                    child: topSlot,
                                                  )
                                                : topSlot,
                                          ),
                                          if (bodyUnits == null)
                                            Expanded(child: bodySlot)
                                          else
                                            KeyAreaTransition(
                                              units: bodyUnits,
                                              panelId: panelId,
                                              child: bodySlot,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  ?widget.footer,
                                ],
                              ),
                            ),
                          ),
                        ),
                      );

                      return LayeredKeyboardScope(
                        controller: widget.controller,
                        theme: scaledTheme,
                        strings: widget.strings ?? KeyboardStrings.english,
                        iconResolver: widget.iconResolver,
                        feedback: widget.feedback,
                        showPressPopups: widget.showPressPopups,
                        enableFocusNavigation: widget.enableFocusNavigation,
                        scaleFactor: scaleFactor,
                        pressPopupBuilder: widget.pressPopupBuilder,
                        pressedKeys: widget.controller.pressedKeys,
                        semanticLabelBuilder: widget.semanticLabelBuilder,
                        enableSpacebarTrackpad: widget.enableSpacebarTrackpad,
                        enableAlternateSlide: widget.enableAlternateSlide,
                        alternateSlideThreshold: widget.alternateSlideThreshold,
                        enableKeyPressAnimation: widget.enableKeyPressAnimation,
                        longPressDuration: widget.longPressDuration,
                        keyPressOwner: _keyPressOwner,
                        regionPressOwner: _regionPressOwner,
                        textInputAction: widget.textInputAction,
                        textInputActionLabel: widget.textInputActionLabel,
                        spacebarLabel: widget.spacebarLabel,
                        showKeyHints: widget.showKeyHints,
                        showKeyCaptions: widget.showKeyCaptions,
                        alternatePopupOrientation:
                            widget.alternatePopupOrientation,
                        child: PopupOverlayManager(
                          key: _popupManagerKey,
                          controller: widget.controller,
                          pressPopupBuilder: widget.pressPopupBuilder,
                          iconResolver: widget.iconResolver,
                          tapRegionGroupId: widget.tapRegionGroupId,
                          child: Stack(
                            children: [
                              Container(
                                key: const ValueKey('layered-keyboard-outer'),
                                width: bodyWidth,
                                color: effectiveOuterColor,
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minWidth: clampLow,
                                      maxWidth: clampHigh,
                                    ),
                                    child: keyboardBody,
                                  ),
                                ),
                              ),
                              if (widget.dimOnAlternatePopup)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: AnimatedContainer(
                                      key: const ValueKey(
                                        'layered-keyboard-dim',
                                      ),
                                      duration: disableAnimations
                                          ? Duration.zero
                                          : const Duration(milliseconds: 250),
                                      curve: Curves.easeInOut,
                                      color: Color.fromRGBO(
                                        0,
                                        0,
                                        0,
                                        widget.controller.shouldDim
                                            ? 0.45
                                            : 0.0,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return TextFieldTapRegion(
      groupId: widget.tapRegionGroupId ?? EditableText,
      child: keyboard,
    );
  }

  /// The keys of [layer], resolved for the room the column gives them.
  ///
  /// [scaledTheme] is already scaled by [scaleFactor]. [hasExplicitHeight]
  /// makes the area fill its height instead of sizing from the layout's units,
  /// and [explicitHeight] replaces the height it would read from its parent,
  /// for a key layer sized inside a panel.
  Widget _buildKeyArea({
    required KeyboardLayer layer,
    required KeyboardLayout layout,
    required KeyboardTheme scaledTheme,
    required double scaleFactor,
    required bool hasExplicitHeight,
    double? bodyUnits,
    double? explicitHeight,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = keyboardBodyMetrics(
          width: constraints.maxWidth,
          theme: scaledTheme,
          scaleFactor: scaleFactor,
          height: hasExplicitHeight
              ? (explicitHeight ?? constraints.maxHeight)
              : null,
          bodyUnits: bodyUnits,
        );
        final definitions = layer.bindings;
        final split = _geometryCache.resolveSplit(layout, metrics);
        final bool canScroll =
            split.scrolling.size.height > split.scrollingViewportHeight;
        _pruneStripControllers({
          for (final strip in split.scrolling.strips) strip.id,
          for (final strip in split.pinned.strips) strip.id,
        });
        // A key's widget must survive a change of pinned rows or of whether
        // the grid fits, or a press under it is lost. Every layer therefore
        // builds the same tree; only the physics and the sizes differ.
        final scrolling = NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollStartNotification) {
              final details = notification.dragDetails;
              if (details != null && notification.metrics.maxScrollExtent > 0) {
                final pointer = _gridPointerAt(details.globalPosition);
                if (pointer != null) {
                  _keyPressOwner.cancelForScroll(pointer);
                }
              }
            }
            // The keyboard's scrolling is private: a host scroll view must
            // not dismiss its field or react to it.
            return true;
          },
          child: SingleChildScrollView(
            primary: false,
            physics: canScroll ? null : const NeverScrollableScrollPhysics(),
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (event) =>
                  _gridPointerPositions[event.pointer] = event.position,
              onPointerMove: (event) =>
                  _gridPointerPositions[event.pointer] = event.position,
              onPointerUp: (event) =>
                  _gridPointerPositions.remove(event.pointer),
              onPointerCancel: (event) =>
                  _gridPointerPositions.remove(event.pointer),
              child: KeyboardBody(
                size: split.scrolling.size,
                geometry: split.scrolling.geometry,
                sensors: widget.controller.keymap.sensors,
                regionGeometry: split.scrolling.regions,
                strips: split.scrolling.strips,
                stripControllerFor: _stripController,
                definitions: definitions,
                showKeyHints: layer.showKeyHints,
                keyBuilder: widget.keyBuilder,
                hitPolicy: widget.shapeHitPolicy,
              ),
            ),
          ),
        );
        return Padding(
          padding: EdgeInsets.only(
            top: layout.pinnedUnits > 0 ? metrics.padding.top : 0,
            bottom: layout.pinnedUnits > 0 ? metrics.padding.bottom : 0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: split.scrollingViewportHeight, child: scrolling),
              if (split.pinned.size.height > 0)
                KeyboardBody(
                  size: split.pinned.size,
                  geometry: split.pinned.geometry,
                  sensors: widget.controller.keymap.sensors,
                  regionGeometry: split.pinned.regions,
                  strips: split.pinned.strips,
                  stripControllerFor: _stripController,
                  definitions: definitions,
                  showKeyHints: layer.showKeyHints,
                  keyBuilder: widget.keyBuilder,
                  hitPolicy: widget.shapeHitPolicy,
                ),
            ],
          ),
        );
      },
    );
  }

  /// The panel on top of the controller's stack, laid over the key area.
  ///
  /// The area keeps the height its keys would have, plus that of a toolbar the
  /// panel hides, so opening a panel never resizes the keyboard. A panel with a
  /// key layer shares that height: the
  /// keys keep their own height, at most half of the area, and the panel takes
  /// the rest.
  Widget _buildPanelArea({
    required KeyboardPanel panel,
    required String panelId,
    required KeyboardLayout layout,
    required KeyboardTheme scaledTheme,
    required double scaleFactor,
    required bool hasExplicitHeight,
    double? bodyUnits,
  }) {
    final panelContext = KeyboardPanelContext(
      panelId: panelId,
      controller: widget.controller,
      theme: scaledTheme,
      scaleFactor: scaleFactor,
      strings: widget.strings ?? KeyboardStrings.english,
    );
    final underLayerName = panel.keyLayerName;
    final underLayer = underLayerName == null
        ? null
        : widget.controller.keymap.layers[underLayerName];
    final underLayout = underLayer == null
        ? null
        : widget.controller.keymap.layoutFor(underLayer.layoutId);
    final showsUnderLayer = underLayer != null && underLayout != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double intrinsicUnderHeight = showsUnderLayer
            ? _intrinsicKeyAreaHeight(
                layout: underLayout,
                theme: scaledTheme,
                scaleFactor: scaleFactor,
              )
            : 0.0;
        final double? scaledHeaderHeight =
            panel.headerHeight != null && showsUnderLayer
            ? panel.headerHeight! * scaleFactor
            : null;
        final double bodyHeight;
        final double underHeight;
        if (hasExplicitHeight) {
          bodyHeight = constraints.maxHeight;
          underHeight = showsUnderLayer
              ? (scaledHeaderHeight != null
                    ? (bodyHeight - scaledHeaderHeight).clamp(
                        0.0,
                        intrinsicUnderHeight,
                      )
                    : math.min(intrinsicUnderHeight, bodyHeight / 2))
              : 0.0;
        } else if (scaledHeaderHeight != null) {
          underHeight = intrinsicUnderHeight;
          bodyHeight = underHeight + scaledHeaderHeight;
        } else {
          bodyHeight =
              _intrinsicKeyAreaHeight(
                layout: layout,
                theme: scaledTheme,
                scaleFactor: scaleFactor,
                bodyUnits: bodyUnits,
              ) +
              (panel.keepsToolbar ? 0 : _hiddenTopBarHeight);
          underHeight = showsUnderLayer
              ? math.min(intrinsicUnderHeight, bodyHeight / 2)
              : 0.0;
        }
        return Stack(
          children: [
            // Invisible, it keeps the column exactly as tall as the keys would
            // be. The panel itself is positioned, so it never sizes the stack.
            SizedBox(width: double.infinity, height: bodyHeight),
            Positioned.fill(
              child: Column(
                children: [
                  Expanded(
                    child: FocusScope(
                      node: _panelFocusNode,
                      // A replacement panel starts with a state of its own.
                      child: KeyedSubtree(
                        key: ValueKey(panelId),
                        child: panel.builder(context, panelContext),
                      ),
                    ),
                  ),
                  if (underLayer != null && underLayout != null)
                    SizedBox(
                      height: underHeight,
                      child: _buildKeyArea(
                        layer: underLayer,
                        layout: underLayout,
                        scaledTheme: scaledTheme,
                        scaleFactor: scaleFactor,
                        hasExplicitHeight: true,
                        explicitHeight: underHeight,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// How many units tall the key area is for [layout].
  double _bodyUnitsFor(KeyboardLayout layout) {
    final units = layout.intrinsicUnits + layout.pinnedUnits;
    final least = widget.bodyUnits;
    if (least == null) return units;
    return layout.pinnedRoot == null ? math.max(least, units) : least;
  }

  /// The height of [layout]'s key area when it is sized from its units.
  double _intrinsicKeyAreaHeight({
    required KeyboardLayout layout,
    required KeyboardTheme theme,
    required double scaleFactor,
    double? bodyUnits,
  }) {
    final units = bodyUnits ?? (layout.intrinsicUnits + layout.pinnedUnits);
    return theme.keyboardPadding.vertical * scaleFactor +
        units * theme.keyHeight * scaleFactor;
  }
}

/// A scroll controller that keeps its offset when its position is recreated.
///
/// A layer change can rebuild the scrollable of a strip, or move it between the
/// scrolling and pinned parts. The controller carries the offset over, until
/// the strip itself is gone and the controller is dropped.
class _KeepOffsetScrollController extends ScrollController {
  double _offset = 0;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return ScrollPositionWithSingleContext(
      physics: physics,
      context: context,
      // The old position knows best while the scrollable is rebuilt.
      initialPixels: oldPosition?.pixels ?? _offset,
      keepScrollOffset: false,
      oldPosition: oldPosition,
    );
  }

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    position.addListener(_remember);
    _remember();
  }

  @override
  void detach(ScrollPosition position) {
    _remember();
    position.removeListener(_remember);
    super.detach(position);
  }

  /// Keeps the last offset, also while an old position is still attached.
  void _remember() {
    if (positions.length == 1) _offset = positions.first.pixels;
  }
}
