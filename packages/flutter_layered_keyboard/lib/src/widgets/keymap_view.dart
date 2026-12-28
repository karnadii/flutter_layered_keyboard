import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_strings.dart';
import '../models/keymap.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_options.dart';
import 'layered_keyboard.dart';

/// One layer of a [Keymap], shown without the host managing a
/// controller: the main widget of a keyboard tester or a keymap
/// editor.
///
/// ```dart
/// KeymapView(keymap: myKeymap, layerName: 'lower')
/// ```
///
/// The view owns a [LayeredKeyboardController] unless the host
/// passes one as [controller], and shows [layerName], or the
/// keymap's default layer when that is null; an explicit
/// [layerName] the keymap does not have throws an [ArgumentError]
/// when the view mounts or updates, instead of leaving the
/// controller on its previous layer. It switches when [layerName]
/// or [keymap] changes, which an editor does by rebuilding it with
/// the edited keymap. Several views of one keymap, one per layer,
/// show every layer side by side, as firmware editors do; give each
/// its own controller, or none.
///
/// With a controller passed in, the view replaces its keymap and
/// switches its layer after the frame, in a post-frame callback, so
/// a listener of that controller may safely rebuild its owner.
///
/// [interaction] is limited to [KeyboardInteraction.select] and
/// [KeyboardInteraction.display]: passing
/// [KeyboardInteraction.typing] throws an [ArgumentError] from the
/// constructor, in release builds too, because typing needs a
/// `LayeredKeyboard`. There is no toolbar, footer, suggestion
/// strip, panel or feedback here. The default [sizing] is true
/// units, so the keyboard is drawn at its real proportions and
/// centred, never stretched.
final class KeymapView extends StatefulWidget {
  /// Creates a view of [keymap].
  ///
  /// Not const: the constructor throws an [ArgumentError] for
  /// [KeyboardInteraction.typing], which a const constructor (with
  /// only an assert) cannot do in release builds.
  KeymapView({
    super.key,
    required this.keymap,
    this.layerName,
    KeyboardInteraction interaction = KeyboardInteraction.display,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
    this.sizing = const KeyboardSizing.units(),
    this.theme,
    this.strings,
    this.controller,
  }) : interaction = _checkedInteraction(interaction);

  /// The interaction, checked to be select or display.
  static KeyboardInteraction _checkedInteraction(
    KeyboardInteraction interaction,
  ) {
    if (interaction == KeyboardInteraction.typing) {
      throw ArgumentError.value(
        interaction,
        'interaction',
        'KeymapView interaction must be select or display, not typing',
      );
    }
    return interaction;
  }

  /// The keymap whose layer is shown.
  final Keymap keymap;

  /// The layer shown: its name, or the keymap's default layer when
  /// null. An explicit name the keymap does not have throws an
  /// [ArgumentError] when the view mounts or its keymap or layer
  /// name changes; the default layer is used only for null.
  final String? layerName;

  /// How the keys respond to touches.
  ///
  /// [KeyboardInteraction.select] calls [onKeySelected] for a tap
  /// on a key, empty slot or sensor, and runs nothing.
  /// [KeyboardInteraction.display], the default, ignores touches
  /// completely: keys show only what the host sets with
  /// `LayeredKeyboardController.showPressed` and with [marks].
  /// [KeyboardInteraction.typing] throws an [ArgumentError].
  final KeyboardInteraction interaction;

  /// Called with a selected slot in select mode.
  final ValueChanged<KeySelection>? onKeySelected;

  /// Called with a selected key group in select mode when one of its
  /// members is long pressed.
  final ValueChanged<KeyGroupSelection>? onGroupSelected;

  /// The marks drawn on the keys and sensors, by slot id.
  final KeyMarks? marks;

  /// How big the keyboard is. True units by default.
  final KeyboardSizing sizing;

  /// How the keyboard looks. Null picks [KeyboardTheme.forPlatform].
  ///
  /// The view's board is transparent when the theme is null or gives
  /// the board a case, so the board sits on the page; otherwise it
  /// keeps the theme's background. Its case hugs the keys unless the
  /// case theme sets a `fit`.
  final KeyboardTheme? theme;

  /// The keyboard's own words, as `LayeredKeyboard.strings`. Null
  /// takes the strings of a `LayeredKeyboardInput` above, or
  /// [KeyboardStrings.english].
  final KeyboardStrings? strings;

  /// The controller driving the keyboard, or null for one this
  /// view owns and disposes. A controller passed in stays the
  /// host's to dispose, may drive only one mounted view, and has
  /// its keymap replaced and layer switched after the frame, in a
  /// post-frame callback.
  final LayeredKeyboardController? controller;

  @override
  State<KeymapView> createState() => _KeymapViewState();
}

class _KeymapViewState extends State<KeymapView> {
  LayeredKeyboardController? _ownController;
  KeyboardTheme? _pageTheme;
  KeyboardTheme? _pageThemeBase;
  bool _pageThemeFromWidget = false;

  LayeredKeyboardController get _controller =>
      widget.controller ??
      (_ownController ??= LayeredKeyboardController(keymap: widget.keymap));

  /// Throws an [ArgumentError] when an explicit [KeymapView.layerName]
  /// names no layer of [KeymapView.keymap]. The default layer is
  /// used only when no name was given.
  void _validateLayerName() {
    final layerName = widget.layerName;
    if (layerName != null && widget.keymap.layer(layerName) == null) {
      throw ArgumentError.value(
        layerName,
        'layerName',
        'Keymap "${widget.keymap.name}" has no layer "$layerName"',
      );
    }
  }

  /// Shows the widget's keymap and layer on [controller].
  void _syncController(LayeredKeyboardController controller) {
    _validateLayerName();
    if (controller.keymap != widget.keymap) {
      controller.keymap = widget.keymap;
    }
    final target = widget.layerName ?? widget.keymap.defaultLayer.name;
    controller.switchLayer(target);
  }

  /// Whether an explicit [KeymapView.layerName] names no layer.
  bool get _hasUnknownLayer {
    final layerName = widget.layerName;
    return layerName != null && widget.keymap.layer(layerName) == null;
  }

  /// Syncs after the frame, when a listener of an outside
  /// controller may safely rebuild its owner.
  void _syncAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // An unknown layer already threw from build; do not throw twice.
      if (mounted && !_hasUnknownLayer) _syncController(_controller);
    });
  }

  @override
  void initState() {
    super.initState();
    _validateLayerName();
    if (widget.controller == null) {
      // A controller made here has no listeners yet, so switching
      // it now is safe and the first frame already shows its layer.
      _syncController(_controller);
    } else {
      _syncAfterFrame();
    }
  }

  @override
  void didUpdateWidget(covariant KeymapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldOwn = _ownController;
      _ownController = null;
      if (oldOwn != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => oldOwn.dispose());
      }
      if (widget.controller == null) {
        _ownController = LayeredKeyboardController(keymap: widget.keymap);
      }
    }
    if (oldWidget.keymap != widget.keymap ||
        oldWidget.layerName != widget.layerName ||
        oldWidget.controller != widget.controller) {
      _syncAfterFrame();
    }
  }

  @override
  void dispose() {
    _ownController?.dispose();
    super.dispose();
  }

  /// [base] with the page's board, reused while [base] is the same instance.
  ///
  /// The keyboard caches its scaled theme by identity, so a new theme on
  /// every rebuild would miss that cache.
  KeyboardTheme _pageThemeFor(KeyboardTheme base) {
    final fromWidget = widget.theme != null;
    final cached = _pageTheme;
    if (cached != null &&
        identical(base, _pageThemeBase) &&
        fromWidget == _pageThemeFromWidget) {
      return cached;
    }
    // A view sits on a page: its own default is a transparent board with
    // the case hugging the keys, where a phone keyboard fills the width.
    // A theme the host passes keeps its background, unless it gives the
    // board a case: the case is then the board, and the page shows
    // around it.
    final caseTheme = base.board.caseTheme;
    final isOnPage = !fromWidget || caseTheme.decoration != null;
    const clear = Color(0x00000000);
    final theme = base.copyWith(
      board: base.board.copyWith(
        backgroundColor: isOnPage ? clear : base.board.backgroundColor,
        outerBackgroundColor: isOnPage
            ? clear
            : base.board.outerBackgroundColor,
        caseTheme: caseTheme.fit == null
            ? caseTheme.copyWith(fit: KeyboardCaseFit.keys)
            : caseTheme,
      ),
    );
    _pageThemeBase = base;
    _pageThemeFromWidget = fromWidget;
    _pageTheme = theme;
    return theme;
  }

  @override
  Widget build(BuildContext context) {
    // Updates are validated here, where the framework handles a
    // throw, rather than in didUpdateWidget above.
    _validateLayerName();
    final base =
        widget.theme ??
        KeyboardTheme.forPlatform(
          defaultTargetPlatform,
          MediaQuery.platformBrightnessOf(context),
        );
    final theme = _pageThemeFor(base);
    return LayeredKeyboard(
      controller: _controller,
      theme: theme,
      strings: widget.strings,
      sizing: widget.sizing,
      feedback: KeyboardFeedback.none,
      interaction: widget.interaction,
      onKeySelected: widget.onKeySelected,
      onGroupSelected: widget.onGroupSelected,
      marks: widget.marks,
    );
  }
}
