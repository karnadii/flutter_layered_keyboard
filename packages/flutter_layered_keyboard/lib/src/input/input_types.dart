import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../keymaps/keymap_request.dart';
import '../models/keymap.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_language.dart';
import '../models/keyboard_panel.dart';
import '../models/keyboard_strings.dart';
import '../models/layered_keyboard_event.dart';
import '../suggestions/suggestion.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/keyboard_options.dart';
import 'layered_keyboard_input.dart';
import 'text_target.dart';

/// Builds the keyboard that `LayeredKeyboardInput` shows for a focused field.
typedef LayeredKeyboardInputBuilder =
    Widget Function(BuildContext context, LayeredKeyboardInputDetails details);

/// Chooses the keymap for the field [request] describes.
typedef KeymapResolver = Keymap Function(KeymapRequest request);

/// Sees each key event of `LayeredKeyboardInput` before it types.
///
/// Return true to say the event is handled, so nothing is typed.
typedef LayeredKeyboardKeyHandler =
    bool Function(
      LayeredKeyboardEvent event,
      LayeredKeyboardInputDetails details,
    );

/// Builds the strip shown above the device keyboard, with which the user
/// returns to the app's keyboard.
typedef LayeredKeyboardSwitchBarBuilder =
    Widget Function(
      BuildContext context,
      LayeredKeyboardSwitchBarDetails details,
    );

/// What a [LayeredKeyboardSwitchBarBuilder] needs to build its strip.
@immutable
final class LayeredKeyboardSwitchBarDetails {
  /// Creates the details of one strip.
  const LayeredKeyboardSwitchBarDetails({
    required this.switchToAppKeyboard,
    required this.strings,
  });

  /// Asks the app to use its own keyboard again.
  final VoidCallback switchToAppKeyboard;

  /// The keyboard's own words, in the language it would show them in.
  final KeyboardStrings strings;
}

/// What a [LayeredKeyboardInputBuilder] needs to show a keyboard for the
/// focused field.
@immutable
final class LayeredKeyboardInputDetails {
  /// Creates the details of one focused field.
  const LayeredKeyboardInputDetails({
    required this.controller,
    required this.configuration,
    required this.hideKeyboard,
    required this.language,
    required this.strings,
    this.options,
    this.switchToSystemKeyboard,
    this.feedback = const KeyboardHapticFeedback(),
    this.textTarget,
    this.suggestionProvider,
    this.theme,
    this.toolbar,
    this.footer,
    this.panels = const {},
    this.sizing,
    this.behavior,
    this.languages,
    this.interaction = KeyboardInteraction.typing,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
  });

  /// The controller the keyboard must be built with.
  final LayeredKeyboardController controller;

  /// The input type, action, capitalization and so on of the field.
  final TextInputConfiguration configuration;

  /// The nearest [LayeredKeyboardInputOptions] around the field, if any.
  final LayeredKeyboardInputOptions? options;

  /// Hides the keyboard, as the dismiss key does.
  final VoidCallback hideKeyboard;

  /// Asks the app to use the device keyboard instead.
  ///
  /// Null when [LayeredKeyboardInput.onEnabledChanged] is null.
  final VoidCallback? switchToSystemKeyboard;

  /// The [LayeredKeyboardInput.feedback] to build the keyboard with.
  ///
  /// Its events say through [KeyboardFeedbackEvent.isObscured] whether the
  /// field hides its text.
  final KeyboardFeedback feedback;

  /// The focused field's target, for a keyboard that suggests or composes.
  ///
  /// It is the current value of [LayeredKeyboardInputHandle.textTarget].
  final TextTarget? textTarget;

  /// The [LayeredKeyboardInput.suggestionProvider] to build the keyboard with.
  final SuggestionProvider? suggestionProvider;

  /// The [LayeredKeyboardInput.theme] to build the keyboard with, or
  /// null for the platform theme.
  final KeyboardTheme? theme;

  /// The [LayeredKeyboardInput.toolbar] to build the keyboard with, or
  /// null for the default builder's toolbar.
  final Widget? toolbar;

  /// The [LayeredKeyboardInput.footer] to build the keyboard with, or
  /// null for the platform footer.
  final Widget? footer;

  /// The [LayeredKeyboardInput.panels] to build the keyboard with.
  final Map<String, KeyboardPanel> panels;

  /// The [LayeredKeyboardInput.sizing] to build the keyboard with, or
  /// null for the defaults.
  final KeyboardSizing? sizing;

  /// The [LayeredKeyboardInput.behavior] to build the keyboard with,
  /// or null for the defaults.
  final KeyboardBehavior? behavior;

  /// The effective typing language: the field's options' language, else
  /// the [LayeredKeyboardInput.language], else the device locale's match in
  /// [languages], else [KeyboardLanguage.usEnglish].
  final KeyboardLanguage language;

  /// The keyboard's own words: the field's explicit strings, else the app
  /// locale's language, else [language]'s, else English.
  final KeyboardStrings strings;

  /// The [LayeredKeyboardInput.languages] the typing language and the
  /// keyboard's words are chosen from.
  final KeyboardLanguageRegistry? languages;

  /// How the keyboard's keys respond to touches.
  final KeyboardInteraction interaction;

  /// Called with a selected slot in [KeyboardInteraction.select].
  final ValueChanged<KeySelection>? onKeySelected;

  /// Called with a selected key group in [KeyboardInteraction.select]
  /// when one of its members is long pressed.
  final ValueChanged<KeyGroupSelection>? onGroupSelected;

  /// The marks drawn on the keyboard's keys and sensors.
  final KeyMarks? marks;
}

/// Controls the nearest [LayeredKeyboardInput].
///
/// The verbs are fixed per surface: panels open and close
/// (`LayeredKeyboardController.panels`), the keyboard shows and hides
/// here, and suggestions are dismissed.
///
/// The keyboard implements this. A minor release may add members, so don't
/// implement it yourself.
abstract interface class LayeredKeyboardInputHandle {
  /// The controller that drives the keyboard.
  LayeredKeyboardController get controller;

  /// Whether the keyboard is shown or sliding in.
  ValueListenable<bool> get isVisible;

  /// The height of the keyboard on screen, which follows its animation.
  ValueListenable<double> get height;

  /// The focused field as a [ValueListenable] of [TextTarget]s.
  ///
  /// The value is null while no field is attached, and changes when a field is
  /// focused, detached or loses the app keyboard. Edits go through the field's
  /// [TextInputClient], so its formatters and callbacks run. A host that builds
  /// suggestions or a composer can use it without owning the field.
  ValueListenable<TextTarget?> get textTarget;

  /// The effective typing language, following the field's options, the
  /// input's [LayeredKeyboardInput.language], the device locales and the
  /// English fallback.
  ///
  /// It changes when any of those change, so a picker can show the language
  /// the keyboard is actually typing in without resolving it again.
  ValueListenable<KeyboardLanguage> get language;

  /// Shows the keyboard for the focused field, if there is one.
  void showKeyboard();

  /// Hides the keyboard and leaves the field focused. Tapping the field shows
  /// the keyboard again.
  void hideKeyboard();
}
