import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../composer/composer_rules.dart';
import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../gestures/key_press_owner.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input_scope.dart';
import '../input/text_target.dart';
import '../gestures/sensor_press_owner.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_geometry_cache.dart';
import '../layout/layout_resolver.dart' show LayoutMetrics, LayoutResolution;
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_interaction.dart';
import '../models/keymap.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_language.dart';
import '../models/keyboard_strings.dart';
import '../models/keyboard_layer.dart';
import '../models/keyboard_panel.dart';
import '../models/layered_keyboard_event.dart';
import '../popup/popup_overlay_manager.dart';
import '../popup/popup_types.dart';
import '../suggestions/suggestion.dart';
import '../suggestions/suggestion_session.dart';
import '../suggestions/typed_word_tracker.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_announcement.dart';
import 'keyboard_body.dart';
import 'keyboard_press_owners_scope.dart';
import 'keyboard_options.dart';
import 'key_area_transition.dart';
import 'keyboard_toolbar.dart';
import 'layered_keyboard_key.dart' show KeyGeometryScope, LayeredKeyboardKey;
import 'layered_keyboard_scope.dart';
import 'panel_transition.dart';
import 'suggestion_strip.dart';

export 'keyboard_body.dart' show KeyBuilder, KeyBuilderDetails;

/// An on-screen keyboard made of layers.
///
/// It shows the current layer of [controller] and reports key presses through
/// the controller's events. It does not change any text by itself; see
/// `LayeredKeyboardController.attachTarget`.
///
/// A [controller] may drive only one mounted [LayeredKeyboard] at a time.
///
/// ```dart
/// LayeredKeyboard(
///   controller: controller,
///   theme: KeyboardTheme.materialLight,
///   spacebarLabel: 'English',
/// )
/// ```
final class LayeredKeyboard extends StatefulWidget {
  /// Creates a keyboard driven by [controller].
  const LayeredKeyboard({
    super.key,
    required this.controller,
    this.theme,
    this.strings,
    this.iconResolver,
    this.isVisible = true,
    this.sizing = const KeyboardSizing.stretched(),
    this.behavior = const KeyboardBehavior(),
    this.feedback,
    this.textInputAction,
    this.textInputActionLabel,
    this.spacebarLabel,
    this.shouldRevealCursor = true,
    this.tapRegionGroupId,
    this.toolbar,
    this.footer,
    this.suggestionProvider,
    this.suggestionTarget,
    this.panels = const {},
    this.keyBuilder,
    this.pressPopupBuilder,
    this.semanticLabelBuilder,
    this.interaction = KeyboardInteraction.typing,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
  });

  /// The layers, Shift state and key events of the keyboard.
  final LayeredKeyboardController controller;

  /// How the keyboard looks. Null picks [KeyboardTheme.forPlatform].
  final KeyboardTheme? theme;

  /// The keyboard's own words (panel titles, button labels, spoken
  /// labels) in the language this keyboard shows.
  ///
  /// Null takes the selected language's strings under
  /// `LayeredKeyboardInput`, else English.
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
  /// buttons) are widgets; they draw what they are given. Null takes
  /// the field options' resolver under `LayeredKeyboardInput`.
  final KeyboardIconResolver? iconResolver;

  /// Whether the keyboard is shown. Changing it slides the keyboard in or out.
  final bool isVisible;

  /// How big the keyboard is and how its keys scale with width: its
  /// width, height and least key-area height included. A stretched
  /// sizing's null `bodyUnits` takes the focused field's least
  /// height under `LayeredKeyboardInput`.
  final KeyboardSizing sizing;

  /// What the keyboard does: press previews, hints, alternate slides,
  /// focus navigation and timing. A null `behavior.showPressPopups`
  /// follows the field: off for an obscured field, on otherwise.
  final KeyboardBehavior behavior;

  /// Haptics and sounds. Use [KeyboardFeedback.none] to turn them off.
  ///
  /// Null takes the feedback of the `LayeredKeyboardInput` above, or
  /// the haptic default when there is none.
  final KeyboardFeedback? feedback;

  /// The text field action to show on Enter keys, such as search or send.
  /// Null takes the focused field's action under
  /// `LayeredKeyboardInput`.
  final TextInputAction? textInputAction;

  /// A label supplied by the field for its Enter key.
  ///
  /// It wins over [textInputAction] when set, and is shown as text instead of
  /// an action icon. Null takes the field's label under
  /// `LayeredKeyboardInput`.
  final String? textInputActionLabel;

  /// Text shown on a spacebar that has no label, such as the language.
  final String? spacebarLabel;

  /// Whether each key press scrolls the focused text field to its cursor.
  final bool shouldRevealCursor;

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
  /// of the home indicator itself, as `KeyboardFooter` does. It is part
  /// of a stretched sizing's height.
  final Widget? footer;

  /// Supplies word suggestions for the toolbar slot.
  ///
  /// While a word is being typed and this provider has candidates, a
  /// [SuggestionStrip] replaces [toolbar]. Picking one replaces the word in
  /// [suggestionTarget] and reports it to the provider.
  ///
  /// Suggestions are gated by [allowsSuggestions]: never queried, shown
  /// or learned where it says no. While the controller is private they
  /// still appear, [SuggestionQuery.isPrivate] says so, and the provider
  /// isn't told what is typed or picked. See [SuggestionProvider].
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
  /// The built-in panels (emoji, clipboard, text editing, menu, language
  /// and appearance) come from `flutter_layered_keyboard_panels`; spread
  /// their `panels()` maps in here to register them, under the ids in
  /// [KeyboardPanelIds].
  final Map<String, KeyboardPanel> panels;

  /// Wraps or replaces each key, given its slot and its layer.
  final KeyBuilder? keyBuilder;

  /// Replaces the default press preview.
  final PressPopupBuilder? pressPopupBuilder;

  /// Replaces the spoken label of each key.
  final KeySemanticLabelBuilder? semanticLabelBuilder;

  /// How the keys respond to touches.
  ///
  /// [KeyboardInteraction.typing] is the default. In
  /// [KeyboardInteraction.select] a tap on a key slot, an empty slot
  /// or a sensor slot calls [onKeySelected] instead of pressing the
  /// key: no action runs and no event is sent. In
  /// [KeyboardInteraction.display] touches pass through to the
  /// widgets behind the keyboard, and keys show only what
  /// `LayeredKeyboardController.showPressed` and [marks] set.
  ///
  /// Changing the mode while a key is held releases it the normal
  /// way first.
  final KeyboardInteraction interaction;

  /// Called with a selected slot in [KeyboardInteraction.select].
  final ValueChanged<KeySelection>? onKeySelected;

  /// Called with a selected key group in [KeyboardInteraction.select]
  /// when one of its members is long pressed.
  ///
  /// Without it, a long press in select mode selects the member, as a
  /// tap does. A tap on a member always calls [onKeySelected], with the
  /// member's group in `KeySelection.groupId`.
  final ValueChanged<KeyGroupSelection>? onGroupSelected;

  /// The marks drawn on the keys and sensors, by slot id.
  ///
  /// Marks are paint only, in every interaction mode: they never
  /// change layout, the label's position or the touch area.
  final KeyMarks? marks;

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
  Curve _showCurve = Curves.easeOutCubic;
  bool _isDismissed = false;
  late final AnimationStatusListener _visibilityStatusListener;
  late final FocusScopeNode _focusNode;

  /// Holds the focus of an open panel, so D-pad focus moves into it.
  late final FocusScopeNode _panelFocusNode;

  String? _previousLayerName;
  bool _previousIsCapsLocked = false;
  bool _previousShouldDim = false;
  String? _previousTopPanelId;
  Keymap? _previousKeymap;
  bool _previousIsPrivate = false;
  KeyboardTheme? _cachedScaledTheme;
  double? _cachedScaleFactor;
  KeyboardTheme? _cachedBaseTheme;
  double? _cachedUnitsGapX;
  double? _cachedUnitsGapY;

  KeyboardPanel? _panelFor(String id) => widget.panels[id];

  /// The input scope above this keyboard, without subscribing to it.
  ///
  /// Build subscribes through `LayeredKeyboardInputScope.maybeOf`, so a
  /// scope change rebuilds the keyboard and reaches this during
  /// [didChangeDependencies] and [didUpdateWidget].
  LayeredKeyboardInputScope? get _inputScope =>
      context.getInheritedWidgetOfExactType<LayeredKeyboardInputScope>();

  KeyboardFeedback _resolvedFeedback(LayeredKeyboardInputScope? scope) =>
      widget.feedback ?? scope?.feedback ?? const KeyboardHapticFeedback();

  KeyboardStrings _resolvedStrings(LayeredKeyboardInputScope? scope) =>
      widget.strings ?? scope?.strings ?? KeyboardStrings.english;

  KeyboardIconResolver? _resolvedIconResolver(
    LayeredKeyboardInputScope? scope,
  ) => widget.iconResolver ?? scope?.iconResolver;

  bool _resolvedShowPressPopups(LayeredKeyboardInputScope? scope) =>
      widget.behavior.showPressPopups ?? !(scope?.isObscured ?? false);

  double? _leastBodyUnits(LayeredKeyboardInputScope? scope) =>
      switch (widget.sizing) {
        StretchedKeyboardSizing(:final bodyUnits) =>
          bodyUnits ?? scope?.bodyUnits,
        UnitKeyboardSizing _ => scope?.bodyUnits,
        UnlistedKeyboardSizing() => throw StateError('Never made.'),
      };

  /// How long showing or hiding takes, from the theme's motion.
  Duration get _showDuration =>
      _effectiveTheme.effectiveMotion.showDuration ??
      const Duration(milliseconds: 300);

  /// Applies the theme's show duration and curve to the animation.
  void _syncShowAnimation() {
    final motion = _effectiveTheme.effectiveMotion;
    final curve = motion.showCurve ?? Curves.easeOutCubic;
    if (curve != _showCurve) {
      _showCurve = curve;
      _visibilityAnimation.dispose();
      _visibilityAnimation = CurvedAnimation(
        parent: _animationController,
        curve: curve,
      );
    }
    _animationController.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : (motion.showDuration ?? const Duration(milliseconds: 300));
  }

  final LayoutGeometryCache _geometryCache = LayoutGeometryCache();

  SuggestionSession? _suggestionSession;
  TextTarget? _suggestionTarget;
  TextTarget? _watchedSuggestionTarget;
  StreamSubscription<TextEditingValue>? _suggestionChanges;
  Locale? _appLocale;
  bool _suggestionRefreshScheduled = false;

  /// The word the keys are typing, offered to the provider when it ends.
  final TypedWordTracker _typedWord = TypedWordTracker();

  /// Whether keys typed text since the suggestions last read the field.
  bool _hasTypedSinceRefresh = false;

  bool _suggestionRebuildScheduled = false;

  /// The keyboard-level owner of pointer bindings, shared by every key below.
  final KeyPressOwner _keyPressOwner = KeyPressOwner();

  /// The traversal policy of the keyboard's focus scope: reading order,
  /// with each key group's members ordered by declaration and moved
  /// between by direction inside the group.
  final _GroupTraversalPolicy _traversalPolicy = _GroupTraversalPolicy();

  /// The keyboard-level owner of sensor pointer bindings.
  ///
  /// It is separate from [_keyPressOwner], so a pointer bound to a sensor can
  /// never type a key.
  final SensorPressOwner _sensorPressOwner = SensorPressOwner();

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
      duration: const Duration(milliseconds: 300),
      value: widget.isVisible ? 1.0 : 0.0,
    );
    _visibilityAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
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
    _syncShowAnimation();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animationController.value = widget.isVisible ? 1.0 : 0.0;
    }
    final locale = Localizations.maybeLocaleOf(context);
    final localeChanged = locale != _appLocale;
    _appLocale = locale;
    _syncSuggestionProvider();
    _bindSuggestionTarget();
    if (localeChanged) _scheduleSuggestionRefresh();
  }

  void _syncControllerSnapshot() {
    _previousLayerName = widget.controller.currentLayerName;
    _previousIsCapsLocked = widget.controller.isCapsLockShown;
    _previousShouldDim = _runtime.shouldDim;
    _previousTopPanelId = widget.controller.panels.topPanelId;
    _previousKeymap = widget.controller.keymap;
    _previousIsPrivate = widget.controller.isPrivate;
  }

  /// Tells the controller which panels this widget can show, so a
  /// gesture can ask before opening one.
  void _syncRegisteredPanels() {
    _runtime.setRegisteredPanelIds(widget.panels.keys.toSet());
  }

  @override
  void didUpdateWidget(covariant LayeredKeyboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interaction != widget.interaction) {
      // A mode change releases a held key the normal way first: its
      // session ends with its one release, and its popups go with it.
      _keyPressOwner.releaseForController(widget.controller);
      _sensorPressOwner.releaseForController(widget.controller);
      _popupManagerKey.currentState?.dismissAll();
    }
    _syncRegisteredPanels();
    // Either value may now come from the input scope above, which
    // changed in the same frame as this widget.
    _syncSuggestionProvider();
    _bindSuggestionTarget();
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
        _animationController.duration = _showDuration;
        if (widget.isVisible) {
          _animationController.forward();
        } else {
          _animationController.reverse();
        }
      }
      // A zero-length animation may not notify the status listener.
      _isDismissed = _animationController.isDismissed;
    }
    // The theme may have changed the show duration or curve.
    _syncShowAnimation();
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      oldWidget.controller.removeKeyEventListener(_handleKeyEvent);
      final oldFocus = oldWidget.controller.focusedBinding;
      if (oldFocus != null) {
        KeyboardRuntime.of(
          oldWidget.controller,
        ).replaceFocusedBinding(oldFocus, null);
      }
      _popupManagerKey.currentState?.dismissAll(
        dimController: oldWidget.controller,
      );
      _keyPressOwner.releaseForController(oldWidget.controller);
      _sensorPressOwner.releaseForController(oldWidget.controller);

      widget.controller.addListener(_onControllerChanged);
      widget.controller.addKeyEventListener(_handleKeyEvent);
      _syncControllerSnapshot();
    }
    if (!mapEquals(oldWidget.panels, widget.panels)) {
      // A panel that the new map no longer has cannot be shown, so close it
      // instead of leaving the stack pointing at nothing.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        var top = widget.controller.panels.topPanelId;
        while (top != null && _panelFor(top) == null) {
          widget.controller.panels.close();
          top = widget.controller.panels.topPanelId;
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
    _keyPressOwner.dispose();
    _sensorPressOwner.dispose();
    _gridPointerPositions.clear();
    _stopWatchingSuggestionTarget();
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
        _runtime.releaseAllDevices();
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

  KeyboardRuntime get _runtime => KeyboardRuntime.of(widget.controller);

  void _onControllerChanged() {
    final c = widget.controller;
    final layerChanged = c.currentLayerName != _previousLayerName;
    final capsChanged = c.isCapsLockShown != _previousIsCapsLocked;
    final keymapChanged = c.keymap != _previousKeymap;
    final closedPanelId = _previousTopPanelId;
    final panelChanged = c.panels.topPanelId != closedPanelId;
    if (panelChanged) _measureTopBar();
    if (c.isPrivate != _previousIsPrivate) _scheduleSuggestionRefresh();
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
      final strings = _resolvedStrings(_inputScope);
      void announce(String message) {
        if (sender != null) {
          sender(view, message, direction);
        } else {
          SemanticsService.sendAnnouncement(view, message, direction);
        }
      }

      if (layerChanged) announce('${c.currentLayerName} ${strings.layer}');
      if (capsChanged) {
        announce(c.isCapsLockShown ? strings.capsLockOn : strings.capsLockOff);
      }
      if (panelChanged) {
        final opened = c.panels.topPanelId;
        announce(
          opened != null
              ? '${_panelName(opened, strings)} ${strings.panelOpened}'
              : '${_panelName(closedPanelId!, strings)} ${strings.panelClosed}',
        );
      }
    }

    final needsRebuild =
        layerChanged ||
        keymapChanged ||
        panelChanged ||
        _runtime.shouldDim != _previousShouldDim;
    _syncControllerSnapshot();
    if (needsRebuild) setState(() {});

    if (panelChanged &&
        widget.behavior.enableFocusNavigation &&
        c.panels.hasOpenPanel) {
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
  String _panelName(String panelId, KeyboardStrings strings) {
    final panel = _panelFor(panelId);
    final label = panel?.semanticLabel;
    if (label != null) return label;
    return panel?.semanticLabelBuilder?.call(strings) ?? panelId;
  }

  KeyboardTheme _resolveScaledTheme(
    KeyboardTheme base,
    double scaleFactor, {
    double? unitsGapX,
    double? unitsGapY,
  }) {
    if (identical(base, _cachedBaseTheme) &&
        _cachedScaleFactor == scaleFactor &&
        _cachedUnitsGapX == unitsGapX &&
        _cachedUnitsGapY == unitsGapY &&
        _cachedScaledTheme != null) {
      return _cachedScaledTheme!;
    }
    final scaled = base.scaled(scaleFactor);
    // In units mode the drawn gap is the units spacing, so the
    // theme the keys paint with carries it, not the pixel spacing
    // scaled as an ordinary keyboard's would be.
    final withGap = unitsGapX == null
        ? scaled
        : scaled.copyWith(
            keySpacing: unitsGapX,
            horizontalKeySpacing: unitsGapX,
            verticalKeySpacing: unitsGapY ?? unitsGapX,
          );
    _cachedBaseTheme = base;
    _cachedScaleFactor = scaleFactor;
    _cachedUnitsGapX = unitsGapX;
    _cachedUnitsGapY = unitsGapY;
    _cachedScaledTheme = withGap;
    return withGap;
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
    if (widget.shouldRevealCursor &&
        (event.type == LayeredKeyboardEventType.keyTap ||
            event.type == LayeredKeyboardEventType.keyRepeat)) {
      _revealCursor();
    }
    if (_suggestionSession != null && _typesInSuggestionTarget(event)) {
      if (event.effectiveAction is EnterAction) {
        _endTypedWord();
      } else {
        _hasTypedSinceRefresh |= _typesText(event.effectiveAction);
      }
    }
    _scheduleSuggestionRefresh();
  }

  /// Whether [event] types in the field, and not in a panel's own box or on
  /// another device.
  bool _typesInSuggestionTarget(LayeredKeyboardEvent event) =>
      typesSomething(event) &&
      _runtime.redirectedTextTarget == null &&
      widget.controller.output != KeyboardOutput.emulatedDevices;

  /// Whether [action] puts text in the field, which can go on with a word or
  /// end it.
  static bool _typesText(KeyboardAction action) => switch (action) {
    CharacterAction() ||
    SpaceAction() ||
    TabAction() ||
    MultiTapAction() ||
    MacroAction() ||
    MacroSequenceAction() => true,
    _ => false,
  };

  /// Offers the word being typed to the provider, because Enter ends it.
  ///
  /// The field may clear itself or lose focus on Enter, so this doesn't wait
  /// for the next frame.
  void _endTypedWord() {
    final target = _suggestionTarget;
    if (target == null) return;
    final value = target.value;
    if (_hasTypedSinceRefresh) {
      _hasTypedSinceRefresh = false;
      _learn(target, _typedWord.typed(value, locale: _textLocale));
    }
    _learn(target, _typedWord.end(value, locale: _textLocale));
  }

  /// Offers [commit] to the provider, where [target] allows learning.
  void _learn(TextTarget target, SuggestionCommit? commit) {
    if (commit == null || widget.controller.isPrivate) return;
    final hints = target.hints;
    if (!allowsSuggestions(hints) || !hints.isLearningAllowed) return;
    _suggestionSession?.learn(commit);
  }

  // Suggestions.

  /// The locale of what is typed.
  Locale? get _textLocale {
    final language = _inputScope?.language ?? _runtime.attachedLanguage;
    return language == null
        ? _appLocale
        : localeOfLanguage(language, _appLocale);
  }

  void _syncSuggestionProvider() {
    final provider =
        widget.suggestionProvider ?? _inputScope?.suggestionProvider;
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
    final target = widget.suggestionTarget ?? _inputScope?.suggestionTarget;
    if (identical(target, _watchedSuggestionTarget)) return;
    _stopWatchingSuggestionTarget();
    _watchedSuggestionTarget = target;
    _suggestionChanges = null;
    _suggestionTarget = target;
    _typedWord.forget();
    _hasTypedSinceRefresh = false;
    // Never leave the old field's words over a new one, even for a frame.
    _suggestionSession?.update(null);
    if (target == null) return;
    addTargetWriteListener(target, _scheduleSuggestionRefresh);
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

  void _stopWatchingSuggestionTarget() {
    unawaited(_suggestionChanges?.cancel());
    if (_watchedSuggestionTarget case final target?) {
      removeTargetWriteListener(target, _scheduleSuggestionRefresh);
    }
    _watchedSuggestionTarget = null;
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
    final hasTyped = _hasTypedSinceRefresh;
    _hasTypedSinceRefresh = false;
    if (target == null || !allowsSuggestions(target.hints)) {
      _typedWord.forget();
      session.update(null);
      return;
    }
    final value = target.value;
    if (hasTyped) {
      _learn(target, _typedWord.typed(value, locale: _textLocale));
    } else {
      _typedWord.moved(value);
    }
    session.update(
      SuggestionQuery.forValue(
        value,
        locale: _textLocale,
        isPrivate:
            widget.controller.isPrivate || !target.hints.isLearningAllowed,
      ),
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

  /// Replaces the word at the cursor with [suggestion], and puts the cursor
  /// where the next word begins.
  void _selectSuggestion(Suggestion suggestion) {
    final target = _suggestionTarget;
    if (target == null) return;
    if (!allowsSuggestions(target.hints)) return;
    final value = target.value;
    final range = SuggestionQuery.pickedRange(value);
    if (range.isCollapsed) return;
    final rest = value.text.substring(range.end);
    final isBeforeSpace = rest.startsWith(' ');
    // Before a comma or a bracket the word takes no space.
    final needsSpace =
        !suggestion.text.endsWith(' ') &&
        (rest.isEmpty || isBeforeSpace || rest.trimLeft().length < rest.length);
    target.replaceRange(
      // A space that is there already is written again, so the cursor ends up
      // behind it.
      TextRange(
        start: range.start,
        end: isBeforeSpace ? range.end + 1 : range.end,
      ),
      needsSpace ? '${suggestion.text} ' : suggestion.text,
    );
    // The pick ends the word, so it is not learned again as a typed one.
    _typedWord.forget();
    _hasTypedSinceRefresh = false;
    final typed = value.text.substring(range.start, range.end);
    _learn(
      target,
      SuggestionCommit(
        word: suggestion.text,
        typedWord: typed == suggestion.text ? null : typed,
        textBefore: SuggestionQuery.textBefore(value.text, range.start),
        locale: _textLocale,
        isPicked: true,
      ),
    );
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

  /// Cancels any held key or sensor press owned by the pointer that started
  /// scrolling [notification].
  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      final details = notification.dragDetails;
      if (details != null && notification.metrics.maxScrollExtent > 0) {
        final pointer = _gridPointerAt(details.globalPosition);
        if (pointer != null) {
          _keyPressOwner.cancelForScroll(pointer);
          _sensorPressOwner.handlePointerCancel(
            PointerCancelEvent(
              pointer: pointer,
              position: details.globalPosition,
            ),
          );
        }
      }
    }
    // The keyboard's scrolling is private: a host scroll view must
    // not dismiss its field or react to it.
    return true;
  }

  Widget _trackGridPointers(Widget child) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) =>
        _gridPointerPositions[event.pointer] = event.position,
    onPointerMove: (event) =>
        _gridPointerPositions[event.pointer] = event.position,
    onPointerUp: (event) => _gridPointerPositions.remove(event.pointer),
    onPointerCancel: (event) => _gridPointerPositions.remove(event.pointer),
    child: child,
  );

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
      KeyboardTheme.forPlatform(
        defaultTargetPlatform,
        MediaQuery.platformBrightnessOf(context),
      );

  @override
  Widget build(BuildContext context) {
    final layer = widget.controller.currentLayer;
    // A validated keymap has a layout for every layer.
    final layout = widget.controller.keymap.layoutFor(layer.layoutId)!;
    final theme = _effectiveTheme;
    final inputScope = LayeredKeyboardInputScope.maybeOf(context);
    final sizing = widget.sizing;
    final behavior = widget.behavior;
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
        // Clipped only while it slides in or out, so a case's shadow may
        // fall outside the keyboard once it is shown. The clip stays in the
        // tree either way, so the keys keep their state.
        return ClipRect(
          clipBehavior: sizeFactor >= 1 ? Clip.none : Clip.hardEdge,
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
                      // True-unit sizing sizes the keyboard from the
                      // keymap, centred in the space it gets, instead
                      // of stretching it to fill that space. The mode
                      // the sizing is not in reads as its defaults,
                      // as it did when both modes shared one type.
                      final bool isUnits = sizing is UnitKeyboardSizing;
                      final StretchedKeyboardSizing stretched =
                          switch (sizing) {
                            final StretchedKeyboardSizing s => s,
                            UnitKeyboardSizing _ =>
                              const StretchedKeyboardSizing(),
                            UnlistedKeyboardSizing() => throw StateError(
                              'Never made.',
                            ),
                          };
                      final UnitKeyboardSizing units = switch (sizing) {
                        final UnitKeyboardSizing u => u,
                        StretchedKeyboardSizing _ => const UnitKeyboardSizing(),
                        UnlistedKeyboardSizing() => throw StateError(
                          'Never made.',
                        ),
                      };
                      final double keymapWidthUnits = isUnits
                          ? (widget.controller.keymap.widthUnits > 0
                                ? widget.controller.keymap.widthUnits
                                : layout.widthUnits)
                          : 0;
                      final double keymapHeightUnits = isUnits
                          ? (widget.controller.keymap.heightUnits > 0
                                ? widget.controller.keymap.heightUnits
                                : layout.heightUnits)
                          : 0;
                      // The case is part of the room the keys may use, so
                      // fitting the unit leaves it its padding. Scroll keeps
                      // the unit and scrolls the case with the keys instead.
                      final KeyboardCaseTheme caseTheme = theme.board.caseTheme;
                      final KeyboardCaseFit caseFit =
                          caseTheme.fit ?? KeyboardCaseFit.width;
                      // An empty case paints nothing, so it does not stretch
                      // the board either: that keeps today's layout exact.
                      final bool hasCase =
                          caseTheme.decoration != null ||
                          caseTheme.plate != null ||
                          caseTheme.padding != EdgeInsets.zero;
                      final double unitWidth = isUnits
                          ? _resolveUnitSize(
                              units,
                              constraints.maxWidth.isFinite
                                  ? math.max(
                                      0.0,
                                      constraints.maxWidth -
                                          caseTheme.padding.horizontal,
                                    )
                                  : constraints.maxWidth,
                              keymapWidthUnits,
                            )
                          : 0;
                      final double unitsKeyboardWidth =
                          keymapWidthUnits * unitWidth;
                      final double unitsKeyboardHeight =
                          keymapHeightUnits * unitWidth * units.unitAspectRatio;
                      final double unitsCaseWidth = isUnits
                          ? unitsKeyboardWidth + caseTheme.padding.horizontal
                          : 0;
                      final bool unitsScrolls =
                          isUnits &&
                          units.overflow == KeyboardUnitOverflow.scroll &&
                          constraints.maxWidth.isFinite &&
                          unitsCaseWidth > constraints.maxWidth;
                      final bool tightHeight =
                          constraints.minHeight == constraints.maxHeight &&
                          constraints.maxHeight.isFinite;

                      double rawWidth =
                          stretched.width ??
                          (constraints.maxWidth.isFinite
                              ? constraints.maxWidth
                              : stretched.maxWidth);
                      if (constraints.maxWidth.isFinite &&
                          rawWidth > constraints.maxWidth) {
                        rawWidth = constraints.maxWidth;
                      }
                      final double clampLow =
                          stretched.minWidth <= stretched.maxWidth
                          ? stretched.minWidth
                          : stretched.maxWidth;
                      final double clampHigh =
                          stretched.minWidth <= stretched.maxWidth
                          ? stretched.maxWidth
                          : stretched.minWidth;
                      final double effectiveWidth = rawWidth.clamp(
                        clampLow,
                        clampHigh,
                      );

                      // In units mode the labels scale with the unit,
                      // against the theme's own key height.
                      final scaleFactor = isUnits
                          ? (unitWidth > 0
                                ? unitWidth /
                                      (theme.keyHeight > 0
                                          ? theme.keyHeight
                                          : 52)
                                : 1.0)
                          : (effectiveWidth / stretched.baseWidth).clamp(
                              stretched.minScale,
                              stretched.maxScale,
                            );

                      // A case's padding scales with a stretched keyboard,
                      // like the board's own; in true units it is the
                      // padding the unit was fitted around.
                      final EdgeInsets casePadding = isUnits
                          ? caseTheme.padding
                          : caseTheme.padding * scaleFactor;

                      final scaledTheme = _resolveScaledTheme(
                        theme,
                        scaleFactor,
                        unitsGapX: isUnits ? units.spacing * unitWidth : null,
                        unitsGapY: isUnits
                            ? units.spacing * unitWidth * units.unitAspectRatio
                            : null,
                      );

                      final Color effectiveOuterColor =
                          theme.board.outerBackgroundColor ??
                          _getTonalColor(theme.board.backgroundColor);

                      final double bodyWidth = isUnits
                          ? (!unitsScrolls &&
                                    hasCase &&
                                    caseFit == KeyboardCaseFit.width &&
                                    constraints.maxWidth.isFinite
                                ? constraints.maxWidth
                                : unitsCaseWidth)
                          : (stretched.width ??
                                (constraints.maxWidth.isFinite
                                    ? double.infinity
                                    : effectiveWidth));

                      final bool hasExplicitHeight = stretched.height != null;

                      final double? bodyUnits = isUnits
                          ? layout.heightUnits
                          : hasExplicitHeight
                          ? null
                          : _bodyUnitsFor(layout, _leastBodyUnits(inputScope));

                      // In units mode the metrics are the keyboard's
                      // own: no theme padding, and the gap is a
                      // fraction of 1u, so a cell is exactly one unit.
                      LayoutMetrics? unitsMetrics;
                      if (isUnits) {
                        final layoutHeight = layout.heightUnits;
                        unitsMetrics = LayoutMetrics(
                          width: unitsKeyboardWidth,
                          unitHeight: unitWidth * units.unitAspectRatio,
                          height:
                              layoutHeight * unitWidth * units.unitAspectRatio,
                          bodyUnits: layoutHeight,
                          keyGap: Size(
                            units.spacing * unitWidth,
                            units.spacing * unitWidth * units.unitAspectRatio,
                          ),
                          padding: EdgeInsets.zero,
                          // Polygon keys round their corners by the key
                          // corner radius, scaled with the unit like the
                          // labels are.
                          keyCornerRadius: keyboardThemeCornerRadius(
                            scaledTheme,
                            scaleFactor,
                          ),
                          groupDefaultPadding:
                              scaledTheme.effectiveKeyGroup.defaultPadding,
                        );
                      }

                      // The key area resolves its geometry from the room it
                      // finally gets, after the toolbar.
                      final Widget rawKeyArea = _buildKeyArea(
                        layer: layer,
                        layout: layout,
                        scaledTheme: scaledTheme,
                        scaleFactor: scaleFactor,
                        hasExplicitHeight: hasExplicitHeight,
                        bodyUnits: bodyUnits,
                        metricsOverride: unitsMetrics,
                      );
                      final Widget keyArea = _KeyboardCase(
                        theme: scaledTheme,
                        padding: casePadding,
                        fit: unitsScrolls ? KeyboardCaseFit.keys : caseFit,
                        child: isUnits
                            ? SizedBox(
                                width: unitsKeyboardWidth,
                                height: unitsKeyboardHeight,
                                child: rawKeyArea,
                              )
                            : rawKeyArea,
                      );

                      final String? panelId =
                          widget.controller.panels.topPanelId;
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
                          (panel == null || panel.showToolbar)) {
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
                              strings: _resolvedStrings(inputScope),
                            );

                      final Widget keyboardBody = Container(
                        key: const ValueKey('layered-keyboard-body'),
                        width: bodyWidth,
                        height: stretched.height,
                        color: theme.board.backgroundColor,
                        child: SafeArea(
                          top: false,
                          // A keyboard in true units is exactly as
                          // tall as its units, safe area included in
                          // the space it is centred in, not added on.
                          bottom: !isUnits && widget.footer == null,
                          child: FocusTraversalGroup(
                            policy: _traversalPolicy,
                            child: Listener(
                              onPointerMove: (event) {
                                _keyPressOwner.handlePointerMove(event);
                                _sensorPressOwner.handlePointerMove(event);
                              },
                              onPointerUp: (event) {
                                _gridPointerPositions.remove(event.pointer);
                                _keyPressOwner.handlePointerUp(event);
                                _sensorPressOwner.handlePointerUp(event);
                              },
                              onPointerCancel: (event) {
                                _gridPointerPositions.remove(event.pointer);
                                _keyPressOwner.handlePointerCancel(event);
                                _sensorPressOwner.handlePointerCancel(event);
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
                                          widget.controller.panels.stack.length,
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

                      // A keyboard in true units is centred in the
                      // space it gets, at its own size. One that
                      // does not fit with scroll overflow sits in a
                      // horizontal scroll view of the given width,
                      // which takes no key presses while it scrolls.
                      final Widget outerContent;
                      if (!isUnits) {
                        outerContent = Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: clampLow,
                              maxWidth: clampHigh,
                            ),
                            child: keyboardBody,
                          ),
                        );
                      } else if (unitsScrolls) {
                        outerContent = NotificationListener<ScrollNotification>(
                          onNotification: _handleScrollNotification,
                          child: SingleChildScrollView(
                            primary: false,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: unitsCaseWidth,
                              child: keyboardBody,
                            ),
                          ),
                        );
                      } else {
                        outerContent = Align(
                          alignment: Alignment.center,
                          heightFactor: tightHeight ? null : 1,
                          child: SizedBox(
                            width: bodyWidth,
                            child: keyboardBody,
                          ),
                        );
                      }

                      return KeyboardPressOwnersScope(
                        keyPressOwner: _keyPressOwner,
                        sensorPressOwner: _sensorPressOwner,
                        child: LayeredKeyboardScope.internal(
                          controller: widget.controller,
                          theme: scaledTheme,
                          strings: _resolvedStrings(inputScope),
                          iconResolver: _resolvedIconResolver(inputScope),
                          feedback: _resolvedFeedback(inputScope),
                          showPressPopups: _resolvedShowPressPopups(inputScope),
                          enableFocusNavigation: behavior.enableFocusNavigation,
                          scaleFactor: scaleFactor,
                          pressPopupBuilder: widget.pressPopupBuilder,
                          pressedBindings: widget.controller.pressedBindings,
                          semanticLabelBuilder: widget.semanticLabelBuilder,
                          enableSpacebarTrackpad:
                              behavior.enableSpacebarTrackpad,
                          enableAlternateSlide: behavior.enableAlternateSlide,
                          alternateSlideThreshold:
                              behavior.alternateSlideThreshold,
                          enableKeyPressAnimation:
                              behavior.enableKeyPressAnimation,
                          longPressDuration: behavior.longPressDuration,
                          textInputAction:
                              widget.textInputAction ??
                              inputScope?.textInputAction,
                          textInputActionLabel:
                              widget.textInputActionLabel ??
                              inputScope?.textInputActionLabel,
                          spacebarLabel: widget.spacebarLabel,
                          showKeyHints: behavior.showKeyHints,
                          showKeyCaptions: behavior.showKeyCaptions,
                          interaction: widget.interaction,
                          onKeySelected: widget.onKeySelected,
                          onGroupSelected: widget.onGroupSelected,
                          marks: widget.marks,
                          pressedKeyIds: widget.controller.pressedKeyIds,
                          alternatePopupOrientation:
                              behavior.alternatePopupOrientation,
                          child: PopupOverlayManager(
                            key: _popupManagerKey,
                            controller: widget.controller,
                            pressPopupBuilder: widget.pressPopupBuilder,
                            iconResolver: _resolvedIconResolver(inputScope),
                            tapRegionGroupId: widget.tapRegionGroupId,
                            child: Stack(
                              children: [
                                Container(
                                  key: const ValueKey('layered-keyboard-outer'),
                                  width: isUnits
                                      ? (constraints.maxWidth.isFinite
                                            ? constraints.maxWidth
                                            : unitsCaseWidth)
                                      : bodyWidth,
                                  height: isUnits && tightHeight
                                      ? constraints.maxHeight
                                      : null,
                                  color: effectiveOuterColor,
                                  child: outerContent,
                                ),
                                if (behavior.isDimmedOnAlternatePopup)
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
                                          _runtime.shouldDim ? 0.45 : 0.0,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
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
      child: widget.interaction == KeyboardInteraction.display
          ? IgnorePointer(child: keyboard)
          : keyboard,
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
    LayoutMetrics? metricsOverride,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics =
            metricsOverride ??
            keyboardBodyMetrics(
              width: constraints.maxWidth,
              theme: scaledTheme,
              scaleFactor: scaleFactor,
              height: hasExplicitHeight
                  ? (explicitHeight ?? constraints.maxHeight)
                  : null,
              bodyUnits: bodyUnits,
            );
        final bindings = layer.bindings;
        final split = _geometryCache.resolveSplit(layout, metrics);
        _traversalPolicy.update(split.scrolling, split.pinned);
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
          onNotification: _handleScrollNotification,
          child: SingleChildScrollView(
            primary: false,
            physics: canScroll ? null : const NeverScrollableScrollPhysics(),
            child: _trackGridPointers(
              KeyboardBody(
                size: split.scrolling.size,
                geometry: split.scrolling.geometry,
                sensors: widget.controller.keymap.sensors,
                sensorGeometry: split.scrolling.sensors,
                strips: split.scrolling.strips,
                groups: split.scrolling.groups,
                stripControllerFor: _stripController,
                bindings: bindings,
                layerName: layer.name,
                showKeyHints: layer.showKeyHints,
                keyBuilder: widget.keyBuilder,
                hitPolicy: widget.behavior.shapeHitPolicy,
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
                _trackGridPointers(
                  KeyboardBody(
                    size: split.pinned.size,
                    geometry: split.pinned.geometry,
                    sensors: widget.controller.keymap.sensors,
                    sensorGeometry: split.pinned.sensors,
                    strips: split.pinned.strips,
                    groups: split.pinned.groups,
                    stripControllerFor: _stripController,
                    bindings: bindings,
                    layerName: layer.name,
                    showKeyHints: layer.showKeyHints,
                    keyBuilder: widget.keyBuilder,
                    hitPolicy: widget.behavior.shapeHitPolicy,
                  ),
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
    required KeyboardStrings strings,
    double? bodyUnits,
  }) {
    final panelContext = KeyboardPanelContext(
      panelId: panelId,
      controller: widget.controller,
      theme: scaledTheme,
      scaleFactor: scaleFactor,
      strings: strings,
    );
    final underLayerName = panel.keyLayerName;
    final underLayer = underLayerName == null
        ? null
        : widget.controller.keymap.layer(underLayerName);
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
              (panel.showToolbar ? 0 : _hiddenTopBarHeight);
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
  double _bodyUnitsFor(KeyboardLayout layout, double? least) {
    final units = layout.intrinsicUnits + layout.pinnedUnits;
    if (least == null) return units;
    return layout.pinnedRoot == null ? math.max(least, units) : least;
  }

  /// The size of 1u for [sizing] in an [availableWidth] space.
  ///
  /// A fixed unit size wins unless the keyboard does not fit and
  /// the overflow is scale. Fitting sizes to the width, clamped to
  /// the sizing's limits, and only scroll keeps a fitting unit at
  /// the minimum when that still does not fit.
  static double _resolveUnitSize(
    UnitKeyboardSizing sizing,
    double availableWidth,
    double widthUnits,
  ) {
    if (widthUnits <= 0) return sizing.unitSize ?? sizing.maxUnitSize;
    if (!availableWidth.isFinite) {
      return sizing.unitSize ?? sizing.maxUnitSize;
    }
    final fitted =
        sizing.unitSize ??
        (availableWidth / widthUnits).clamp(
          sizing.minUnitSize,
          sizing.maxUnitSize,
        );
    if (sizing.overflow == KeyboardUnitOverflow.scale &&
        widthUnits * fitted > availableWidth) {
      return availableWidth / widthUnits;
    }
    return fitted;
  }

  /// The height of [layout]'s key area when it is sized from its units.
  double _intrinsicKeyAreaHeight({
    required KeyboardLayout layout,
    required KeyboardTheme theme,
    required double scaleFactor,
    double? bodyUnits,
  }) {
    final units = bodyUnits ?? (layout.intrinsicUnits + layout.pinnedUnits);
    return theme.board.padding.vertical * scaleFactor +
        units * theme.keyHeight * scaleFactor;
  }
}

/// The case around a keyboard's key area.
///
/// A plain decorated box: the keys inside share its origin for painting and
/// hit testing, so padding never moves a key away from its touch area. It
/// surrounds the key area only; the toolbar, suggestions, panels and footer
/// are its siblings.
class _KeyboardCase extends StatelessWidget {
  const _KeyboardCase({
    required this.theme,
    required this.padding,
    required this.fit,
    required this.child,
  });

  /// The scaled theme, whose board holds the case's decorations.
  final KeyboardTheme theme;

  /// The padding between the case's edge and the keys, already scaled.
  final EdgeInsets padding;

  /// How the case fits the space it is given.
  final KeyboardCaseFit fit;

  /// The key area.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final caseTheme = theme.board.caseTheme;
    final plate = caseTheme.plate;
    Widget content = child;
    if (plate != null) {
      // Behind the keys, so it shows through their gaps; the keys come last
      // and take their touches first.
      content = Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: DecoratedBox(decoration: plate)),
          content,
        ],
      );
    }
    // A width-filling case has more room than its keys: they stay centred
    // at their own size, with at least the padding around them.
    if (fit == KeyboardCaseFit.width) {
      content = Align(
        alignment: Alignment.center,
        heightFactor: 1,
        child: content,
      );
    }
    content = Padding(padding: padding, child: content);
    final decoration = caseTheme.decoration;
    if (decoration != null) {
      // Not a Container: its decoration would add the border's width to the
      // padding, and the padding is the inset from the case's edge.
      content = DecoratedBox(decoration: decoration, child: content);
    }
    if (fit == KeyboardCaseFit.width) {
      content = SizedBox(width: double.infinity, child: content);
    }
    return KeyedSubtree(
      key: const ValueKey('layered-keyboard-case'),
      child: content,
    );
  }
}

/// Reading-order traversal that treats each key group as one traversal
/// group.
///
/// The keyboard body is a flat layout, so a group's members cannot sit
/// under one [FocusTraversalGroup] widget; this policy is that group
/// instead. Tab order inside a group is declaration order, as one block
/// where reading order first reaches the group. Directional movement from
/// a member goes to the nearest member in that direction, and leaves
/// the group at its edge; entering the group from outside is reading
/// order's nearest member in the direction of travel.
class _GroupTraversalPolicy extends ReadingOrderTraversalPolicy {
  final Map<String, String> _groupOfSlot = {};
  final Map<String, Rect> _boundsOfSlot = {};
  final Map<String, List<String>> _membersOfGroup = {};

  /// Points the policy at the groups and keys of [scrolling] and
  /// [pinned], the two parts of the layout being shown.
  void update(LayoutResolution scrolling, LayoutResolution pinned) {
    _groupOfSlot.clear();
    _boundsOfSlot.clear();
    _membersOfGroup.clear();
    for (final resolution in [scrolling, pinned]) {
      for (final group in resolution.groups) {
        _membersOfGroup[group.id] = group.memberIds;
      }
      for (final MapEntry(:key, :value) in resolution.geometry.entries) {
        _boundsOfSlot[key] = value.bounds;
        final groupId = value.groupId;
        if (groupId != null) _groupOfSlot[key] = groupId;
      }
    }
  }

  static String? _slotOf(FocusNode node) {
    final context = node.context;
    if (context == null) return null;
    final key = context.findAncestorWidgetOfExactType<LayeredKeyboardKey>();
    if (key?.slotId != null) return key!.slotId;
    return context
        .findAncestorWidgetOfExactType<KeyGeometryScope>()
        ?.geometry
        ?.slotId;
  }

  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) {
    final sorted = super.sortDescendants(descendants, currentNode).toList();
    for (final MapEntry(:key, value: members) in _membersOfGroup.entries) {
      final bySlot = <String, FocusNode>{};
      final indices = <int>[];
      for (var i = 0; i < sorted.length; i++) {
        final slot = _slotOf(sorted[i]);
        if (_groupOfSlot[slot] != key || slot == null) continue;
        bySlot[slot] = sorted[i];
        indices.add(i);
      }
      if (indices.length < 2) continue;
      // One traversal group tabs as one block: its members, in
      // declaration order, where reading order first reaches the group.
      final ordered = [
        for (final memberId in members)
          if (bySlot[memberId] != null) bySlot[memberId]!,
        for (final index in indices)
          if (!members.contains(_slotOf(sorted[index]))) sorted[index],
      ];
      for (final index in indices.reversed) {
        sorted.removeAt(index);
      }
      sorted.insertAll(indices.first, ordered);
    }
    return sorted;
  }

  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final slot = _slotOf(currentNode);
    final groupId = slot == null ? null : _groupOfSlot[slot];
    final currentBounds = slot == null ? null : _boundsOfSlot[slot];
    final members = groupId == null ? null : _membersOfGroup[groupId];
    if (slot == null || currentBounds == null || members == null) {
      return super.inDirection(currentNode, direction);
    }
    final scope = currentNode.nearestScope;
    if (scope == null) return super.inDirection(currentNode, direction);
    FocusNode? best;
    var bestRatio = double.infinity;
    var bestPrimary = double.infinity;
    for (final memberId in members) {
      if (memberId == slot) continue;
      final bounds = _boundsOfSlot[memberId];
      if (bounds == null) continue;
      final delta = bounds.center - currentBounds.center;
      final (primary, perpendicular) = switch (direction) {
        TraversalDirection.right => (delta.dx, delta.dy.abs()),
        TraversalDirection.left => (-delta.dx, delta.dy.abs()),
        TraversalDirection.down => (delta.dy, delta.dx.abs()),
        TraversalDirection.up => (-delta.dy, delta.dx.abs()),
      };
      if (primary <= 0) continue;
      // The most aligned member in the direction first (down from the
      // top arm reaches the centre or the bottom arm, not a side arm),
      // then the nearest of those.
      final ratio = perpendicular / primary;
      final better =
          ratio < bestRatio - 1e-6 ||
          ((ratio - bestRatio).abs() <= 1e-6 && primary < bestPrimary);
      if (!better) continue;
      for (final candidate in scope.traversalDescendants) {
        if (_slotOf(candidate) == memberId && candidate.canRequestFocus) {
          best = candidate;
          bestRatio = ratio;
          bestPrimary = primary;
          break;
        }
      }
    }
    if (best != null) {
      best.requestFocus();
      return true;
    }
    return super.inDirection(currentNode, direction);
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
