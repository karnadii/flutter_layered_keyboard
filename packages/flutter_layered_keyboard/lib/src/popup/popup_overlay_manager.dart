import 'dart:collection';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../input/layered_keyboard_input_scope.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/key_label_builder.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_strings.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/custom_key_label.dart';
import '../widgets/keyboard_options.dart';
import '../widgets/layered_keyboard_key.dart';
import '../widgets/layered_keyboard_scope.dart';
import 'alternate_popup.dart';
import 'key_popup.dart';
import 'popup_container.dart';
import 'popup_host_space.dart';
import 'popup_types.dart';

/// Which kind of popup is currently stored in [PopupOverlayData].
enum PopupOverlayKind {
  /// A press popup showing the key label.
  press,

  /// An alternate popup showing long-press options.
  alternate,
}

/// Centralized data for popup overlays.
@immutable
class PopupOverlayData {
  /// Creates press popup data.
  const PopupOverlayData.press({
    required this.label,
    required this.theme,
    required this.offset,
    required this.size,
    required this.scaleFactor,
    this.builder,
    this.labelBuilder,
    this.isUpperCase = false,
    this.isAlternate = false,
  }) : kind = PopupOverlayKind.press,
       alternates = const [],
       highlightedIndex = -1,
       pivotIndex = 0,
       onAlternateSelected = null,
       showDismissBarrier = false,
       enableFocusNavigation = false,
       orientation = AlternatePopupOrientation.horizontal;

  /// Creates alternate popup data.
  const PopupOverlayData.alternate({
    required this.alternates,
    required this.highlightedIndex,
    required this.theme,
    required this.offset,
    required this.size,
    required this.scaleFactor,
    required this.isUpperCase,
    this.pivotIndex = 0,
    this.onAlternateSelected,
    this.showDismissBarrier = false,
    this.enableFocusNavigation = false,
    this.orientation = AlternatePopupOrientation.horizontal,
  }) : kind = PopupOverlayKind.alternate,
       label = '',
       isAlternate = false,
       builder = null,
       labelBuilder = null;

  /// Which popup this data describes.
  final PopupOverlayKind kind;

  /// Text label for a press popup.
  final String label;

  /// Whether a press popup previews an alternate instead of the key.
  final bool isAlternate;

  /// Custom builder for a press popup. Null uses the default [KeyPopup].
  final PressPopupBuilder? builder;

  /// Custom content of a press popup, in place of [label].
  final KeyLabelBuilder? labelBuilder;

  /// Resolved theme for the popup.
  final KeyboardTheme theme;

  /// Global offset of the key that triggered the popup.
  final Offset offset;

  /// Size of the key that triggered the popup.
  final Size size;

  /// Scale factor for responsive sizing.
  final double scaleFactor;

  /// Alternate options for an alternate popup.
  final List<KeyAlternate> alternates;

  /// Currently highlighted alternate index (-1 if none).
  final int highlightedIndex;

  /// Whether uppercase mode is active.
  final bool isUpperCase;

  /// Index centered over the key.
  final int pivotIndex;

  /// Optional callback invoked when an alternate item is tapped.
  final ValueChanged<int>? onAlternateSelected;

  /// Whether the alternate popup shows a dismiss barrier beneath its items.
  final bool showDismissBarrier;

  /// Whether this popup was opened on a keyboard with focus navigation.
  final bool enableFocusNavigation;

  /// Whether alternate options form a row grid or a single column.
  final AlternatePopupOrientation orientation;

  /// Creates a copy with an updated highlight index (alternate only).
  PopupOverlayData copyWithHighlightedIndex(int index) {
    if (kind != PopupOverlayKind.alternate) return this;
    return PopupOverlayData.alternate(
      alternates: alternates,
      highlightedIndex: index,
      theme: theme,
      offset: offset,
      size: size,
      scaleFactor: scaleFactor,
      isUpperCase: isUpperCase,
      pivotIndex: pivotIndex,
      onAlternateSelected: onAlternateSelected,
      showDismissBarrier: showDismissBarrier,
      enableFocusNavigation: enableFocusNavigation,
      orientation: orientation,
    );
  }
}

/// Inherited access to the nearest [PopupOverlayManager].
class PopupOverlayController extends InheritedWidget {
  /// Creates a [PopupOverlayController].
  const PopupOverlayController({
    super.key,
    required this.managerState,
    required super.child,
  });

  /// The owning manager state that performs overlay mutations.
  final PopupOverlayManagerState managerState;

  /// Shows a press popup owned by [owner].
  void showPressPopup({
    required KeyBinding owner,
    required String label,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    PressPopupBuilder? builder,
    KeyLabelBuilder? labelBuilder,
    bool isUpperCase = false,
    bool isAlternate = false,
  }) => managerState.showPressPopup(
    owner: owner,
    label: label,
    theme: theme,
    offset: offset,
    size: size,
    scaleFactor: scaleFactor,
    builder: builder,
    labelBuilder: labelBuilder,
    isUpperCase: isUpperCase,
    isAlternate: isAlternate,
  );

  /// Hides the press popup only if [owner] currently owns it.
  void hidePressPopup({required KeyBinding owner}) =>
      managerState.hidePressPopup(owner: owner);

  /// Shows an alternate popup owned by [owner].
  void showAlternatePopup({
    required KeyBinding owner,
    required List<KeyAlternate> alternates,
    required int highlightedIndex,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    required bool isUpperCase,
    int pivotIndex = 0,
    ValueChanged<int>? onAlternateSelected,
    bool showDismissBarrier = false,
    bool enableFocusNavigation = false,
    AlternatePopupOrientation orientation =
        AlternatePopupOrientation.horizontal,
  }) => managerState.showAlternatePopup(
    owner: owner,
    alternates: alternates,
    highlightedIndex: highlightedIndex,
    theme: theme,
    offset: offset,
    size: size,
    scaleFactor: scaleFactor,
    isUpperCase: isUpperCase,
    pivotIndex: pivotIndex,
    onAlternateSelected: onAlternateSelected,
    showDismissBarrier: showDismissBarrier,
    enableFocusNavigation: enableFocusNavigation,
    orientation: orientation,
  );

  /// Whether this manager currently owns an alternate popup for [owner].
  bool hasAlternatePopup({required KeyBinding owner}) =>
      managerState.hasAlternatePopup(owner: owner);

  /// Updates the highlighted alternate index for [owner].
  void updateAlternateHighlight({
    required KeyBinding owner,
    required int highlightedIndex,
  }) => managerState.updateAlternateHighlight(
    owner: owner,
    highlightedIndex: highlightedIndex,
  );

  /// Hides the alternate popup only if [owner] currently owns it.
  void hideAlternatePopup({required KeyBinding owner}) =>
      managerState.hideAlternatePopup(owner: owner);

  /// Returns the nearest controller without subscribing, or null.
  static PopupOverlayController? maybeOf(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<PopupOverlayController>();
    if (element == null) return null;
    return element.widget as PopupOverlayController;
  }

  /// Returns the nearest controller, asserting presence.
  static PopupOverlayController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(
      controller != null,
      'No PopupOverlayController found in widget tree. '
      'Did you forget to wrap with PopupOverlayManager?',
    );
    return controller!;
  }

  @override
  bool updateShouldNotify(PopupOverlayController oldWidget) =>
      managerState != oldWidget.managerState;
}

/// Owns the single popup [OverlayEntry] for the whole keyboard.
class PopupOverlayManager extends StatefulWidget {
  /// Creates a [PopupOverlayManager].
  const PopupOverlayManager({
    super.key,
    required this.controller,
    required this.child,
    this.pressPopupBuilder,
    this.iconResolver,
    this.tapRegionGroupId,
  });

  /// Maps a key icon to the selected icon pack's glyph for the
  /// popups' icons, as the keys themselves are mapped.
  final KeyboardIconResolver? iconResolver;

  /// Tap region the popups belong to; null joins the text fields' region.
  final Object? tapRegionGroupId;

  /// Controller used for dim counting.
  final LayeredKeyboardController controller;

  /// Child subtree (the keyboard body).
  final Widget child;

  /// Optional default press popup builder.
  final PressPopupBuilder? pressPopupBuilder;

  @override
  State<PopupOverlayManager> createState() => PopupOverlayManagerState();
}

/// State for [PopupOverlayManager]. See [PopupOverlayController].
class PopupOverlayManagerState extends State<PopupOverlayManager> {
  OverlayEntry? _entry;

  /// Most press previews shown at once, as WMKeyboard's bubble pool
  /// holds: a hand spread on the glass should not paper the keyboard
  /// in bubbles. The oldest press gives up its preview first.
  static const int _maxPressPopups = 4;

  // Press previews are per pressed key, as in AOSP's preview pool
  // and WMKeyboard's bubble pool: two thumbs down at once preview
  // both keys, and each hides on its own release. The alternates
  // popup below stays single-owner — sliding to choose an
  // alternate targets one key at a time. Keyed by identity, so two
  // keys with equal bindings never share a preview.
  final Map<KeyBinding, PopupOverlayData> _pressByOwner =
      LinkedHashMap<KeyBinding, PopupOverlayData>(
        equals: identical,
        hashCode: identityHashCode,
      );
  PopupOverlayData? _alternateData;
  KeyBinding? _alternateOwner;
  bool _isDimActive = false;

  @override
  void dispose() {
    _removeEntry();
    if (_isDimActive) {
      _isDimActive = false;
      _deferDimRelease(widget.controller);
    }
    super.dispose();
  }

  /// Shows a press popup owned by [owner], beside any other press
  /// popups still up. Past [_maxPressPopups] the oldest press gives
  /// up its preview.
  void showPressPopup({
    required KeyBinding owner,
    required String label,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    PressPopupBuilder? builder,
    KeyLabelBuilder? labelBuilder,
    bool isUpperCase = false,
    bool isAlternate = false,
  }) {
    if (!mounted) return;
    if (!_pressByOwner.containsKey(owner) &&
        _pressByOwner.length >= _maxPressPopups) {
      _pressByOwner.remove(_pressByOwner.keys.first);
    }
    _pressByOwner[owner] = PopupOverlayData.press(
      label: label,
      theme: theme,
      offset: offset,
      size: size,
      scaleFactor: scaleFactor,
      builder: builder ?? widget.pressPopupBuilder,
      labelBuilder: labelBuilder,
      isUpperCase: isUpperCase,
      isAlternate: isAlternate,
    );
    _syncEntry();
  }

  /// Hides [owner]'s press popup, leaving any others up.
  void hidePressPopup({required KeyBinding owner}) {
    if (_pressByOwner.remove(owner) == null) return;
    _syncEntry();
  }

  /// Shows an alternate popup owned by [owner].
  void showAlternatePopup({
    required KeyBinding owner,
    required List<KeyAlternate> alternates,
    required int highlightedIndex,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    required bool isUpperCase,
    int pivotIndex = 0,
    ValueChanged<int>? onAlternateSelected,
    bool showDismissBarrier = false,
    bool enableFocusNavigation = false,
    AlternatePopupOrientation orientation =
        AlternatePopupOrientation.horizontal,
  }) {
    if (!mounted) return;
    final needsDim = alternates.length >= 2;
    if (!_isDimActive && needsDim) {
      _isDimActive = true;
      try {
        KeyboardRuntime.of(widget.controller).incrementDimmedPopupCount();
      } catch (_) {
        _isDimActive = false;
      }
    } else if (_isDimActive && !needsDim) {
      _isDimActive = false;
      try {
        KeyboardRuntime.of(widget.controller).decrementDimmedPopupCount();
      } catch (_) {}
    }
    _alternateData = PopupOverlayData.alternate(
      alternates: alternates,
      highlightedIndex: highlightedIndex,
      theme: theme,
      offset: offset,
      size: size,
      scaleFactor: scaleFactor,
      isUpperCase: isUpperCase,
      pivotIndex: pivotIndex,
      onAlternateSelected: onAlternateSelected,
      showDismissBarrier: showDismissBarrier,
      enableFocusNavigation: enableFocusNavigation,
      orientation: orientation,
    );
    _alternateOwner = owner;
    _syncEntry();
  }

  void _deferDimRelease(LayeredKeyboardController controller) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      KeyboardRuntime.of(controller).decrementDimmedPopupCount();
    });
  }

  /// Dismisses every popup and releases dim against [dimController].
  void dismissAll({LayeredKeyboardController? dimController}) {
    if (!mounted) return;
    _pressByOwner.clear();
    _alternateData = null;
    _alternateOwner = null;
    final releaseDim = _isDimActive;
    _isDimActive = false;
    _removeEntry();
    if (releaseDim) {
      _deferDimRelease(dimController ?? widget.controller);
    }
  }

  /// Whether an alternate popup owned by [owner] is currently shown.
  bool hasAlternatePopup({required KeyBinding owner}) =>
      _alternateData != null && identical(_alternateOwner, owner);

  @override
  void didUpdateWidget(covariant PopupOverlayManager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    final releaseDim = _isDimActive;
    _isDimActive = false;
    _pressByOwner.clear();
    _alternateData = null;
    _alternateOwner = null;
    _removeEntry();
    if (releaseDim) {
      _deferDimRelease(oldWidget.controller);
    }
  }

  /// Updates the highlighted index only if [owner] currently owns it.
  void updateAlternateHighlight({
    required KeyBinding owner,
    required int highlightedIndex,
  }) {
    if (!identical(_alternateOwner, owner) || _alternateData == null) return;
    if (_alternateData!.highlightedIndex == highlightedIndex) return;
    _alternateData = _alternateData!.copyWithHighlightedIndex(highlightedIndex);
    _entry?.markNeedsBuild();
  }

  /// Hides the alternate popup only if [owner] currently owns it.
  void hideAlternatePopup({required KeyBinding owner}) {
    if (!identical(_alternateOwner, owner)) return;
    _alternateData = null;
    _alternateOwner = null;
    if (_isDimActive) {
      _isDimActive = false;
      _deferDimRelease(widget.controller);
    }
    _syncEntry();
  }

  void _syncEntry() {
    if (!mounted) return;
    final hasContent = _alternateData != null || _pressByOwner.isNotEmpty;
    if (!hasContent) {
      _removeEntry();
      return;
    }
    if (_entry == null) {
      final overlay = Overlay.maybeOf(context);
      if (overlay == null) return;
      // The popup is in the app's overlay, so it takes the keyboard's scope and
      // text style along: a label is built there as on its key.
      final themes = InheritedTheme.capture(from: context, to: overlay.context);
      try {
        _entry = OverlayEntry(
          builder: (_) => themes.wrap(Builder(builder: _buildOverlay)),
        );
        overlay.insert(_entry!);
      } catch (_) {
        _entry?.dispose();
        _entry = null;
      }
    } else {
      try {
        _entry!.markNeedsBuild();
      } catch (_) {}
    }
  }

  void _removeEntry() {
    final entry = _entry;
    _entry = null;
    if (entry != null) {
      try {
        entry.remove();
      } catch (_) {}
      entry.dispose();
    }
  }

  Widget _buildOverlay(BuildContext context) {
    final alternate = _alternateData;
    if (alternate != null) {
      final owner = _alternateOwner;
      // A callback held past a controller swap must not reach the new one.
      final controller = widget.controller;
      void selectDefault(int index) {
        final options = alternate.alternates;
        if (owner == null || index < 0 || index >= options.length) return;
        KeyboardRuntime.of(
          controller,
        ).tapBinding(owner, alternate: options[index]);
        hideAlternatePopup(owner: owner);
      }

      final popup = AlternatePopup(
        alternates: alternate.alternates,
        highlightedIndex: alternate.highlightedIndex,
        theme: alternate.theme,
        keyGlobalOffset: alternate.offset,
        keySize: alternate.size,
        pivotIndex: alternate.pivotIndex,
        scaleFactor: alternate.scaleFactor,
        isUpperCase: alternate.isUpperCase,
        enableFocusNavigation: alternate.enableFocusNavigation,
        onAlternateSelected: alternate.onAlternateSelected ?? selectDefault,
        orientation: alternate.orientation,
        iconResolver: widget.iconResolver,
      );
      final highlight =
          owner != null &&
              alternate.theme.popup?.shouldHighlightSourceKey == true
          ? _buildSourceHighlight(context, owner, alternate)
          : null;

      void dismiss() {
        final currentOwner = _alternateOwner;
        if (currentOwner != null) {
          hideAlternatePopup(owner: currentOwner);
        }
      }

      return TextFieldTapRegion(
        groupId: widget.tapRegionGroupId ?? EditableText,
        // The popup positions itself, so it needs a Stack directly above it.
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (alternate.showDismissBarrier)
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label:
                      (LayeredKeyboardScope.maybeOf(context)?.strings ??
                              KeyboardStrings.english)
                          .dismissAlternates,
                  onTap: dismiss,
                  child: GestureDetector(
                    key: const Key('alternate-dismiss'),
                    behavior: HitTestBehavior.opaque,
                    onTap: dismiss,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ?highlight,
            popup,
          ],
        ),
      );
    }
    if (_pressByOwner.isNotEmpty) {
      // A preview never takes touches from the keys it covers. The
      // stack lets a builder return a Positioned, and holds one
      // preview per pressed key.
      return IgnorePointer(
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            for (final entry in _pressByOwner.entries)
              _buildPressPopup(context, entry.key, entry.value),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// One press preview: the host's builder when there is one, else
  /// the standard bubble. Keyed by its pressed key, so previews keep
  /// their identity as others come and go.
  Widget _buildPressPopup(
    BuildContext context,
    KeyBinding owner,
    PopupOverlayData press,
  ) {
    final builder = press.builder;
    if (builder != null) {
      return KeyedSubtree(
        key: ObjectKey(owner),
        child: KeyedSubtree(
          key: LayeredKeyboardWidgetKeys.pressPopup,
          child: builder(
            context,
            PressPopupDetails(
              label: press.label,
              theme: press.theme,
              keyRect: press.offset & press.size,
              scaleFactor: press.scaleFactor,
              isUpperCase: press.isUpperCase,
            ),
          ),
        ),
      );
    }
    return KeyPopup(
      key: ObjectKey(owner),
      label: press.label,
      theme: press.theme,
      keyGlobalOffset: press.offset,
      keySize: press.size,
      scaleFactor: press.scaleFactor,
      labelBuilder: press.labelBuilder,
      isAlternate: press.isAlternate,
      isUpperCase: press.isUpperCase,
    );
  }

  /// The pressed key drawn again above any dimming, so the popup stays tied to
  /// it.
  Widget _buildSourceHighlight(
    BuildContext context,
    KeyBinding owner,
    PopupOverlayData data,
  ) {
    final theme = data.theme;
    final origin = data.offset - resolvePopupHost(context).origin;
    final builder = owner.labelBuilder;
    final Widget label;
    if (builder != null) {
      label = CustomKeyLabel(
        builder: builder,
        info: KeyLabelInfo(
          color: theme.textColor,
          scaleFactor: data.scaleFactor,
          isUpperCase: data.isUpperCase,
          surface: KeyLabelSurface.sourceHighlight,
        ),
      );
    } else if (owner.icon != null) {
      label = Icon(
        widget.iconResolver?.call(owner.icon!) ?? owner.icon!,
        color: theme.iconColor ?? theme.textColor,
        size: 20 * data.scaleFactor,
      );
    } else {
      label = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          owner.resolveLabel(
            isShifted: widget.controller.isShifted,
            isShiftAutomatic: widget.controller.isShiftAutomatic,
            isCapsLocked: widget.controller.isCapsLockShown,
          ),
        ),
      );
    }
    return Positioned(
      left: origin.dx,
      top: origin.dy,
      width: data.size.width,
      height: data.size.height,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: DefaultTextStyle(
            style: withAmbientFont(
              context,
              (theme.keyTextStyle ??
                      TextStyle(
                        fontSize: 20 * data.scaleFactor,
                        fontFamily: theme.popup?.textStyle?.fontFamily,
                        fontFamilyFallback:
                            theme.popup?.textStyle?.fontFamilyFallback,
                      ))
                  .copyWith(
                    color: theme.textColor,
                    decoration: TextDecoration.none,
                  ),
            ),
            child: DecoratedBox(
              key: LayeredKeyboardWidgetKeys.sourceKeyHighlight,
              decoration: BoxDecoration(
                color: theme.actionKeyColor ?? theme.keyColor,
                borderRadius: theme.keyBorderRadius,
                border: Border.all(
                  color:
                      theme.focus?.border?.color ??
                      theme.actionKeyActiveColor ??
                      theme.textColor,
                  width: 2,
                ),
              ),
              child: Center(child: label),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupOverlayController(managerState: this, child: widget.child);
  }
}

/// Hosts [LayeredKeyboardKey]s that you lay out yourself.
///
/// It gives the keys below it what `LayeredKeyboard` would: the
/// [LayeredKeyboardScope] and the preview and alternates popups. An [Overlay]
/// must be above, as `MaterialApp` and `WidgetsApp` provide.
///
/// Nothing dims while alternates are open.
///
/// ```dart
/// LayeredKeyboardOverlay(
///   controller: controller,
///   theme: KeyboardTheme.materialLight,
///   child: SizedBox(
///     height: 52,
///     child: Row(
///       children: [
///         Expanded(
///           child: LayeredKeyboardKey(binding: KeyBinding.character('x')),
///         ),
///       ],
///     ),
///   ),
/// )
/// ```
final class LayeredKeyboardOverlay extends StatelessWidget {
  /// Creates a host for the keys in [child].
  const LayeredKeyboardOverlay({
    super.key,
    required this.controller,
    this.theme,
    this.strings,
    this.iconResolver,
    required this.child,
    this.scaleFactor = 1,
    this.feedback,
    this.behavior = const KeyboardBehavior(),
    this.pressPopupBuilder,
    this.semanticLabelBuilder,
    this.tapRegionGroupId,
    this.interaction = KeyboardInteraction.typing,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
  });

  /// The controller of the hosted keys.
  final LayeredKeyboardController controller;

  /// How the keys look. Null picks [KeyboardTheme.forPlatform], as on
  /// `LayeredKeyboard`.
  final KeyboardTheme? theme;

  /// The keyboard's own words in the language the keys show. Null takes
  /// the surrounding input's strings, else English, as on
  /// `LayeredKeyboard`.
  final KeyboardStrings? strings;

  /// Maps each key icon to the selected icon pack's glyph, or null
  /// to draw the icon its keymap chose.
  final KeyboardIconResolver? iconResolver;

  /// The keys.
  final Widget child;

  /// How much to scale the keys' text, icons and spacing.
  final double scaleFactor;

  /// What responds to touches. Null takes the surrounding input's
  /// feedback, else the haptic default, as on `LayeredKeyboard`.
  final KeyboardFeedback? feedback;

  /// What the hosted keys do: press previews, hints, captions,
  /// alternates, focus and long-press timing.
  ///
  /// A null [KeyboardBehavior.showPressPopups] shows previews. The
  /// fields that only the key area of `LayeredKeyboard` uses
  /// ([KeyboardBehavior.isDimmedOnAlternatePopup],
  /// [KeyboardBehavior.enableSpacebarTrackpad] and
  /// [KeyboardBehavior.shapeHitPolicy]) do nothing here.
  final KeyboardBehavior behavior;

  /// Replaces the default press preview.
  final PressPopupBuilder? pressPopupBuilder;

  /// Replaces the spoken label of each key.
  final KeySemanticLabelBuilder? semanticLabelBuilder;

  /// The [TapRegion] group of the popups; null joins that of text fields.
  final Object? tapRegionGroupId;

  /// How the hosted keys respond to touches: typing, selecting or
  /// display, as on `LayeredKeyboard`.
  ///
  /// A hand-laid key selects through its binding and bounds; pass
  /// `LayeredKeyboardKey(slotId: …)` so marks, `showPressed` and the
  /// selection name its slot. In display mode touches pass through
  /// the hosted keys to the widgets behind them.
  final KeyboardInteraction interaction;

  /// Called with a selected key in [KeyboardInteraction.select].
  final ValueChanged<KeySelection>? onKeySelected;

  /// Called with a selected key group in [KeyboardInteraction.select]
  /// when one of its members is long pressed.
  final ValueChanged<KeyGroupSelection>? onGroupSelected;

  /// The marks drawn on the hosted keys, by slot id.
  final KeyMarks? marks;

  @override
  Widget build(BuildContext context) {
    final inputScope = LayeredKeyboardInputScope.maybeOf(context);
    final resolvedTheme =
        theme ??
        KeyboardTheme.forPlatform(
          defaultTargetPlatform,
          MediaQuery.platformBrightnessOf(context),
        );
    return LayeredKeyboardScope.internal(
      controller: controller,
      theme: resolvedTheme.scaled(scaleFactor),
      strings: strings ?? inputScope?.strings ?? KeyboardStrings.english,
      iconResolver: iconResolver,
      scaleFactor: scaleFactor,
      feedback:
          feedback ?? inputScope?.feedback ?? const KeyboardHapticFeedback(),
      pressedBindings: controller.pressedBindings,
      pressedKeyIds: controller.pressedKeyIds,
      interaction: interaction,
      onKeySelected: onKeySelected,
      onGroupSelected: onGroupSelected,
      marks: marks,
      showPressPopups: behavior.showPressPopups ?? true,
      showKeyHints: behavior.showKeyHints,
      showKeyCaptions: behavior.showKeyCaptions,
      alternatePopupOrientation: behavior.alternatePopupOrientation,
      enableSpacebarTrackpad: behavior.enableSpacebarTrackpad,
      enableAlternateSlide: behavior.enableAlternateSlide,
      alternateSlideThreshold: behavior.alternateSlideThreshold,
      enableKeyPressAnimation: behavior.enableKeyPressAnimation,
      enableFocusNavigation: behavior.enableFocusNavigation,
      longPressDuration: behavior.longPressDuration,
      pressPopupBuilder: pressPopupBuilder,
      semanticLabelBuilder: semanticLabelBuilder,
      child: PopupOverlayManager(
        controller: controller,
        pressPopupBuilder: pressPopupBuilder,
        iconResolver: iconResolver,
        tapRegionGroupId: tapRegionGroupId,
        child: interaction == KeyboardInteraction.display
            ? IgnorePointer(child: child)
            : child,
      ),
    );
  }
}
