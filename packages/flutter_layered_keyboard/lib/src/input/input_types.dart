import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/keyboard_keymap.dart';
import '../models/layered_keyboard_event.dart';
import '../suggestions/suggestion.dart';
import 'layered_keyboard_input.dart';
import 'text_target.dart';

/// Builds the keyboard that `LayeredKeyboardInput` shows for a focused field.
typedef LayeredKeyboardInputBuilder =
    Widget Function(BuildContext context, LayeredKeyboardInputDetails details);

/// Chooses the keymap for a field with [configuration].
typedef LayeredKeyboardKeymapResolver =
    KeyboardKeymap Function(TextInputConfiguration configuration);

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
    required this.hide,
    this.options,
    this.switchToSystemKeyboard,
    this.feedback = const KeyboardHapticFeedback(),
    this.textTarget,
    this.suggestionProvider,
  });

  /// The controller the keyboard must be built with.
  final LayeredKeyboardController controller;

  /// The input type, action, capitalization and so on of the field.
  final TextInputConfiguration configuration;

  /// The nearest [LayeredKeyboardInputOptions] around the field, if any.
  final LayeredKeyboardInputOptions? options;

  /// Hides the keyboard, as the dismiss key does.
  final VoidCallback hide;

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
}

/// Controls the nearest [LayeredKeyboardInput].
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
  void show();

  /// Hides the keyboard and leaves the field focused. Tapping the field shows
  /// the keyboard again.
  void hide();
}
