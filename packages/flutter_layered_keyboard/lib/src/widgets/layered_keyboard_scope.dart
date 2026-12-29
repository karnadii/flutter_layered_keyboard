import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_alternate.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/key_binding.dart';
import '../popup/popup_types.dart';
import '../icons/keyboard_icons.dart';
import '../models/keyboard_strings.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_options.dart';

/// Builds the spoken label of a key, for example in another language.
///
/// Return null to keep [KeySemanticLabelDetails.defaultLabel].
typedef KeySemanticLabelBuilder =
    String? Function(KeySemanticLabelDetails details);

/// The key a [KeySemanticLabelBuilder] names.
@immutable
final class KeySemanticLabelDetails {
  /// Creates the details of one key.
  const KeySemanticLabelDetails({
    required this.binding,
    required this.defaultLabel,
    required this.isShifted,
    required this.isCapsLocked,
    this.slotId,
  });

  /// What the key does.
  final KeyBinding binding;

  /// The label the key has without a builder: what it types or does now,
  /// with Shift, its behavior and the field's Enter action counted in.
  final String defaultLabel;

  /// Whether Shift is on.
  final bool isShifted;

  /// Whether Caps Lock is on.
  final bool isCapsLocked;

  /// The slot of the key, or null for a key shown outside a keyboard.
  final String? slotId;
}

/// The state and settings that the keys below it share.
///
/// `LayeredKeyboard` and `LayeredKeyboardOverlay` create the scope. Custom key
/// widgets read it with [of], and so does a label builder or a press preview of
/// your own, also in a popup.
final class LayeredKeyboardScope extends InheritedTheme {
  /// Creates a scope. Use `LayeredKeyboard` or `LayeredKeyboardOverlay`
  /// instead.
  @internal
  const factory LayeredKeyboardScope.internal({
    Key? key,
    required LayeredKeyboardController controller,
    required KeyboardTheme theme,
    KeyboardStrings strings,
    KeyboardIconResolver? iconResolver,
    KeyboardFeedback feedback,
    bool showPressPopups,
    bool enableFocusNavigation,
    double scaleFactor,
    PressPopupBuilder? pressPopupBuilder,
    ValueListenable<Set<KeyBinding>>? pressedBindings,
    KeySemanticLabelBuilder? semanticLabelBuilder,
    bool enableSpacebarTrackpad,
    bool enableAlternateSlide,
    double? alternateSlideThreshold,
    bool enableKeyPressAnimation,
    Duration longPressDuration,
    TextInputAction? textInputAction,
    String? textInputActionLabel,
    String? spacebarLabel,
    bool showKeyHints,
    bool showKeyCaptions,
    AlternatePopupOrientation alternatePopupOrientation,
    KeyboardInteraction interaction,
    ValueChanged<KeySelection>? onKeySelected,
    ValueChanged<KeyGroupSelection>? onGroupSelected,
    KeyMarks? marks,
    ValueListenable<Set<String>>? pressedKeyIds,
    required Widget child,
  }) = LayeredKeyboardScope._;

  const LayeredKeyboardScope._({
    super.key,
    required this.controller,
    required this.theme,
    this.strings = KeyboardStrings.english,
    this.iconResolver,
    this.feedback = const KeyboardHapticFeedback(),
    this.showPressPopups = true,
    this.enableFocusNavigation = false,
    this.scaleFactor = 1,
    this.pressPopupBuilder,
    this.pressedBindings,
    this.semanticLabelBuilder,
    this.enableSpacebarTrackpad = true,
    this.enableAlternateSlide = true,
    this.alternateSlideThreshold,
    this.enableKeyPressAnimation = true,
    this.longPressDuration = KeyboardBehavior.defaultLongPressDuration,
    this.textInputAction,
    this.textInputActionLabel,
    this.spacebarLabel,
    this.showKeyHints = true,
    this.showKeyCaptions = true,
    this.alternatePopupOrientation = AlternatePopupOrientation.horizontal,
    this.interaction = KeyboardInteraction.typing,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
    this.pressedKeyIds,
    required super.child,
  });

  /// The controller holding layers, Shift and modifiers.
  final LayeredKeyboardController controller;

  /// The theme, with spacing already scaled by [scaleFactor].
  final KeyboardTheme theme;

  /// The keyboard's own words, in the language this keyboard shows.
  final KeyboardStrings strings;

  /// Maps each key icon to the selected icon pack's glyph, or null
  /// to draw the icon its keymap chose.
  final KeyboardIconResolver? iconResolver;

  /// What responds to touches.
  final KeyboardFeedback feedback;

  /// Whether a preview appears above a pressed character key.
  final bool showPressPopups;

  /// Whether keys can take focus, for remotes and D-pads.
  final bool enableFocusNavigation;

  /// How much the keyboard is scaled for its width.
  final double scaleFactor;

  /// Replaces the default press preview.
  final PressPopupBuilder? pressPopupBuilder;

  /// The keys that are down, so each key can rebuild on its own.
  ///
  /// Null leaves every key to track its own presses.
  @internal
  final ValueListenable<Set<KeyBinding>>? pressedBindings;

  /// Replaces the spoken label of each key.
  final KeySemanticLabelBuilder? semanticLabelBuilder;

  /// Whether sliding along the spacebar moves the cursor.
  final bool enableSpacebarTrackpad;

  /// Whether sliding down on a key with alternates types its first alternate.
  final bool enableAlternateSlide;

  /// How far a finger must slide down, before scaling, before the
  /// default alternate is shown. Null uses the built-in distance.
  final double? alternateSlideThreshold;

  /// Whether a pressed key shrinks slightly.
  final bool enableKeyPressAnimation;

  /// How long a key must be held to count as a long press.
  final Duration longPressDuration;

  /// The text field action shown on Enter keys.
  final TextInputAction? textInputAction;

  /// A custom label for the Enter key, which wins over [textInputAction].
  final String? textInputActionLabel;

  /// Text shown on a spacebar that has no label.
  final String? spacebarLabel;

  /// Whether keys show their corner hints.
  final bool showKeyHints;

  /// Whether keys show the legends the keyboard generates below their labels.
  final bool showKeyCaptions;

  /// How alternates popups arrange their options by default.
  ///
  /// A [KeyBinding.alternatePopupOrientation] overrides it per key.
  final AlternatePopupOrientation alternatePopupOrientation;

  /// How the keys respond to touches: typing, selecting or display.
  @internal
  final KeyboardInteraction interaction;

  /// Called with a selected slot in [KeyboardInteraction.select].
  @internal
  final ValueChanged<KeySelection>? onKeySelected;

  /// Called with a selected key group in [KeyboardInteraction.select]
  /// when one of its members is long pressed, or null when a long press
  /// selects the member instead.
  @internal
  final ValueChanged<KeyGroupSelection>? onGroupSelected;

  /// The marks drawn on the keys and sensors, or null for none.
  @internal
  final KeyMarks? marks;

  /// The ids of the slots that look pressed, so a key can rebuild on
  /// its own when [LayeredKeyboardController.showPressed] or
  /// `pressKey` changes how it looks.
  @internal
  final ValueListenable<Set<String>>? pressedKeyIds;

  /// Maps [icon] through [iconResolver], or returns it unchanged
  /// when no resolver is selected.
  ///
  /// Built-in chrome (bar buttons, panel icons) draws through this,
  /// as keys do, so one selected pack covers the whole keyboard.
  IconData resolveIcon(IconData icon) => iconResolver?.call(icon) ?? icon;

  /// The scope above [context]. There must be one.
  static LayeredKeyboardScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'No LayeredKeyboardScope found in the widget tree');
    return scope!;
  }

  /// The scope above [context], or null.
  static LayeredKeyboardScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LayeredKeyboardScope>();

  @override
  Widget wrap(BuildContext context, Widget child) => LayeredKeyboardScope._(
    controller: controller,
    theme: theme,
    strings: strings,
    iconResolver: iconResolver,
    feedback: feedback,
    showPressPopups: showPressPopups,
    enableFocusNavigation: enableFocusNavigation,
    scaleFactor: scaleFactor,
    pressPopupBuilder: pressPopupBuilder,
    pressedBindings: pressedBindings,
    semanticLabelBuilder: semanticLabelBuilder,
    enableSpacebarTrackpad: enableSpacebarTrackpad,
    enableAlternateSlide: enableAlternateSlide,
    alternateSlideThreshold: alternateSlideThreshold,
    enableKeyPressAnimation: enableKeyPressAnimation,
    longPressDuration: longPressDuration,
    textInputAction: textInputAction,
    textInputActionLabel: textInputActionLabel,
    spacebarLabel: spacebarLabel,
    showKeyHints: showKeyHints,
    showKeyCaptions: showKeyCaptions,
    alternatePopupOrientation: alternatePopupOrientation,
    interaction: interaction,
    onKeySelected: onKeySelected,
    onGroupSelected: onGroupSelected,
    marks: marks,
    pressedKeyIds: pressedKeyIds,
    child: child,
  );

  @override
  bool updateShouldNotify(LayeredKeyboardScope oldWidget) =>
      controller != oldWidget.controller ||
      theme != oldWidget.theme ||
      strings != oldWidget.strings ||
      iconResolver != oldWidget.iconResolver ||
      feedback != oldWidget.feedback ||
      showPressPopups != oldWidget.showPressPopups ||
      enableFocusNavigation != oldWidget.enableFocusNavigation ||
      scaleFactor != oldWidget.scaleFactor ||
      pressPopupBuilder != oldWidget.pressPopupBuilder ||
      pressedBindings != oldWidget.pressedBindings ||
      semanticLabelBuilder != oldWidget.semanticLabelBuilder ||
      enableSpacebarTrackpad != oldWidget.enableSpacebarTrackpad ||
      enableAlternateSlide != oldWidget.enableAlternateSlide ||
      alternateSlideThreshold != oldWidget.alternateSlideThreshold ||
      enableKeyPressAnimation != oldWidget.enableKeyPressAnimation ||
      longPressDuration != oldWidget.longPressDuration ||
      textInputAction != oldWidget.textInputAction ||
      textInputActionLabel != oldWidget.textInputActionLabel ||
      spacebarLabel != oldWidget.spacebarLabel ||
      showKeyHints != oldWidget.showKeyHints ||
      showKeyCaptions != oldWidget.showKeyCaptions ||
      alternatePopupOrientation != oldWidget.alternatePopupOrientation ||
      interaction != oldWidget.interaction ||
      onKeySelected != oldWidget.onKeySelected ||
      onGroupSelected != oldWidget.onGroupSelected ||
      marks != oldWidget.marks ||
      pressedKeyIds != oldWidget.pressedKeyIds;
}
