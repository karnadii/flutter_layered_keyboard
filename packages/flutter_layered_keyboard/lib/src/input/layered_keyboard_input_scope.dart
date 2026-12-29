import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../models/keyboard_language.dart';
import '../models/keyboard_strings.dart';
import '../suggestions/suggestion.dart';
import 'text_target.dart';

/// What `LayeredKeyboardInput` knows about the focused field, for the
/// keyboard it builds.
///
/// Internal: published by `LayeredKeyboardInput` above the keyboard it
/// builds, and read by `LayeredKeyboard` for every value its own
/// parameter leaves unset (null). A custom keyboard builder gets the
/// same values explicitly through `LayeredKeyboardInputDetails`, and
/// the keyboard falls back to this scope for whatever the builder did
/// not pass.
class LayeredKeyboardInputScope extends InheritedWidget {
  /// Creates a scope carrying the focused field's values.
  const LayeredKeyboardInputScope({
    super.key,
    required this.feedback,
    this.textInputAction,
    this.textInputActionLabel,
    this.isObscured = false,
    this.suggestionProvider,
    this.suggestionTarget,
    this.strings,
    this.language,
    this.iconResolver,
    this.bodyUnits,
    required super.child,
  });

  /// Haptics and sounds for the keyboard, with the field's obscured
  /// state on every event.
  final KeyboardFeedback feedback;

  /// The text field action to show on Enter keys, such as search or
  /// send.
  final TextInputAction? textInputAction;

  /// A label supplied by the field for its Enter key.
  final String? textInputActionLabel;

  /// Whether the field hides its text.
  final bool isObscured;

  /// Supplies word suggestions for the focused field.
  final SuggestionProvider? suggestionProvider;

  /// The focused field's target, which suggestions read and edit.
  final TextTarget? suggestionTarget;

  /// The keyboard's own words in the selected language, or null for
  /// English.
  final KeyboardStrings? strings;

  /// The language the focused field is typed in, or null when the host chose
  /// none.
  final KeyboardLanguage? language;

  /// Maps each key icon to the selected icon pack's glyph, or null to
  /// draw the icon its keymap chose.
  final KeyboardIconResolver? iconResolver;

  /// The least height of the key area, in layout units: the sizing's
  /// own `bodyUnits` when set, else the focused keymap's height.
  /// Null lets each layout keep its own height.
  final double? bodyUnits;

  /// The nearest scope above [context], or null.
  static LayeredKeyboardInputScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LayeredKeyboardInputScope>();

  @override
  bool updateShouldNotify(LayeredKeyboardInputScope oldWidget) =>
      feedback != oldWidget.feedback ||
      textInputAction != oldWidget.textInputAction ||
      textInputActionLabel != oldWidget.textInputActionLabel ||
      isObscured != oldWidget.isObscured ||
      suggestionProvider != oldWidget.suggestionProvider ||
      suggestionTarget != oldWidget.suggestionTarget ||
      strings != oldWidget.strings ||
      language != oldWidget.language ||
      iconResolver != oldWidget.iconResolver ||
      bodyUnits != oldWidget.bodyUnits;
}
