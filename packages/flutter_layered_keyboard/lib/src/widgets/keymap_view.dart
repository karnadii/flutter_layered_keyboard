import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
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
/// keymap's default layer when that is null. It switches when
/// [layerName] or [keymap] changes, which an editor does by
/// rebuilding it with the edited keymap. Several views of one
/// keymap, one per layer, show every layer side by side, as
/// firmware editors do; give each its own controller, or none.
///
/// [interaction] is limited to [KeyboardInteraction.select] and
/// [KeyboardInteraction.display], which an assert checks: typing
/// needs a `LayeredKeyboard`. There is no toolbar, footer,
/// suggestion strip, panel or feedback here. The default
/// [sizing] is true units, so the keyboard is drawn at its real
/// proportions and centred, never stretched.
class KeymapView extends StatefulWidget {
  /// Creates a view of [keymap].
  const KeymapView({
    super.key,
    required this.keymap,
    this.layerName,
    this.interaction = KeyboardInteraction.display,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
    this.sizing = const KeyboardSizing.units(),
    this.theme,
    this.controller,
  }) : assert(
         interaction == KeyboardInteraction.select ||
             interaction == KeyboardInteraction.display,
         'KeymapView interaction must be select or display, not typing',
       );

  /// The keymap whose layer is shown.
  final Keymap keymap;

  /// The layer shown: its name, or the keymap's default layer when
  /// null.
  final String? layerName;

  /// How the keys respond to touches.
  ///
  /// [KeyboardInteraction.select] calls [onKeySelected] for a tap
  /// on a key, empty slot or sensor, and runs nothing.
  /// [KeyboardInteraction.display], the default, ignores touches
  /// completely: keys show only what the host sets with
  /// `LayeredKeyboardController.showPressed` and with [marks].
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
  final KeyboardTheme? theme;

  /// The controller driving the keyboard, or null for one this
  /// view owns and disposes. A controller passed in stays the
  /// host's to dispose, and may drive only one mounted view.
  final LayeredKeyboardController? controller;

  @override
  State<KeymapView> createState() => _KeymapViewState();
}

class _KeymapViewState extends State<KeymapView> {
  LayeredKeyboardController? _ownController;

  LayeredKeyboardController get _controller =>
      widget.controller ??
      (_ownController ??= LayeredKeyboardController(keymap: widget.keymap));

  /// Shows the widget's keymap and layer on [controller].
  void _syncController(LayeredKeyboardController controller) {
    if (controller.keymap != widget.keymap) {
      controller.keymap = widget.keymap;
    }
    final target = widget.layerName ?? widget.keymap.defaultLayerName;
    if (widget.keymap.layer(target) != null) {
      controller.switchLayer(target);
    }
  }

  /// Syncs after the frame, when a listener of an outside
  /// controller may safely rebuild its owner.
  void _syncAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncController(_controller);
    });
  }

  @override
  void initState() {
    super.initState();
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
      _ownController?.dispose();
      _ownController = null;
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

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: _controller,
      theme: widget.theme,
      sizing: widget.sizing,
      feedback: KeyboardFeedback.none,
      interaction: widget.interaction,
      onKeySelected: widget.onKeySelected,
      onGroupSelected: widget.onGroupSelected,
      marks: widget.marks,
    );
  }
}
