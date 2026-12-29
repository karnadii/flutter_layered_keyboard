import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../clipboard/clipboard_history.dart';
import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../composer/input_composer.dart';
import '../feedback/keyboard_feedback.dart';
import '../icons/keyboard_icons.dart';
import '../keymaps/default_keymap_resolver.dart';
import '../keymaps/keymap_request.dart';
import '../keymaps/us_en_keymap.dart';
import '../layout/key_geometry.dart';
import '../layout/layout_resolver.dart';
import '../models/key_binding.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_interaction.dart';
import '../models/keymap.dart';
import '../models/keyboard_language.dart';
import '../models/keyboard_panel.dart';
import '../models/keyboard_strings.dart';
import '../models/keyboard_output.dart';
import '../models/layered_keyboard_event.dart';
import '../suggestions/suggestion.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/keyboard_footer.dart';
import '../widgets/keyboard_options.dart';
import '../widgets/keyboard_toolbar.dart';
import '../widgets/layered_keyboard.dart';
import 'dpad_key_navigator.dart';
import 'input_client_editor.dart';
import 'input_types.dart';
import 'keyboard_back_handler.dart';
import 'keyboard_switch_bar.dart';
import 'layered_keyboard_input_scope.dart';
import 'size_observer.dart';
import 'text_input_client_target.dart';
import 'text_target.dart';
import 'web_scroll.dart';

/// Replaces the device keyboard with a [LayeredKeyboard] for every text field
/// below.
///
/// Place one around the app, in the `builder` of `MaterialApp`, `CupertinoApp`
/// or [WidgetsApp]:
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => LayeredKeyboardInput(child: child!),
///   home: const HomePage(),
/// )
/// ```
///
/// Focusing a field slides the keyboard in, and the app sees its height in
/// [MediaQueryData.viewInsets], as with the device keyboard. Text goes through
/// the field's formatters and callbacks. The system back button and Escape
/// close the keyboard first.
///
/// Flutter allows one custom text input in an app, so mount only one of these.
/// Fields can choose another keymap, or the device keyboard, with
/// [LayeredKeyboardInputOptions].
///
/// What `null` means for the shared parameters differs between
/// [LayeredKeyboard] and this widget:
///
/// - `theme`: here, null keeps the platform theme for the field's
///   appearance in the default builder; on `LayeredKeyboard`, null
///   picks [KeyboardTheme.forPlatform] for the platform brightness.
/// - `strings`: this widget has no `strings` parameter — the field's
///   options, the app locale and the typing language choose the words,
///   else English — while on
///   `LayeredKeyboard` null takes the surrounding input's strings,
///   else English.
/// - `feedback`: here it is never null (the haptic default; pass
///   [KeyboardFeedback.none] to silence it), while on
///   `LayeredKeyboard` null takes the surrounding input's feedback,
///   else the haptic default.
/// - `toolbar` and `footer`: here null keeps the default builder's
///   toolbar and the platform footer, while on `LayeredKeyboard` null
///   means none.
/// - `sizing` and `behavior`: here null uses the defaults (with the
///   focused keymap's least height, and press popups off for an
///   obscured field), while on `LayeredKeyboard` they are required
///   values with the built-in defaults already filled in.
final class LayeredKeyboardInput extends StatefulWidget {
  /// Creates an app-wide keyboard around [child].
  const LayeredKeyboardInput({
    super.key,
    required this.child,
    this.isEnabled = true,
    this.onEnabledChanged,
    this.keyboardBuilder = defaultKeyboardBuilder,
    this.resolveKeymap = standard,
    this.onKey,
    this.controller,
    this.composer,
    this.clipboardHistory,
    this.feedback = const KeyboardHapticFeedback(),
    this.suggestionProvider,
    this.theme,
    this.toolbar,
    this.footer,
    this.panels = const {},
    this.sizing,
    this.behavior,
    this.language,
    this.languages,
    this.showSwitchBar = true,
    this.switchBarBuilder,
    this.interaction = KeyboardInteraction.typing,
    this.enableDpadTyping = false,
    this.onKeySelected,
    this.onGroupSelected,
    this.marks,
  });

  /// The app.
  final Widget child;

  /// Whether fields use this keyboard. False leaves them the device keyboard.
  ///
  /// Changing it while a field is focused unfocuses and refocuses the field,
  /// so that the other keyboard can open.
  final bool isEnabled;

  /// Called when the user asks to change [isEnabled] from a keyboard.
  ///
  /// Update [isEnabled] in response. Null offers no switching.
  final ValueChanged<bool>? onEnabledChanged;

  /// Builds the keyboard for the focused field.
  ///
  /// It must use [LayeredKeyboardInputDetails.controller], and leave
  /// [LayeredKeyboard.isVisible] and [LayeredKeyboard.tapRegionGroupId] alone.
  final LayeredKeyboardInputBuilder keyboardBuilder;

  /// Chooses the keymap of a field that has none in its options.
  ///
  /// [standard] by default. A resolver that only replaces some keymaps calls
  /// it for the others.
  final KeymapResolver resolveKeymap;

  /// Sees each key event before it types.
  final LayeredKeyboardKeyHandler? onKey;

  /// A controller to use instead of an internal one.
  ///
  /// Its keymap is replaced whenever a field is focused.
  final LayeredKeyboardController? controller;

  /// How keys change text, for example with a double-space period.
  ///
  /// Without one, a plain [InputComposer] is made for this input.
  final InputComposer? composer;

  /// Where texts cut or copied with the keyboard are also kept, for a
  /// clipboard panel, unless the field is private. Without it the
  /// [composer]'s own history is used, and without either cut, copy and
  /// paste still use the system clipboard.
  final ClipboardHistory? clipboardHistory;

  /// Haptics and sounds. Use [KeyboardFeedback.none] to turn them off.
  ///
  /// A custom [keyboardBuilder] gets it as
  /// [LayeredKeyboardInputDetails.feedback].
  final KeyboardFeedback feedback;

  /// Supplies word suggestions for the focused field.
  ///
  /// The default keyboard builder shows them in the toolbar slot while a word
  /// is typed, replacing the device-keyboard button. It is passed to a custom
  /// [keyboardBuilder] as [LayeredKeyboardInputDetails.suggestionProvider],
  /// together with the field's target as
  /// [LayeredKeyboardInputDetails.textTarget].
  ///
  /// Suggestions are gated by [allowsSuggestions]: never queried, shown
  /// or learned where it says no. While the controller is private they
  /// still appear, [SuggestionQuery.isPrivate] says so, and the provider
  /// isn't told what is typed or picked.
  final SuggestionProvider? suggestionProvider;

  /// How the keyboard looks for every field. Null keeps the platform
  /// theme for the field's appearance, as the default builder did.
  ///
  /// A custom [keyboardBuilder] gets it as
  /// [LayeredKeyboardInputDetails.theme].
  final KeyboardTheme? theme;

  /// A strip above the keys, usually a `KeyboardToolbar`. Null keeps
  /// the default builder's toolbar (the device-keyboard button where
  /// switching is offered, else an empty bar holding the suggestions'
  /// place, else none).
  ///
  /// A custom [keyboardBuilder] gets it as
  /// [LayeredKeyboardInputDetails.toolbar].
  final Widget? toolbar;

  /// A strip below the keys, usually a `KeyboardFooter`. Null keeps
  /// the platform footer. Pass a widget of your own (an empty one to
  /// show none) to replace it.
  ///
  /// A custom [keyboardBuilder] gets it as
  /// [LayeredKeyboardInputDetails.footer].
  final Widget? footer;

  /// The panels that keys and toolbar items can open, by id.
  ///
  /// A custom [keyboardBuilder] gets them as
  /// [LayeredKeyboardInputDetails.panels].
  final Map<String, KeyboardPanel> panels;

  /// How big the keyboard is and how its keys scale with width. Null
  /// uses the defaults, with each field's keymap height as the least
  /// key-area height. A sizing in true units
  /// (`KeyboardSizing.units()`) is passed through as it is, and sizes
  /// the keyboard from the keymap instead.
  ///
  /// A custom [keyboardBuilder] gets it as
  /// [LayeredKeyboardInputDetails.sizing].
  final KeyboardSizing? sizing;

  /// What the keyboard does: press previews, hints, slides, focus and
  /// timing. Null uses the defaults, so an obscured field turns press
  /// popups off.
  ///
  /// A custom [keyboardBuilder] gets it as
  /// [LayeredKeyboardInputDetails.behavior].
  final KeyboardBehavior? behavior;

  /// The language ordinary fields are typed in, when the host offers
  /// more than one. A field's [LayeredKeyboardInputOptions.language] wins
  /// for its subtree, and the device's preferred locales choose when
  /// neither is set (see [languages]).
  ///
  /// It is passed to [resolveKeymap] in each field's [KeymapRequest],
  /// chooses the keyboard's words when the app locale matches nothing
  /// (`strings`), and appends its typing stages (`createInputStages`)
  /// after the composer's own.
  final KeyboardLanguage? language;

  /// The languages the typing language and the keyboard's words are
  /// chosen from: by the device's preferred locales for typing, and by
  /// the app's locale for the keyboard's words.
  final KeyboardLanguageRegistry? languages;

  /// Whether a strip above the device keyboard offers to switch back, while
  /// [isEnabled] is false and [onEnabledChanged] is set.
  ///
  /// Keyboards that take no screen space, such as hardware or floating ones,
  /// show no strip, so offer the setting elsewhere too.
  final bool showSwitchBar;

  /// Replaces the default switch strip.
  final LayeredKeyboardSwitchBarBuilder? switchBarBuilder;

  /// How the keyboard's keys respond to touches.
  ///
  /// Passed through to the keyboard the default builder makes, and
  /// to a custom [keyboardBuilder] as
  /// [LayeredKeyboardInputDetails.interaction]. Typing is the
  /// default; select and display are for editors and testers built
  /// over fields.
  final KeyboardInteraction interaction;

  /// Whether the arrow and activate keys of a physical gamepad or remote
  /// type on the keyboard instead of moving the field's cursor.
  ///
  /// Off by default, so arrow keys in a text field keep their usual meaning.
  /// When on, while the keyboard is shown, the arrow keys move a highlight
  /// across the keys, Select, Enter and the gamepad's A press the highlighted
  /// key, and the field keeps focus the whole time, so text goes through its
  /// own input connection and formatters. Left, right, up and down stay on
  /// the rows and columns of the keys.
  final bool enableDpadTyping;

  /// Called with a selected slot in [KeyboardInteraction.select].
  final ValueChanged<KeySelection>? onKeySelected;

  /// Called with a selected key group in [KeyboardInteraction.select]
  /// when one of its members is long pressed.
  final ValueChanged<KeyGroupSelection>? onGroupSelected;

  /// The marks drawn on the keyboard's keys and sensors.
  final KeyMarks? marks;

  /// The nearest input's handle.
  static LayeredKeyboardInputHandle of(BuildContext context) {
    final handle = maybeOf(context);
    assert(handle != null, 'No LayeredKeyboardInput above this context.');
    return handle!;
  }

  /// The nearest input's handle, or null.
  static LayeredKeyboardInputHandle? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InputScope>()?.state;

  static const DefaultKeymapResolver _resolver = DefaultKeymapResolver();

  /// A keyboard styled for the platform, with the field's Enter action, no
  /// press previews for passwords and the platform's [KeyboardFooter] to close
  /// it. When switching is offered, a button for the device keyboard is in the
  /// footer, or in a toolbar where the platform has no footer.
  static Widget defaultKeyboardBuilder(
    BuildContext context,
    LayeredKeyboardInputDetails details,
  ) {
    final configuration = details.configuration;
    final switchToSystem = details.switchToSystemKeyboard;
    final strings = details.strings;
    final footer =
        details.footer ??
        KeyboardFooter.forPlatform(
          defaultTargetPlatform,
          onSwitchKeyboard: switchToSystem,
          strings: strings,
        );
    final keymapUnits = details.controller.keymap.bodyUnits;
    final sizing = details.sizing ?? const KeyboardSizing.stretched();
    // A sizing in true units sizes itself from the keymap's units,
    // so the least-height fill the ordinary sizing gets is skipped.
    final effectiveSizing = switch (sizing) {
      UnitKeyboardSizing _ => sizing,
      final StretchedKeyboardSizing s =>
        s.bodyUnits != null
            ? sizing
            : s.copyWith(bodyUnits: keymapUnits > 0 ? keymapUnits : null),
      UnlistedKeyboardSizing() => throw StateError('Never made.'),
    };
    final behavior = details.behavior ?? const KeyboardBehavior();
    final effectiveBehavior = behavior.showPressPopups != null
        ? behavior
        : behavior.copyWith(showPressPopups: !configuration.obscureText);
    return LayeredKeyboard(
      controller: details.controller,
      theme:
          details.theme ??
          KeyboardTheme.forPlatform(
            defaultTargetPlatform,
            configuration.keyboardAppearance,
          ),
      strings: strings,
      iconResolver: details.options?.iconResolver,
      sizing: effectiveSizing,
      behavior: effectiveBehavior,
      interaction: details.interaction,
      onKeySelected: details.onKeySelected,
      onGroupSelected: details.onGroupSelected,
      marks: details.marks,
      textInputAction: configuration.inputAction,
      textInputActionLabel: configuration.actionLabel,
      feedback: details.feedback,
      suggestionProvider: details.suggestionProvider,
      suggestionTarget: details.textTarget,
      panels: details.panels,
      footer: footer,
      toolbar:
          details.toolbar ??
          (switchToSystem != null && footer == null
              ? KeyboardToolbar(
                  items: [
                    KeyboardToolbarItem(
                      semanticLabel: strings.useDeviceKeyboard,
                      icon: KeyboardIcons.language,
                      onPressed: switchToSystem,
                    ),
                  ],
                )
              // Holds the place of the suggestions, which come and go
              // as the user types.
              : details.suggestionProvider != null
              ? const KeyboardToolbar()
              : null),
    );
  }

  /// A built-in keymap for the field that [request] describes.
  ///
  /// `TextInputType.none` is handled by the widget, which shows no keyboard.
  /// Each slot of [_resolver] can be replaced by an app that keeps its own
  /// layouts.
  static Keymap standard(KeymapRequest request) => _resolver(request);

  static bool _isPasswordConfiguration(TextInputConfiguration configuration) {
    final hints = configuration.autofillConfiguration.autofillHints;
    return configuration.obscureText ||
        configuration.inputType.index == TextInputType.visiblePassword.index ||
        hints.contains(AutofillHints.password) ||
        hints.contains(AutofillHints.newPassword);
  }

  @override
  State<LayeredKeyboardInput> createState() => _LayeredKeyboardInputState();
}

class _LayeredKeyboardInputState extends State<LayeredKeyboardInput>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver
    implements LayeredKeyboardInputHandle {
  // The mounted inputs, to catch a second one. The last installed one owns the
  // global text input control.
  static final Set<_LayeredKeyboardInputState> _mounted = {};
  static _LayeredKeyboardInputState? _owner;

  late final _InputControl _control = _InputControl(this);
  late final AnimationController _slide = AnimationController(vsync: this)
    ..addListener(_updateHeight)
    ..addStatusListener(_onSlideStatus);
  Curve _showCurve = Curves.easeOutCubic;
  final ValueNotifier<bool> _visible = ValueNotifier<bool>(false);
  final ValueNotifier<double> _height = ValueNotifier<double>(0);
  late final InputClientEditor _editor = InputClientEditor(
    _composerFor(widget.composer),
    clipboardHistory: widget.clipboardHistory,
  );
  InputComposer? _ownedComposer;
  LayeredKeyboardController? _ownController;
  KeyboardLanguage? _composerLanguage;
  late final ValueNotifier<KeyboardLanguage> _language;
  late KeyboardLanguage _activeLanguage;
  Locale? _appLocale;

  bool _installed = false;
  TextInputClient? _client;
  // Kept after the field detaches, to draw the keyboard while it leaves.
  TextInputConfiguration? _configuration;
  TextInputClientTarget? _clientTarget;
  final ValueNotifier<TextTarget?> _textTarget = ValueNotifier<TextTarget?>(
    null,
  );
  LayeredKeyboardInputOptions? _options;
  Keymap? _fieldKeymap;
  TextEditingValue? _lastValue;
  // Password state is latched at attach so showing a password cannot swap the
  // keymap, layer or height mid-connection.
  bool _connectionPassword = false;
  bool _wanted = false;
  bool _applying = false;
  double _keyboardHeight = 0;
  double _barHeight = 0;
  // The OS keyboard's inset. Our keyboard must not appear until it is gone, or
  // it gets laid out against a viewport that is still shrunk for that keyboard.
  double _systemInset = 0;

  // D-pad typing: whether its handler is on the hardware keyboard, the slot
  // highlighted, and the slot a held activate key pressed.
  bool _dpadHandlerAttached = false;
  String? _virtualFocusSlotId;
  String? _dpadPressedSlotId;

  // The keys of the current layer, kept until the keymap or layer changes.
  Keymap? _navigationKeymap;
  String? _navigationLayerName;
  List<KeyGeometry>? _navigationKeys;

  @override
  LayeredKeyboardController get controller =>
      widget.controller ??
      (_ownController ??= LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
      ));

  @override
  ValueListenable<bool> get isVisible => _visible;

  @override
  ValueListenable<double> get height => _height;

  @override
  ValueListenable<TextTarget?> get textTarget => _textTarget;

  @override
  ValueListenable<KeyboardLanguage> get language => _language;

  /// The typing language of the attached field: its options' language,
  /// then the input's, then the device locale's match, then English.
  KeyboardLanguage _resolveLanguage() {
    final optionsLanguage = _options?.language;
    if (optionsLanguage != null) return optionsLanguage;
    final language = widget.language;
    if (language != null) return language;
    final languages = widget.languages;
    if (languages != null) {
      return languages.resolve(
        WidgetsBinding.instance.platformDispatcher.locales,
      );
    }
    return KeyboardLanguage.usEnglish;
  }

  /// Whether the host said which language is typed. Without a word from it the
  /// US English keys serve text in the app's language.
  bool get _hasChosenLanguage =>
      _options?.language != null ||
      widget.language != null ||
      widget.languages != null;

  /// Recomputes the active language; returns whether it changed.
  ///
  /// A change updates [language], finishing the outgoing language's
  /// composition before its stages are swapped.
  bool _updateLanguage() {
    final language = _resolveLanguage();
    if (language == _activeLanguage) return false;
    _activeLanguage = language;
    _language.value = language;
    _syncComposerLanguageStages();
    return true;
  }

  /// Follows a locale, options or widget change: the language, its stages
  /// and the field's keymap.
  void _syncLanguage() {
    final changed = _updateLanguage();
    if (changed) setState(() {});
    if (_client == null) return;
    // A changed resolver leaves the language alone but still wants its
    // keymap applied.
    _applyKeymap(newField: false);
  }

  /// The keyboard's own words: the field's explicit strings, else the app
  /// locale's language, else the typing language's, else English.
  KeyboardStrings _resolveStrings() {
    final explicit = _options?.strings;
    if (explicit != null) return explicit;
    final appLocale = _appLocale;
    final fromAppLocale = appLocale == null
        ? null
        : widget.languages?.match([appLocale])?.strings;
    return fromAppLocale ?? _activeLanguage.strings ?? KeyboardStrings.english;
  }

  InputComposer _composerFor(InputComposer? composer) =>
      composer ?? (_ownedComposer ??= InputComposer());

  /// Appends the active language's typing stages after the composer's own,
  /// replacing the ones the previous language brought.
  ///
  /// The outgoing stages finish their composition on the current target
  /// before they are swapped.
  void _syncComposerLanguageStages() {
    final language = _activeLanguage;
    if (language == _composerLanguage) return;
    _composerLanguage = language;
    _editor.composer.replaceLanguageStages(
      language.createInputStages(),
      target: _textTarget.value,
    );
  }

  @override
  void initState() {
    super.initState();
    _mounted.add(this);
    _activeLanguage = _resolveLanguage();
    _language = ValueNotifier<KeyboardLanguage>(_activeLanguage);
    WidgetsBinding.instance.addObserver(this);
    assert(() {
      // A replaced input is still mounted until the end of the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        assert(
          _mounted.length <= 1,
          'Only one LayeredKeyboardInput can be mounted, because Flutter has '
          'one text input control.',
        );
      });
      return true;
    }());
    controller.addKeyEventListener(_onKeyEvent);
    FocusManager.instance
      ..addListener(_onFocusChanged)
      ..addEarlyKeyEventHandler(_onEarlyKeyEvent);
    _syncControl();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _appLocale = Localizations.maybeLocaleOf(context);
    _syncDuration();
    _updateSystemInset(MediaQuery.of(context).viewInsets.bottom);
  }

  void _updateSystemInset(double inset) {
    if (inset == _systemInset) return;
    _systemInset = inset;
    _whenIdle(_refreshVisibility);
  }

  @override
  void didUpdateWidget(LayeredKeyboardInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDuration();
    if (oldWidget.controller != widget.controller) {
      final previousController = oldWidget.controller ?? _ownController;
      previousController?.removeKeyEventListener(_onKeyEvent);
      controller.addKeyEventListener(_onKeyEvent);
      _fieldKeymap = null;
      _whenIdle(() {
        if (!identical(previousController, controller)) {
          KeyboardRuntime.of(previousController!).isFieldPrivate = false;
          if (_client != null) _applyKeymap(newField: true);
        }
        _syncFieldPrivate();
      });
    }
    if (oldWidget.composer != widget.composer) {
      final previous = _editor.composer;
      // Finish the language stages on the field they typed into before the
      // composer they ran on goes away.
      previous.replaceLanguageStages(const [], target: _textTarget.value);
      if (oldWidget.composer == null) {
        _ownedComposer?.dispose();
        _ownedComposer = null;
      }
      _editor.composer = _composerFor(widget.composer);
      _composerLanguage = null;
      _syncComposerLanguageStages();
    }
    if (oldWidget.language != widget.language ||
        oldWidget.languages != widget.languages ||
        oldWidget.resolveKeymap != widget.resolveKeymap) {
      _whenIdle(_syncLanguage);
    }
    if (oldWidget.clipboardHistory != widget.clipboardHistory) {
      _editor.clipboardHistory = widget.clipboardHistory;
    }
    if (oldWidget.isEnabled != widget.isEnabled) {
      _afterFrame(_switchKeyboards);
    }
    if (oldWidget.enableDpadTyping != widget.enableDpadTyping) {
      _whenIdle(_syncDpadHandler);
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    super.didChangeLocales(locales);
    _whenIdle(_syncLanguage);
  }

  @override
  void dispose() {
    _mounted.remove(this);
    if (_dpadHandlerAttached) {
      HardwareKeyboard.instance.removeHandler(_handleDpadKey);
      _dpadHandlerAttached = false;
    }
    _releaseDpadPress();
    final existingController = widget.controller ?? _ownController;
    if (existingController != null) {
      KeyboardRuntime.of(existingController).setVirtualFocus(null, null);
    }
    _virtualFocusSlotId = null;
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance
      ..removeListener(_onFocusChanged)
      ..removeEarlyKeyEventHandler(_onEarlyKeyEvent);
    (widget.controller ?? _ownController)?.removeKeyEventListener(_onKeyEvent);
    _clearFieldPrivateAfterFrame(widget.controller);
    if (identical(_owner, this)) {
      _owner = null;
      TextInput.restorePlatformInputControl();
    }
    _slide.dispose();
    _visible.dispose();
    _height.dispose();
    _language.dispose();
    // The keyboard is going away, so its stages only forget their composition:
    // finishing it would edit a field that may be tearing down with us.
    _editor.composer.discardLanguageStages();
    _composerLanguage = null;
    _setClientTarget(null);
    _ownedComposer?.dispose();
    _textTarget.dispose();
    _ownController?.dispose();
    super.dispose();
  }

  /// The theme whose motion times the slide: the input's theme, or
  /// the platform theme for the field's appearance.
  KeyboardTheme get _motionTheme {
    final brightness =
        _configuration?.keyboardAppearance ??
        MediaQuery.platformBrightnessOf(context);
    return widget.theme ??
        KeyboardTheme.forPlatform(defaultTargetPlatform, brightness);
  }

  void _syncDuration() {
    final motion = _motionTheme.effectiveMotion;
    _showCurve = motion.showCurve ?? Curves.easeOutCubic;
    _slide.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : (motion.showDuration ?? const Duration(milliseconds: 300));
  }

  // Which keyboard.

  static EditableTextState? _focusedField() => FocusManager
      .instance
      .primaryFocus
      ?.context
      ?.findAncestorStateOfType<EditableTextState>();

  static LayeredKeyboardInputOptions? _focusedOptions() => FocusManager
      .instance
      .primaryFocus
      ?.context
      ?.findAncestorWidgetOfExactType<LayeredKeyboardInputOptions>();

  bool get _wantsSystemKeyboard =>
      !widget.isEnabled || (_focusedOptions()?.useSystemKeyboard ?? false);

  bool get _usesNoKeyboard =>
      _configuration?.inputType.index == TextInputType.none.index &&
      _options?.keymap == null;

  TextInputConfiguration _effectiveConfiguration(
    TextInputConfiguration configuration,
  ) => _connectionPassword && !configuration.obscureText
      ? configuration.copyWith(obscureText: true)
      : configuration;

  /// Installs or removes the input control to suit the focused field.
  ///
  /// It must run before the field opens its connection, which is why options
  /// widgets call it from their focus callbacks.
  void _syncControl() {
    if (!_wantsSystemKeyboard) {
      _installed = true;
      _owner = this;
      TextInput.setInputControl(_control);
      return;
    }
    if (!_installed) return;
    _installed = false;
    // A removed control hears nothing more, so let go of the field here.
    _client = null;
    _setClientTarget(null);
    _scheduleFieldPrivateSync();
    _wanted = false;
    TextInput.restorePlatformInputControl();
    _whenIdle(_refreshVisibility);
  }

  /// Moves the focused field from one keyboard to the other.
  void _switchKeyboards() {
    final node = FocusManager.instance.primaryFocus;
    final field = _focusedField();
    if (node == null || (field == null && _client == null)) {
      _syncControl();
      setState(() {});
      return;
    }
    // Flutter only sets a field up for a keyboard when it connects, so the
    // field has to reconnect.
    final selection = field?.textEditingValue.selection;
    node.unfocus();
    _syncControl();
    setState(() {});
    _afterFrame(() {
      if (node.context == null) return;
      node.requestFocus();
      resetWebScroll();
      if (field == null || selection == null || !selection.isValid) return;
      _afterFrame(() {
        if (field.mounted) field.widget.controller.selection = selection;
      });
    });
  }

  void _onFocusChanged() {
    _syncControl();
    // The switch strip depends on which field is focused.
    if (!widget.isEnabled) _whenIdle(() => setState(() {}));
  }

  void _optionsChanged({required bool keyboardChanged}) {
    _afterFrame(() {
      if (keyboardChanged && widget.isEnabled && _focusedField() != null) {
        _switchKeyboards();
        return;
      }
      _syncControl();
      if (_client == null) {
        _syncFieldPrivate();
        return;
      }
      setState(() {
        _options = _focusedOptions();
        _updateLanguage();
        _applyKeymap(newField: false);
      });
      _syncFieldPrivate();
    });
  }

  // Messages from the framework.

  void _attach(TextInputClient client, TextInputConfiguration configuration) {
    _client = client;
    _configuration = configuration;
    _lastValue = null;
    _connectionPassword = LayeredKeyboardInput._isPasswordConfiguration(
      configuration,
    );
    // The outgoing field's language stages finish on the field they typed
    // into, before this connection's target replaces it.
    _options = _focusedOptions();
    _updateLanguage();
    final target = TextInputClientTarget.internal(
      client: client,
      configuration: _effectiveConfiguration(configuration),
      isPrivate: () => controller.isPrivate || (_options?.isPrivate ?? false),
    );
    addTargetWriteListener(target, _onTargetWrite);
    _setClientTarget(target);
    _editor.composer.reset();
    _whenIdle(() {
      if (!identical(_client, client)) return;
      _syncDuration();
      setState(() {
        _options = _focusedOptions();
        _updateLanguage();
        _applyKeymap(newField: true);
      });
      _syncFieldPrivate();
      _syncCapitalization();
      _refreshVisibility();
      _syncDpadHandler();
    });
  }

  void _detach(TextInputClient client) {
    // Detach also arrives for fields that used the device keyboard.
    if (!identical(_client, client)) return;
    if (_isDisposing(client)) {
      // Flutter closes the connection as a field is unmounted too, after its
      // render object can no longer take edits. The stages only forget their
      // composition then; the next field gets fresh ones when it attaches.
      _editor.composer.discardLanguageStages();
    } else {
      // The field's composition finishes while its target is still alive.
      _editor.composer.replaceLanguageStages(
        const [],
        target: _textTarget.value,
      );
    }
    _composerLanguage = null;
    _client = null;
    _setClientTarget(null);
    _detachDpadHandler();
    _scheduleFieldPrivateSync();
  }

  /// Whether [client] is a field that is being unmounted.
  ///
  /// This covers any client that is a widget's [State], so editors with their
  /// own text input too. A [State]'s own `mounted` stays true through
  /// `dispose`, but its element is already defunct: Flutter unmounts the
  /// element before disposing the state. A client that is not a [State] gives
  /// no such sign, and has to accept a last edit while it closes its
  /// connection.
  static bool _isDisposing(TextInputClient client) {
    final Object candidate = client;
    return candidate is State && !candidate.context.mounted;
  }

  void _updateConfiguration(TextInputConfiguration configuration) {
    if (_client == null) return;
    _configuration = configuration;
    _connectionPassword =
        _connectionPassword ||
        LayeredKeyboardInput._isPasswordConfiguration(configuration);
    _clientTarget?.updateConfiguration(_effectiveConfiguration(configuration));
    _whenIdle(() {
      _syncDuration();
      setState(() => _applyKeymap(newField: false));
      _syncFieldPrivate();
      _syncCapitalization();
    });
  }

  void _setEditingState(TextEditingValue value) {
    // Feed the target even while a key is applied: intent-driven changes such
    // as a moved cursor, undo or select all never go through it. Its own write
    // echoes are filtered there.
    _clientTarget?.updateExternalValue(value);
    // While a key is applied, capitalization is the editor's job.
    if (_applying || value == _lastValue) return;
    _lastValue = value;
    _whenIdle(_followCapitalization);
  }

  /// Follows what the keyboard's own target wrote outside a key, such as a
  /// paste that was read late or a picked suggestion. Flutter doesn't report
  /// it back.
  void _onTargetWrite() {
    if (_applying) return;
    _lastValue = _client?.currentTextEditingValue;
    _whenIdle(_followCapitalization);
  }

  void _setWanted(bool wanted) {
    _wanted = wanted;
    _whenIdle(_syncDpadHandler);
    _whenIdle(_refreshVisibility);
  }

  // D-pad typing.

  /// Whether D-pad typing should take the arrow and activate keys now.
  bool get _isDpadTypingActive =>
      widget.enableDpadTyping && _wanted && _client != null && mounted;

  /// Attaches or removes the D-pad key handler to suit the state.
  void _syncDpadHandler() {
    if (!mounted) return;
    if (!_isDpadTypingActive) {
      _detachDpadHandler();
      return;
    }
    if (!_dpadHandlerAttached) {
      HardwareKeyboard.instance.addHandler(_handleDpadKey);
      _dpadHandlerAttached = true;
    }
    _syncVirtualFocusToLayer();
  }

  /// Stops D-pad typing: removes the handler, releases a held key and
  /// clears the highlight.
  void _detachDpadHandler() {
    if (_dpadHandlerAttached) {
      HardwareKeyboard.instance.removeHandler(_handleDpadKey);
      _dpadHandlerAttached = false;
    }
    _releaseDpadPress();
    if (_virtualFocusSlotId != null) _setVirtualFocus(null);
  }

  /// Releases the key a held D-pad activate key pressed, if any.
  ///
  /// Every press gets exactly one release, also when the keyboard hides or
  /// detaches while the key is down.
  void _releaseDpadPress() {
    final slot = _dpadPressedSlotId;
    if (slot == null) return;
    _dpadPressedSlotId = null;
    controller.releaseKey(slot);
  }

  /// Sets the highlighted slot, in this state and in the keyboard's runtime.
  void _setVirtualFocus(String? slotId, [KeyBinding? binding]) {
    _virtualFocusSlotId = slotId;
    KeyboardRuntime.of(controller).setVirtualFocus(slotId, binding);
  }

  /// The binding of [slotId] on the current layer, if any.
  KeyBinding? _bindingFor(String? slotId) {
    if (slotId == null) return null;
    return KeyboardRuntime.of(controller).currentLayer.bindings[slotId];
  }

  /// The keys of the current layer the D-pad may land on, in reading order.
  ///
  /// They are resolved at a fixed, unit-like size: only the keys' relative
  /// positions matter, so the size the keyboard happens to have is not used.
  List<KeyGeometry> _navigableKeys() {
    final keymap = controller.keymap;
    final layerName = controller.currentLayerName;
    final cached = _navigationKeys;
    if (cached != null &&
        identical(keymap, _navigationKeymap) &&
        layerName == _navigationLayerName) {
      return cached;
    }
    _navigationKeymap = keymap;
    _navigationLayerName = layerName;
    final layer = KeyboardRuntime.of(controller).currentLayer;
    final layout = keymap.layoutFor(layer.layoutId);
    if (layout == null) return _navigationKeys = const [];
    final geometry = resolveLayout(
      layout,
      const LayoutMetrics(width: 1000, unitHeight: 100),
    );
    final keys = <KeyGeometry>[];
    for (final entry in geometry.entries) {
      final binding = layer.bindings[entry.key];
      if (binding == null || binding.action is NoopAction) continue;
      keys.add(entry.value);
    }
    keys.sort((a, b) => a.focusOrder.compareTo(b.focusOrder));
    return _navigationKeys = List.unmodifiable(keys);
  }

  /// Keeps the highlight on a key of the current layer.
  ///
  /// A slot that exists on the new layer stays highlighted, so pressing a
  /// layer key does not lose the place; otherwise the first key is taken.
  void _syncVirtualFocusToLayer() {
    if (!_isDpadTypingActive) return;
    final keys = _navigableKeys();
    var slot = _virtualFocusSlotId;
    if (slot == null || !keys.any((key) => key.slotId == slot)) {
      slot = DpadKeyNavigator.initialSlot(keys);
    }
    _setVirtualFocus(slot, _bindingFor(slot));
  }

  /// Moves the highlight one key in [direction].
  void _moveVirtualFocus(TraversalDirection direction) {
    _syncVirtualFocusToLayer();
    final next = DpadKeyNavigator.move(
      _navigableKeys(),
      _virtualFocusSlotId,
      direction,
    );
    _setVirtualFocus(next, _bindingFor(next));
  }

  /// Presses the highlighted key, to release when the activate key lifts.
  void _activateVirtualFocus() {
    // A down without its up, such as another activate key while one is held:
    // let the old press go first.
    _releaseDpadPress();
    _syncVirtualFocusToLayer();
    final slot = _virtualFocusSlotId;
    if (slot == null) return;
    _dpadPressedSlotId = slot;
    controller.pressKey(slot);
    // A press may switch the layer: keep the highlight on a key of the new
    // one while the pressed slot is still held.
    _syncVirtualFocusToLayer();
  }

  /// The direction [key] moves the highlight in, or null for another key.
  static TraversalDirection? _dpadDirection(LogicalKeyboardKey key) =>
      switch (key) {
        LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
        LogicalKeyboardKey.arrowRight => TraversalDirection.right,
        LogicalKeyboardKey.arrowUp => TraversalDirection.up,
        LogicalKeyboardKey.arrowDown => TraversalDirection.down,
        _ => null,
      };

  /// Whether [key] presses the highlighted key.
  static bool _isDpadActivateKey(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.select ||
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.gameButtonA;

  /// Handles a hardware key before the focused field sees it.
  ///
  /// Returns whether the key was consumed. While D-pad typing is on, the
  /// arrows and the activate keys are, so the field keeps focus and its
  /// cursor stays put, and text is typed by pressing the highlighted key.
  bool _handleDpadKey(KeyEvent event) {
    if (!widget.enableDpadTyping || !_wanted || _client == null || !mounted) {
      return false;
    }
    final direction = _dpadDirection(event.logicalKey);
    if (direction != null) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        _moveVirtualFocus(direction);
        return true;
      }
      return event is KeyUpEvent;
    }
    if (!_isDpadActivateKey(event.logicalKey)) return false;
    if (event is KeyDownEvent) {
      _activateVirtualFocus();
      return true;
    }
    if (event is KeyRepeatEvent) {
      return _dpadPressedSlotId != null;
    }
    if (event is KeyUpEvent) {
      final slot = _dpadPressedSlotId;
      if (slot == null) return true;
      _dpadPressedSlotId = null;
      controller.releaseKey(slot);
      _syncVirtualFocusToLayer();
      return true;
    }
    return false;
  }

  /// The keymap for [configuration]: the field's own keymap, else the host's
  /// resolver with the active language.
  Keymap _keymapFor(TextInputConfiguration configuration) {
    final optionKeymap = _options?.keymap;
    if (optionKeymap != null) return optionKeymap;
    return widget.resolveKeymap(
      KeymapRequest(
        configuration: configuration,
        language: _activeLanguage,
        isFieldPrivate: _isPrivateField(configuration),
      ),
    );
  }

  void _applyKeymap({required bool newField}) {
    final configuration = _configuration;
    if (configuration == null) return;
    // `none` fields keep their own editor and may share a controller with an
    // inline keyboard, so never replace that controller's keymap for them.
    if (_usesNoKeyboard) {
      _fieldKeymap = null;
      return;
    }
    final effective = _effectiveConfiguration(configuration);
    final keymap = _keymapFor(effective);
    // A new field starts on a fresh keyboard. Otherwise keep the layer and
    // Shift unless the field now wants another keymap.
    if (newField || keymap != _fieldKeymap) controller.keymap = keymap;
    _fieldKeymap = keymap;
    _syncComposerLanguageStages();
    // The keymap setter clears the D-pad highlight: put it back on a key.
    _whenIdle(_syncDpadHandler);
  }

  /// Follows the attached field's wish for private mode.
  ///
  /// The field is private when its options ask for it or when it forbids
  /// learning, which also covers hiding its text. The effective
  /// configuration is used, so a password field whose text the user shows
  /// stays private. With no field attached the field's part is cleared.
  void _syncFieldPrivate() {
    final configuration = _configuration;
    final value =
        configuration != null &&
        _client != null &&
        _isPrivateField(_effectiveConfiguration(configuration));
    KeyboardRuntime.of(controller).isFieldPrivate = value;
  }

  /// Whether a field with [effective], its effective configuration, is
  /// private under the options around it.
  bool _isPrivateField(TextInputConfiguration effective) =>
      (_options?.isPrivate ?? false) ||
      !TextInputClientTarget.isLearningAllowed(effective);

  /// Takes this keyboard's field back from a controller that outlives it.
  ///
  /// Others may listen to the controller, and nothing can rebuild while the
  /// tree is being taken apart.
  static void _clearFieldPrivateAfterFrame(
    LayeredKeyboardController? controller,
  ) {
    if (controller == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final isTakenOver = _mounted.any(
        (input) => identical(input.controller, controller),
      );
      if (!isTakenOver) KeyboardRuntime.of(controller).isFieldPrivate = false;
    });
  }

  /// Recomputes the field's private wish once no build is running.
  ///
  /// The recompute reads the field attached when it runs, so a field that
  /// attached in the meantime is the one counted.
  void _scheduleFieldPrivateSync() => _whenIdle(_syncFieldPrivate);

  /// Sets automatic Shift after the text or the cursor changed. The user's own
  /// Shift stays.
  void _followCapitalization() {
    if (controller.isShifted && !controller.isShiftAutomatic) return;
    _syncCapitalization();
  }

  void _syncCapitalization() {
    // With a hardware keyboard Flutter tells this input before the client.
    final value = _client == null
        ? null
        : _lastValue ?? _client?.currentTextEditingValue;
    final configuration = _configuration;
    if (value == null || configuration == null) return;
    _editor.syncCapitalization(
      value: value,
      configuration: configuration,
      controller: controller,
    );
  }

  // Typing.

  LayeredKeyboardInputDetails _details(TextInputConfiguration configuration) {
    final onEnabledChanged = widget.onEnabledChanged;
    return LayeredKeyboardInputDetails(
      controller: controller,
      configuration: configuration,
      options: _options,
      hideKeyboard: hideKeyboard,
      feedback: _ObscuredFeedback(widget.feedback, configuration.obscureText),
      textTarget: _textTarget.value,
      suggestionProvider: widget.suggestionProvider,
      switchToSystemKeyboard: onEnabledChanged == null
          ? null
          : () => onEnabledChanged(false),
      theme: widget.theme,
      toolbar: widget.toolbar,
      footer: widget.footer,
      panels: widget.panels,
      sizing: widget.sizing,
      behavior: widget.behavior,
      language: _activeLanguage,
      strings: _resolveStrings(),
      languages: widget.languages,
      interaction: widget.interaction,
      onKeySelected: widget.onKeySelected,
      onGroupSelected: widget.onGroupSelected,
      marks: widget.marks,
    );
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    final client = _client;
    final rawConfiguration = _configuration;
    if (client == null || rawConfiguration == null) return;
    final configuration = _effectiveConfiguration(rawConfiguration);
    if (widget.onKey?.call(event, _details(configuration)) ?? false) return;
    if (event.effectiveAction is DismissKeyboardAction) {
      if (event.type == LayeredKeyboardEventType.keyTap) hideKeyboard();
      return;
    }
    // A panel can take the keys for its own text, such as a search box, while
    // the focused field keeps focus and its connection.
    final redirect = KeyboardRuntime.of(controller).redirectedTextTarget;
    if (redirect != null) {
      _typeIntoRedirect(redirect, event);
      return;
    }
    // In device output the keys are another computer's, so they must not edit
    // this field as well. `both` types in the field too.
    if (controller.output == KeyboardOutput.emulatedDevices) return;
    final target = _clientTarget;
    _applying = true;
    try {
      _editor.apply(
        client: client,
        configuration: configuration,
        controller: controller,
        event: event,
        target: target,
        // A paste lands only while this field is still the attached one:
        // reading the clipboard takes a moment, and the user may have
        // moved to another field or away entirely by then.
        isStillAttached: () =>
            identical(_client, client) && identical(_clientTarget, target),
      );
    } finally {
      _applying = false;
    }
    if (identical(_client, client)) {
      _lastValue = client.currentTextEditingValue;
    }
  }

  /// Types [event] into the text target a panel redirected the keys to.
  ///
  /// Every key goes there and none to the focused field, so Undo does nothing
  /// when the target has no history of its own. Enter reports the target's
  /// action instead of typing a line break, since a panel target is usually a
  /// search box.
  void _typeIntoRedirect(TextTarget target, LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    if (event.effectiveAction is EnterAction) {
      target.finishComposing();
      target.performAction(TextInputAction.done);
      return;
    }
    _applying = true;
    try {
      _editor.composer.applyEventToTarget(
        target,
        event,
        textCapitalization: TextCapitalization.none,
        clipboardHistory: widget.clipboardHistory,
        isPrivate: controller.isPrivate,
        isStillAttached: () => identical(
          KeyboardRuntime.of(controller).redirectedTextTarget,
          target,
        ),
      );
    } finally {
      _applying = false;
    }
  }

  KeyEventResult _onEarlyKeyEvent(KeyEvent event) {
    if (!_visible.value || event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) _handleBack();
    return KeyEventResult.handled;
  }

  /// Closes the panel on top first, then the keyboard, as back does.
  ///
  /// A panel with a mode of its own takes back for itself first, while the
  /// panel stays open.
  void _handleBack() {
    if (controller.panels.hasOpenPanel) {
      if (!KeyboardRuntime.of(controller).handlePanelBack()) {
        controller.panels.close();
      }
      return;
    }
    hideKeyboard();
  }

  // Showing and hiding.

  @override
  void showKeyboard() {
    if (_usesNoKeyboard) return;
    _setWanted(true);
  }

  @override
  void hideKeyboard() => _setWanted(false);

  void _refreshVisibility() {
    final visible =
        _wanted &&
        _client != null &&
        _installed &&
        !_usesNoKeyboard &&
        _systemInset <= 0;
    if (visible == _visible.value) return;
    setState(() => _visible.value = visible);
    if (visible) resetWebScroll();
    visible ? _slide.forward() : _slide.reverse();
  }

  void _onSlideStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _afterFrame(_revealField);
    } else if (status == AnimationStatus.dismissed) {
      _whenIdle(() => setState(() {}));
    }
  }

  void _updateHeight() {
    _height.value = _showCurve.transform(_slide.value) * _keyboardHeight;
  }

  void _onKeyboardSize(Size size) {
    if (!mounted) return;
    _keyboardHeight = size.height;
    _updateHeight();
    if (_slide.isCompleted) _afterFrame(_revealField);
  }

  void _onBarSize(Size size) {
    if (!mounted || size.height == _barHeight) return;
    setState(() => _barHeight = size.height);
    _afterFrame(_revealField);
  }

  // Flutter scrolls to the cursor when the platform's insets change, which
  // ours are not.
  void _revealField() {
    final field = _focusedField();
    if (field == null || !field.mounted) return;
    final selection = field.textEditingValue.selection;
    if (!selection.isValid) return;
    final caret = field.renderEditable.getLocalRectForCaret(selection.extent);
    field.renderEditable.showOnScreen(
      rect: field.widget.scrollPadding.inflateRect(caret),
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
    );
  }

  /// Runs [task] now, or after the frame if one is being built.
  void _whenIdle(VoidCallback task) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _afterFrame(task);
    } else if (mounted) {
      task();
    }
  }

  void _afterFrame(VoidCallback task) {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) task();
      })
      ..ensureVisualUpdate();
  }

  // Keeps the published target in step with the attached field.
  void _setClientTarget(TextInputClientTarget? target) {
    final previous = _clientTarget;
    if (identical(previous, target)) return;
    _clientTarget = target;
    previous?.dispose();
    _publishTextTarget();
  }

  // Listeners must not run while the tree is being built.
  void _publishTextTarget() {
    _whenIdle(() {
      if (!mounted) return;
      _textTarget.value = _clientTarget;
    });
  }

  // Layout.

  bool _showsSwitchBar(double systemInset) {
    if (widget.isEnabled ||
        !widget.showSwitchBar ||
        widget.onEnabledChanged == null ||
        systemInset <= 0) {
      return false;
    }
    final field = _focusedField();
    return field != null &&
        !field.widget.readOnly &&
        !(_focusedOptions()?.useSystemKeyboard ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final systemInset = media.viewInsets.bottom;
    final showsBar = _showsSwitchBar(systemInset);
    final barHeight = showsBar ? _barHeight : 0.0;
    return _InputScope(
      state: this,
      child: KeyboardBackHandler(
        isVisible: _visible,
        onBack: _handleBack,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            ValueListenableBuilder<double>(
              valueListenable: _height,
              // Tapping the app aims the keys at the field again when a
              // panel took them for its own box; tapping the panel box
              // aims them back at the panel.
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) {
                  final top = controller.panels.topPanelId;
                  if (top != null &&
                      KeyboardRuntime.of(controller).redirectedTextTarget !=
                          null) {
                    KeyboardRuntime.of(controller).redirectPanelText(top, null);
                  }
                },
                child: widget.child,
              ),
              builder: (context, height, child) => MediaQuery(
                data: media.copyWith(
                  viewInsets: media.viewInsets.copyWith(
                    bottom: math.max(systemInset + barHeight, height),
                  ),
                  padding: media.padding.copyWith(
                    bottom: math.max(0, media.padding.bottom - height),
                  ),
                ),
                child: child!,
              ),
            ),
            // A sibling of the app, so key popups have an overlay without
            // changing which overlay the app finds.
            Positioned.fill(
              child: Overlay.wrap(
                child: Stack(
                  children: [
                    if (showsBar) _buildSwitchBar(context, systemInset),
                    _buildKeyboard(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchBar(BuildContext context, double systemInset) {
    void switchBack() => widget.onEnabledChanged?.call(true);
    return Positioned(
      left: 0,
      right: 0,
      bottom: systemInset,
      child: TextFieldTapRegion(
        child: SizeObserver(
          onSize: _onBarSize,
          child: _PlainTextStyle(
            brightness: MediaQuery.platformBrightnessOf(context),
            child: Builder(
              builder: (context) =>
                  widget.switchBarBuilder?.call(
                    context,
                    LayeredKeyboardSwitchBarDetails(
                      switchToAppKeyboard: switchBack,
                      strings: _resolveStrings(),
                    ),
                  ) ??
                  KeyboardSwitchBar(onPressed: switchBack),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeyboard(BuildContext context) {
    final rawConfiguration = _configuration;
    if (rawConfiguration == null || (_slide.isDismissed && !_visible.value)) {
      return const SizedBox.shrink();
    }
    final configuration = _effectiveConfiguration(rawConfiguration);
    final keymapUnits = controller.keymap.bodyUnits;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: LayeredKeyboardInputScope(
        feedback: _ObscuredFeedback(widget.feedback, configuration.obscureText),
        textInputAction: configuration.inputAction,
        textInputActionLabel: configuration.actionLabel,
        isObscured: configuration.obscureText,
        suggestionProvider: widget.suggestionProvider,
        suggestionTarget: _textTarget.value,
        strings: _resolveStrings(),
        language: _hasChosenLanguage ? _activeLanguage : null,
        iconResolver: _options?.iconResolver,
        bodyUnits: switch (widget.sizing) {
          UnitKeyboardSizing _ => null,
          StretchedKeyboardSizing(:final bodyUnits) =>
            bodyUnits ?? (keymapUnits > 0 ? keymapUnits : null),
          null => keymapUnits > 0 ? keymapUnits : null,
          UnlistedKeyboardSizing() => throw StateError('Never made.'),
        },
        child: AnimatedBuilder(
          animation: _slide,
          builder: (context, child) => FractionalTranslation(
            translation: Offset(0, 1 - _showCurve.transform(_slide.value)),
            child: child,
          ),
          child: TextFieldTapRegion(
            // Taking focus would disconnect the field being typed into.
            child: ExcludeFocus(
              child: IgnorePointer(
                ignoring: !_visible.value,
                child: SizeObserver(
                  onSize: _onKeyboardSize,
                  child: _PlainTextStyle(
                    brightness: configuration.keyboardAppearance,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Builder(
                          builder: (context) => widget.keyboardBuilder(
                            context,
                            _details(configuration),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Replaces the text style inherited above the Navigator, which is Flutter's
/// heavy monospace warning about missing Material.
class _PlainTextStyle extends StatelessWidget {
  const _PlainTextStyle({required this.brightness, required this.child});

  final Brightness brightness;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = KeyboardTheme.forPlatform(defaultTargetPlatform, brightness);
    return DefaultTextStyle(
      style: TextStyle(
        color: theme.textColor,
        fontSize: 14,
        decoration: TextDecoration.none,
      ),
      child: child,
    );
  }
}

/// Sets [KeyboardFeedbackEvent.isObscured] while the field hides its text.
///
/// It compares by what it wraps, so a rebuild that changes neither the
/// feedback nor the field does not rebuild the keys.
class _ObscuredFeedback implements KeyboardFeedback {
  const _ObscuredFeedback(this._wrapped, this.isObscured);

  final KeyboardFeedback _wrapped;

  /// Whether the field hides its text.
  final bool isObscured;

  @override
  void perform(KeyboardFeedbackEvent event) {
    _wrapped.perform(event.copyWith(isObscured: isObscured));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ObscuredFeedback &&
          other._wrapped == _wrapped &&
          other.isObscured == isObscured;

  @override
  int get hashCode => Object.hash(_wrapped, isObscured);
}

/// Forwards the framework's text input messages to the state.
class _InputControl with TextInputControl {
  _InputControl(this._state);

  final _LayeredKeyboardInputState _state;

  @override
  void attach(TextInputClient client, TextInputConfiguration configuration) =>
      _state._attach(client, configuration);

  @override
  void detach(TextInputClient client) => _state._detach(client);

  @override
  void show() => _state._setWanted(true);

  @override
  void hide() => _state._setWanted(false);

  @override
  void updateConfig(TextInputConfiguration configuration) =>
      _state._updateConfiguration(configuration);

  @override
  void setEditingState(TextEditingValue value) =>
      _state._setEditingState(value);
}

class _InputScope extends InheritedWidget {
  const _InputScope({required this.state, required super.child});

  final _LayeredKeyboardInputState state;

  @override
  bool updateShouldNotify(_InputScope oldWidget) => state != oldWidget.state;
}

/// Changes how [LayeredKeyboardInput] treats the text fields below.
///
/// The options nearest to a field apply to it.
///
/// ```dart
/// LayeredKeyboardInputOptions(
///   keymap: DigitPadKeymap.standard,
///   child: const TextField(),
/// )
/// ```
final class LayeredKeyboardInputOptions extends StatefulWidget {
  /// Gives the fields below the app's keyboard, with [keymap].
  const LayeredKeyboardInputOptions({
    super.key,
    this.keymap,
    this.strings,
    this.iconResolver,
    this.language,
    this.isPrivate = false,
    required this.child,
  }) : useSystemKeyboard = false;

  /// Gives the fields below the device keyboard.
  const LayeredKeyboardInputOptions.system({
    super.key,
    this.isPrivate = false,
    required this.child,
  }) : keymap = null,
       strings = null,
       iconResolver = null,
       language = null,
       useSystemKeyboard = true;

  /// The keymap of the fields below. Null leaves the choice to
  /// [LayeredKeyboardInput.resolveKeymap].
  final Keymap? keymap;

  /// The keyboard's own words for the fields below, in the language
  /// they show. Null uses the app locale's language, then the typing
  /// language, then English.
  final KeyboardStrings? strings;

  /// Maps each key icon to the selected icon pack's glyph for the
  /// fields below, or null to draw the icon its keymap chose. Pass
  /// the picked pack's `resolveIcon` here.
  final KeyboardIconResolver? iconResolver;

  /// The language the fields below are typed in. It reaches
  /// [LayeredKeyboardInput.resolveKeymap] as the field's language, and
  /// its `strings` serve when [strings] is null and the app locale
  /// matches nothing. Null leaves the choice to `LayeredKeyboardInput`'s
  /// language, then the device locales.
  final KeyboardLanguage? language;

  /// Whether the fields below are private.
  ///
  /// While a field is private, suggestions still appear but nothing is
  /// learned from them, and emoji picked in it are not kept as recents.
  /// Obscured fields and fields that forbid learning are private whether
  /// this is set or not.
  final bool isPrivate;

  /// Whether the fields below use the device keyboard.
  final bool useSystemKeyboard;

  /// The widgets these options apply to.
  final Widget child;

  @override
  State<LayeredKeyboardInputOptions> createState() =>
      _LayeredKeyboardInputOptionsState();
}

class _LayeredKeyboardInputOptionsState
    extends State<LayeredKeyboardInputOptions> {
  _LayeredKeyboardInputState? _input;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _input = context.dependOnInheritedWidgetOfExactType<_InputScope>()?.state;
  }

  @override
  void didUpdateWidget(LayeredKeyboardInputOptions oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keyboardChanged =
        oldWidget.useSystemKeyboard != widget.useSystemKeyboard;
    if (keyboardChanged ||
        oldWidget.keymap != widget.keymap ||
        oldWidget.strings != widget.strings ||
        oldWidget.iconResolver != widget.iconResolver ||
        oldWidget.language != widget.language ||
        oldWidget.isPrivate != widget.isPrivate) {
      _input?._optionsChanged(keyboardChanged: keyboardChanged);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      // Runs before the newly focused field connects.
      onFocusChange: (_) {
        final input = _input;
        if (input != null && input.mounted) input._syncControl();
      },
      child: widget.child,
    );
  }
}
