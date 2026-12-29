import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_haptics/flutter_layered_keyboard_haptics.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:material_ui/material_ui.dart';

import 'in_memory_suggestion_provider.dart';
import 'letters_keymap.dart';
import 'nusantara_fonts.dart';

/// The "Typing" page: a text field driven by `attachTarget`, themes, options
/// and panels, with a keyboard that shows its own toolbar and footer.
class TypingExample extends StatefulWidget {
  /// Creates the typing page.
  const TypingExample({super.key});

  @override
  State<TypingExample> createState() => _TypingExampleState();
}

class _TypingExampleState extends State<TypingExample>
    with WidgetsBindingObserver {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocusNode = FocusNode(debugLabel: 'Typing field');
  final UndoHistoryController _undoController = UndoHistoryController();
  final InMemorySuggestionProvider _suggestionProvider =
      InMemorySuggestionProvider();
  final ClipboardPanelController _clipboardController =
      ClipboardPanelController();
  final EmojiPanelController _emojiController = EmojiPanelController();

  /// The panels the keyboard can open, rebuilt on each build so the
  /// appearance choices (emoji font above all) reach the emoji panel.
  Map<String, KeyboardPanel> _buildPanels() => {
    ...EmojiPanel.panels(
      controller: _emojiController,
      emojiFontFamily: _emojiFontFamily,
    ),
    ...ClipboardPanel.panels(controller: _clipboardController),
    ...TextEditingPanel.panels(),
    ...MenuPanel.panels(),
    ...LanguagePanel.panels(
      registry: _languages,
      selectedLanguageId: _selectedLanguageId,
      onLanguageSelected: (language) {
        setState(() => _selectedLanguageId = language.id);
        _rebuildLettersForLanguage();
        // Swaps the typing stages in place: composition in progress is
        // finished, the old language's stages disposed, and the new
        // language's attached without detaching the target.
        _attachment.setLanguage(language);
      },
      onFollowSystem: () {
        setState(() => _selectedLanguageId = null);
        _rebuildLettersForLanguage();
        _attachment.setLanguage(_language);
      },
    ),
    ...AppearancePanel.panels(
      onThemeSelected: (theme) => setState(() => _pickedTheme = theme),
      onFontSelected: (option) => setState(() => _fontStyle = option.textStyle),
      selectedFontFamily: _fontStyle?.fontFamily,
      fontOptions: const [
        KeyboardFontOption.system(),
        KeyboardFontOption('Inter', TextStyle(fontFamily: 'Inter')),
        KeyboardFontOption('Roboto Mono', TextStyle(fontFamily: 'Roboto Mono')),
        KeyboardFontOption('Pacifico', TextStyle(fontFamily: 'Pacifico')),
      ],
      onEmojiFontSelected: (option) =>
          setState(() => _emojiFontFamily = option.fontFamily),
      selectedEmojiFontFamily: _emojiFontFamily,
      emojiFontOptions: const [
        KeyboardEmojiFontOption.system(),
        KeyboardEmojiFontOption('Noto Emoji', 'Noto Emoji'),
      ],
      onIconPackSelected: _selectIconPack,
      selectedIconPack: _iconPack,
    ),
  };

  /// The font picked in the appearance panel, merged into the theme.
  TextStyle? _fontStyle;

  /// Emoji font family picked in the appearance panel.
  String? _emojiFontFamily;

  /// Icon pack picked in the appearance panel.
  KeyboardIconPack _iconPack = KeyboardIconPack.builtIns.first;

  /// The picked pack's glyph resolver, passed to the keyboard.
  /// Null (the rounded default) draws each key's own icon.
  KeyboardIconResolver? _iconResolver;

  /// Languages the spacebar long press offers.
  final KeyboardLanguageRegistry _languages = KeyboardLanguages.registry;

  /// The picked language id, or null to follow the device's locales.
  String? _selectedLanguageId;

  /// The language in use: the picked one, else the first device locale's
  /// match in [_languages], else its fallback.
  KeyboardLanguage get _language => _selectedLanguageId == null
      ? _languages.resolve(WidgetsBinding.instance.platformDispatcher.locales)
      : _languages.byId(_selectedLanguageId) ?? _languages.fallback;

  /// The language's letters keymap and rows, when it has a letter layout.
  Keymap? get _languageKeymap =>
      _language.letters?.build(hasEmojiKey: true, hasNumberRow: _numberRow) ??
      _language.textKeymap;

  List<List<RowItem>>? get _languageRows =>
      _language.letters?.buildRows(hasEmojiKey: true, hasNumberRow: _numberRow);

  /// Picks an icon pack: the keyboard resolves each key's icon
  /// through it at render time, so no keymap swap (and the panel
  /// stays open, as with themes and fonts).
  void _selectIconPack(KeyboardIconPack pack) {
    setState(() {
      _iconPack = pack;
      _iconResolver = pack.resolveIcon;
    });
  }

  late final TextEditingControllerTarget _suggestionTarget =
      TextEditingControllerTarget(
        _textController,
        focusNode: _textFocusNode,
        undoController: _undoController,
      );
  late InputComposer _composer;
  late KeyboardTextAttachment _attachment;
  late final LayeredKeyboardController _keyboardController;

  /// The letters keymap, with a stick when [_stickPlacement] has one.
  ///
  /// It is kept because the toolbar compares keymaps to find its selected tab.
  late Keymap _lettersKeymap = lettersKeymap(
    baseKeymap: _languageKeymap,
    letterRows: _languageRows,
  );
  PointingStickPlacement? _stickPlacement;
  PointingStickPlacement? _menuPlacement;
  bool _menuOwnKey = false;
  bool _isStickAKey = false;
  bool _numberRow = false;
  bool _keyboardVisible = true;
  double _stickSize = UsEnKeymap.defaultPointingStickSize;

  void _setPointingStickKey() {
    setState(() {
      _isStickAKey = true;
      _stickPlacement = null;
      // The stick-as-a-key layout has no number-row variant composed in
      // this example, so choosing it turns the number row off.
      _numberRow = false;
      _lettersKeymap = lettersKeymap(
        stickKey: true,
        baseKeymap: _languageKeymap,
        letterRows: _languageRows,
      );
      _keyboardController.keymap = _lettersKeymap;
    });
  }

  void _setNumberRow(bool value) {
    if (_isStickAKey && !value) {
      // Turning the number row off restores the stick-as-a-key layout it
      // displaced when it was turned on.
      setState(() => _numberRow = false);
      _setPointingStickKey();
      return;
    }
    setState(() {
      _numberRow = value;
      if (value) _isStickAKey = false;
    });
    _setPointingStick(_isStickAKey ? null : _stickPlacement, _stickSize);
  }

  /// Rebuilds the letters for the language in use, keeping the stick and
  /// menu modes on.
  void _rebuildLettersForLanguage() {
    if (_isStickAKey) {
      _setPointingStickKey();
    } else {
      _setPointingStick(_stickPlacement, _stickSize);
    }
  }

  void _setPointingStick(PointingStickPlacement? placement, double size) {
    setState(() {
      _isStickAKey = false;
      _stickPlacement = placement;
      _stickSize = size;
      _lettersKeymap = lettersKeymap(
        stick: placement,
        stickSize: size,
        menu: _menuPlacement,
        menuOwnKey: _menuOwnKey,
        hasNumberRow: _numberRow,
        baseKeymap: _languageKeymap,
        letterRows: _languageRows,
      );
      _keyboardController.keymap = _lettersKeymap;
    });
  }

  void _setMenu(PointingStickPlacement? placement, bool ownKey) {
    _menuPlacement = placement;
    _menuOwnKey = ownKey;
    _setPointingStick(_stickPlacement, _stickSize);
  }

  String _themeKey = 'Material Auto';

  /// A theme picked in the theme panel; the chips above clear it.
  KeyboardTheme? _pickedTheme;
  Color _seedColor = const Color(0xFF00695C);
  TextInputAction _textInputAction = TextInputAction.newline;
  TextCapitalization _capitalization = TextCapitalization.sentences;
  bool _doubleSpacePeriod = true;
  bool _autoReturnOnSpace = true;
  bool _showKeyHints = true;
  bool _spacebarTrackpad = true;
  bool _verticalAlternates = false;
  bool _alternateSlide = true;
  KeyboardFeedbackSettings _feedbackSettings = const KeyboardFeedbackSettings(
    enableSounds: true,
  );
  bool _useVibrationPackage = false;
  KeyboardVibrationMode _vibrationMode = KeyboardVibrationMode.followSystem;
  double _vibrationStrength = 0.5;
  late final Future<KeyboardVibrationCapabilities> _capabilities =
      KeyboardVibrationCapabilities.load();

  /// The feedback the switches ask for: the core's system haptics, or
  /// the companion package's pulses with their own mode and strength.
  KeyboardFeedback get _feedback => _feedbackSettings.toFeedback(
    haptics: _useVibrationPackage
        ? KeyboardVibrationFeedback(
            mode: _vibrationMode,
            strength: _vibrationStrength,
          )
        : const KeyboardHapticFeedback(),
  );
  bool _pressAnimation = true;
  String _lastEventLabel = 'Tap a key or slide on the spacebar';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _composer = InputComposer(
      enableDoubleSpacePeriod: _doubleSpacePeriod,
      clipboardHistory: _clipboardController,
    );
    _keyboardController = LayeredKeyboardController(
      keymap: _lettersKeymap,
      shouldReturnToDefaultLayerOnSpace: _autoReturnOnSpace,
      onKeyEvent: _handleKeyEvent,
    );
    _attachTextTarget();
    _syncShift();
  }

  /// Attaches the text field through the composer, with the language in
  /// use's typing stages (Korean's Hangul stage, say) after the
  /// composer's own.
  void _attachTextTarget() {
    _attachment = _keyboardController.attachTarget(
      _suggestionTarget,
      composer: _composer,
      capitalization: _capitalization,
      language: _language,
    );
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (_selectedLanguageId != null) return;
    // Following the device: the letters and stages switch with its locale.
    if (_isStickAKey) {
      _setPointingStickKey();
    } else {
      _setPointingStick(_stickPlacement, _stickSize);
    }
    _attachment.setLanguage(_language);
  }

  void _syncShift() {
    if (_capitalization == TextCapitalization.none ||
        _keyboardController.isCapsLocked) {
      return;
    }
    _keyboardController.setShift(
      InputComposer.shouldCapitalize(
        _textController.value,
        textCapitalization: _capitalization,
      ),
      isAutomatic: true,
    );
  }

  void _handleKeyEvent(LayeredKeyboardEvent event) {
    // The footer's hide button dismisses; this host has no system
    // keyboard to fall back to, so it collapses to a show bar.
    if (event.effectiveAction is DismissKeyboardAction &&
        event.type == LayeredKeyboardEventType.keyTap) {
      setState(() => _keyboardVisible = false);
      return;
    }
    if (event.type == LayeredKeyboardEventType.keyTap ||
        event.type == LayeredKeyboardEventType.keyRepeat) {
      setState(() {
        _lastEventLabel =
            '${event.type.name} • layer=${event.layerName} • '
            '${event.effectiveAction.runtimeType}';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _attachment.detach();
    _composer.dispose();
    _emojiController.dispose();
    _clipboardController.dispose();
    _keyboardController.dispose();
    _suggestionTarget.dispose();
    _textController.dispose();
    _textFocusNode.dispose();
    _undoController.dispose();
    super.dispose();
  }

  KeyboardTheme? _resolveTheme(Brightness brightness, ColorScheme scheme) {
    final picked = _pickedTheme;
    final base =
        picked ??
        switch (_themeKey) {
          'Material Auto' =>
            brightness == Brightness.dark
                ? KeyboardTheme.materialDark
                : KeyboardTheme.materialLight,
          'iOS Light' => KeyboardTheme.iosLight,
          'iOS Dark' => KeyboardTheme.iosDark,
          'Material Light' => KeyboardTheme.materialLight,
          'Material Dark' => KeyboardTheme.materialDark,
          'Windows Light' => KeyboardTheme.windowsLight,
          'Windows Dark' => KeyboardTheme.windowsDark,
          'Dynamic Seed' => KeyboardTheme.fromSeed(
            seedColor: _seedColor,
            brightness: brightness,
          ),
          'App Colors' => KeyboardTheme.fromMaterialColors(
            KeyboardMaterialColors(
              primary: scheme.primary,
              onPrimary: scheme.onPrimary,
              secondaryContainer: scheme.secondaryContainer,
              onSecondaryContainer: scheme.onSecondaryContainer,
              onSurface: scheme.onSurface,
              onSurfaceVariant: scheme.onSurfaceVariant,
              outline: scheme.outline,
              surfaceContainerLowest: scheme.surfaceContainerLowest,
              surfaceContainerLow: scheme.surfaceContainerLow,
              surfaceContainer: scheme.surfaceContainer,
              surfaceContainerHigh: scheme.surfaceContainerHigh,
              surfaceContainerHighest: scheme.surfaceContainerHighest,
            ),
            brightness: brightness,
          ),
          _ => null,
        };
    final font = _fontStyle;
    if (base == null) return null;
    final style = (font ?? const TextStyle()).copyWith(
      fontFamilyFallback: [
        ...?font?.fontFamilyFallback,
        ...nusantaraFontFallback,
      ],
    );
    return base.copyWith(
      keyTextStyle: (base.keyTextStyle ?? const TextStyle()).merge(style),
      hintTextStyle: (base.hintTextStyle ?? const TextStyle()).merge(style),
    );
  }

  /// Undo, redo and the panel buttons.
  Widget _buildToolbar() {
    return ValueListenableBuilder<UndoHistoryValue>(
      valueListenable: _undoController,
      builder: (context, history, _) => KeyboardToolbar(
        // The menu button stays while suggestions take the middle.
        leadingItems: const [
          KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            fill: 1,
            action: KeyboardAction.openPanel(KeyboardPanelIds.menu),
          ),
        ],
        items: [
          KeyboardToolbarItem(
            semanticLabel: 'Undo',
            icon: KeyboardIcons.undo,
            action: const KeyboardAction.undo(),
            isEnabled: history.canUndo,
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Redo',
            icon: KeyboardIcons.redo,
            action: const KeyboardAction.redo(),
            isEnabled: history.canRedo,
          ),
          const KeyboardToolbarItem(
            semanticLabel: 'Clipboard',
            icon: KeyboardIcons.assignment,
            action: KeyboardAction.openPanel(KeyboardPanelIds.clipboard),
          ),
          KeyboardToolbarItem.privateMode(_keyboardController),
          const KeyboardToolbarItem(
            semanticLabel: 'Text editing',
            icon: KeyboardIcons.textFields,
            action: KeyboardAction.openPanel(KeyboardPanelIds.textEditing),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 6),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _subhead(String title) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _switchTile(String title, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        value: value,
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final resolvedTheme = _resolveTheme(
      brightness,
      Theme.of(context).colorScheme,
    );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _textController,
                  focusNode: _textFocusNode,
                  undoController: _undoController,
                  autofocus: true,
                  // The field follows the selected language's
                  // direction; the keymap's keys stay where they are.
                  textDirection: _language.direction,
                  onTapOutside: (_) {},
                  keyboardType: TextInputType.none,
                  showCursor: true,
                  textInputAction: _textInputAction,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Text field',
                    hintText:
                        'Try Shift, accents, sliding down for an alternate and '
                        'sliding on the spacebar',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    suffixIcon: IconButton(
                      onPressed: () {
                        _textController.clear();
                        _syncShift();
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _lastEventLabel,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                _sectionTitle('Between the letters'),
                _subhead('Pointing stick'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final (label, placement) in const [
                      ('Off', null),
                      ('G H V B', PointingStickPlacement.ghvb),
                      ('F G C V', PointingStickPlacement.fgcv),
                      ('G V', PointingStickPlacement.gv),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: !_isStickAKey && _stickPlacement == placement,
                        onSelected: (_) =>
                            _setPointingStick(placement, _stickSize),
                      ),
                    ChoiceChip(
                      label: const Text('Own key'),
                      selected: _isStickAKey,
                      onSelected: (_) => _setPointingStickKey(),
                    ),
                  ],
                ),
                if (_stickPlacement != null)
                  Slider(
                    min: UsEnKeymap.minPointingStickSize,
                    max: UsEnKeymap.maxPointingStickSize,
                    divisions: 8,
                    value: _stickSize,
                    label: 'Size ${_stickSize.toStringAsFixed(2)}',
                    semanticFormatterCallback: (size) =>
                        'Pointing stick size ${size.toStringAsFixed(2)}',
                    onChanged: (size) =>
                        _setPointingStick(_stickPlacement, size),
                  ),
                _subhead('Radial edit menu'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final (label, placement) in const [
                      ('Off', null),
                      ('G H V B', PointingStickPlacement.ghvb),
                      ('F G C V', PointingStickPlacement.fgcv),
                      ('G V', PointingStickPlacement.gv),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: !_menuOwnKey && _menuPlacement == placement,
                        onSelected: _isStickAKey
                            ? null
                            : (_) => _setMenu(placement, false),
                      ),
                    ChoiceChip(
                      label: const Text('Own key'),
                      selected: _menuOwnKey,
                      onSelected: _isStickAKey
                          ? null
                          : (_) => _setMenu(null, true),
                    ),
                  ],
                ),
                _switchTile('Number row', _numberRow, _setNumberRow),
                Text(
                  'Long-press the spacebar to change language.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                _sectionTitle('Typing'),
                _subhead('Enter key'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final action in const [
                      TextInputAction.newline,
                      TextInputAction.search,
                      TextInputAction.send,
                      TextInputAction.done,
                      TextInputAction.go,
                    ])
                      ChoiceChip(
                        label: Text(action.name),
                        selected: _textInputAction == action,
                        onSelected: (_) =>
                            setState(() => _textInputAction = action),
                      ),
                  ],
                ),
                _switchTile(
                  'Capitalize sentences',
                  _capitalization == TextCapitalization.sentences,
                  (v) {
                    setState(() {
                      _capitalization = v
                          ? TextCapitalization.sentences
                          : TextCapitalization.none;
                    });
                    _attachment.detach();
                    _attachTextTarget();
                    _syncShift();
                  },
                ),
                _switchTile('Double space types a period', _doubleSpacePeriod, (
                  v,
                ) {
                  setState(() {
                    _doubleSpacePeriod = v;
                    _attachment.detach();
                    _composer.dispose();
                    _composer = InputComposer(
                      enableDoubleSpacePeriod: v,
                      clipboardHistory: _clipboardController,
                    );
                    _attachTextTarget();
                  });
                }),
                _switchTile('Space returns to letters', _autoReturnOnSpace, (
                  v,
                ) {
                  setState(() {
                    _autoReturnOnSpace = v;
                    _keyboardController.shouldReturnToDefaultLayerOnSpace = v;
                  });
                }),
                _sectionTitle('Gestures'),
                _switchTile(
                  'Slide down for the first alternate',
                  _alternateSlide,
                  (v) => setState(() => _alternateSlide = v),
                ),
                _switchTile(
                  'Slide on the spacebar to move the cursor',
                  _spacebarTrackpad,
                  (v) => setState(() => _spacebarTrackpad = v),
                ),
                _sectionTitle('Feedback'),
                _switchTile(
                  'Haptics',
                  _feedbackSettings.enableHaptics,
                  (v) => setState(
                    () => _feedbackSettings = _feedbackSettings.copyWith(
                      enableHaptics: v,
                    ),
                  ),
                ),
                _switchTile(
                  'Vibration package',
                  _useVibrationPackage,
                  (v) => setState(() => _useVibrationPackage = v),
                ),
                if (_useVibrationPackage) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final (label, mode) in const [
                        ('Follow system', KeyboardVibrationMode.followSystem),
                        ('Always', KeyboardVibrationMode.always),
                        ('Off', KeyboardVibrationMode.off),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _vibrationMode == mode,
                          onSelected: (_) =>
                              setState(() => _vibrationMode = mode),
                        ),
                    ],
                  ),
                  Slider(
                    min: 0,
                    max: 1,
                    divisions: 20,
                    value: _vibrationStrength,
                    label: '${(_vibrationStrength * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        'Vibration strength ${(value * 100).round()} percent',
                    onChanged: (value) =>
                        setState(() => _vibrationStrength = value),
                  ),
                  Text(
                    'Always vibrates on Android even with touch vibration '
                    'off; strength scales the amplitude there and the '
                    'intensity on iOS.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  FutureBuilder<KeyboardVibrationCapabilities>(
                    future: _capabilities,
                    builder: (context, snapshot) {
                      final capabilities = snapshot.data;
                      if (capabilities == null) {
                        return const SizedBox.shrink();
                      }
                      final touch = capabilities.isTouchVibrationEnabled;
                      return Text(
                        'Vibrator: ${capabilities.hasVibrator ? 'yes' : 'no'}'
                        ' · Amplitude control: '
                        '${capabilities.hasAmplitudeControl ? 'yes' : 'no'}'
                        ' · Touch vibration: '
                        '${touch == null
                            ? 'unknown'
                            : touch
                            ? 'on'
                            : 'off'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    },
                  ),
                ],
                _switchTile(
                  'Click sounds',
                  _feedbackSettings.enableSounds,
                  (v) => setState(
                    () => _feedbackSettings = _feedbackSettings.copyWith(
                      enableSounds: v,
                    ),
                  ),
                ),
                _switchTile(
                  'Sensor feedback',
                  _feedbackSettings.enableSensorFeedback,
                  (v) => setState(
                    () => _feedbackSettings = _feedbackSettings.copyWith(
                      enableSensorFeedback: v,
                    ),
                  ),
                ),
                _switchTile(
                  'Key press animation',
                  _pressAnimation,
                  (v) => setState(() => _pressAnimation = v),
                ),
                _sectionTitle('Appearance'),
                _switchTile(
                  'Key hints',
                  _showKeyHints,
                  (v) => setState(() => _showKeyHints = v),
                ),
                _switchTile(
                  'Vertical alternates popup',
                  _verticalAlternates,
                  (v) => setState(() => _verticalAlternates = v),
                ),
                _subhead('Theme'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final name in const [
                      'Material Auto',
                      'Dynamic Seed',
                      'App Colors',
                      'iOS Light',
                      'iOS Dark',
                      'Material Light',
                      'Material Dark',
                      'Windows Light',
                      'Windows Dark',
                    ])
                      ChoiceChip(
                        label: Text(name),
                        selected: _themeKey == name,
                        onSelected: (_) => setState(() {
                          _themeKey = name;
                          _pickedTheme = null;
                        }),
                      ),
                  ],
                ),
                if (_themeKey == 'Dynamic Seed') ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final color in const [
                        Color(0xFF00695C),
                        Color(0xFF6750A4),
                        Color(0xFFB3261E),
                        Color(0xFF0B57D0),
                        Color(0xFFE65100),
                      ])
                        InkWell(
                          onTap: () => setState(() => _seedColor = color),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: _seedColor == color
                                  ? Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_keyboardVisible)
          LayeredKeyboard(
            controller: _keyboardController,
            theme: resolvedTheme,
            strings: _language.strings,
            iconResolver: _iconResolver,
            textInputAction: _textInputAction,
            spacebarLabel: _language.nativeName ?? _language.name,
            // Shorter keymaps keep this height, and 5-row ones grow.
            sizing: const KeyboardSizing.stretched(bodyUnits: 4),
            toolbar: _buildToolbar(),
            panels: _buildPanels(),
            suggestionProvider: _suggestionProvider,
            suggestionTarget: _suggestionTarget,
            behavior: KeyboardBehavior(
              showKeyHints: _showKeyHints,
              alternatePopupOrientation: _verticalAlternates
                  ? AlternatePopupOrientation.vertical
                  : AlternatePopupOrientation.horizontal,
              enableAlternateSlide: _alternateSlide,
              enableSpacebarTrackpad: _spacebarTrackpad,
              enableKeyPressAnimation: _pressAnimation,
            ),
            feedback: _feedback,
            footer: KeyboardFooter.forPlatform(defaultTargetPlatform),
          )
        else
          SizedBox(
            height: 48,
            child: Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _keyboardVisible = true),
                icon: const Icon(Icons.keyboard_outlined),
                label: const Text('Show keyboard'),
              ),
            ),
          ),
      ],
    );
  }
}
