import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/keymap.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_language.dart';
import '../models/keyboard_panel.dart';
import '../models/layered_keyboard_event.dart';
import '../suggestions/suggestion.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/keyboard_options.dart';
import 'layered_keyboard_input.dart';
import 'text_target.dart';

/// Builds the keyboard that `LayeredKeyboardInput` shows for a focused field.
typedef LayeredKeyboardInputBuilder =
    Widget Function(BuildContext context, LayeredKeyboardInputDetails details);

/// Chooses the keymap for a field with [configuration].
typedef KeymapResolver = Keymap Function(TextInputConfiguration configuration);

/// Sees each key event of `LayeredKeyboardInput` before it types.
///
/// Return true to say the event is handled, so nothing is typed.
typedef LayeredKeyboardKeyHandler =
    bool Function(
      LayeredKeyboardEvent event,
      LayeredKeyboardInputDetails details,
    );

/// Builds the strip shown above the device keyboard, with which the user
/// returns to the app's keyboard by calling [switchToAppKeyboard].
typedef LayeredKeyboardSwitchBarBuilder =
    Widget Function(BuildContext context, VoidCallback switchToAppKeyboard);

/// What a [LayeredKeyboardInputBuilder] needs to show a keyboard for the
/// focused field.
@immutable
class LayeredKeyboardInputDetails {
  /// Creates the details of one focused field.
  const LayeredKeyboardInputDetails({
    required this.controller,
    required this.configuration,
    required this.hideKeyboard,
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
    this.language,
    this.languages,
    this.useSystemLanguage = false,
    this.fallbackLanguageId,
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

  /// The [LayeredKeyboardInput.language] to build the keyboard with,
  /// or null when the field's options or the system language choose.
  final KeyboardLanguage? language;

  /// The [LayeredKeyboardInput.languages] system selection picks from.
  final KeyboardLanguageRegistry? languages;

  /// Whether the keyboard follows the system locale's language.
  final bool useSystemLanguage;

  /// Language id system selection falls back to.
  final String? fallbackLanguageId;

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

  /// Shows the keyboard for the focused field, if there is one.
  void showKeyboard();

  /// Hides the keyboard and leaves the field focused. Tapping the field shows
  /// the keyboard again.
  void hideKeyboard();
}
