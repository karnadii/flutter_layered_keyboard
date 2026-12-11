import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'fields_example.dart';
import 'gamepad_example.dart';
import 'host_typing_example.dart';
import 'in_memory_suggestion_provider.dart';
import 'keypad_example.dart';
import 'fireflies_example.dart';
import 'letters_keymap.dart';
import 'math_example.dart';
import 'pointing_stick_example.dart';
import 'radial_menu_example.dart';
import 'scroll_strip_example.dart';
import 'touchpad_example.dart';
import 'tv_example.dart';
import 'devices_example.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The keyboard's footer sits beside the home indicator, as that of a device
  // keyboard does, so the app has to draw behind the system bars.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  runApp(const MyApp());
}

/// The example app for `flutter_layered_keyboard`.
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;
  final AppKeyboardSettings _keyboardSettings = AppKeyboardSettings();

  @override
  void dispose() {
    _keyboardSettings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Layered keyboard example',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          systemNavigationBarColor: Color(0x00000000),
          systemNavigationBarContrastEnforced: false,
        ),
        child: AppKeyboard(settings: _keyboardSettings, child: child!),
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: KeyboardShowcaseHome(
        keyboardSettings: _keyboardSettings,
        themeMode: _themeMode,
        onToggleThemeMode: () {
          setState(() {
            _themeMode = _themeMode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark;
          });
        },
      ),
    );
  }
}

/// Tabs for ordinary text fields, typing into one with your own wiring, ZMK-style layers, a math keyboard and
/// D-pad navigation.
class KeyboardShowcaseHome extends StatefulWidget {
  const KeyboardShowcaseHome({
    super.key,
    required this.themeMode,
    required this.onToggleThemeMode,
    required this.keyboardSettings,
  });

  final ThemeMode themeMode;
  final VoidCallback onToggleThemeMode;
  final AppKeyboardSettings keyboardSettings;

  @override
  State<KeyboardShowcaseHome> createState() => _KeyboardShowcaseHomeState();
}

class _KeyboardShowcaseHomeState extends State<KeyboardShowcaseHome> {
  int _pageIndex = 0;

  late final List<_ShowcasePage> _pages = [
    _ShowcasePage(
      label: 'Fields',
      icon: Icons.edit_note,
      builder: (_) => FieldsExampleView(settings: widget.keyboardSettings),
    ),
    _ShowcasePage(
      label: 'Typing',
      icon: Icons.keyboard_alt_outlined,
      builder: (_) => const _TypingTab(),
    ),
    _ShowcasePage(
      label: 'Layers',
      icon: Icons.layers_outlined,
      builder: (_) => const _LayersTab(),
    ),
    _ShowcasePage(
      label: 'Phone keypad',
      icon: Icons.dialpad,
      builder: (_) => const PhoneKeypadExample(),
    ),
    _ShowcasePage(
      label: 'Math',
      icon: Icons.functions,
      builder: (_) => const MathExampleView(),
    ),
    _ShowcasePage(
      label: 'Gamepad',
      icon: Icons.sports_esports,
      builder: (_) => const GamepadExample(),
    ),
    _ShowcasePage(
      label: 'D-pad',
      icon: Icons.tv_outlined,
      builder: (_) => const TVExampleView(),
    ),
    _ShowcasePage(
      label: 'Numpad',
      icon: Icons.dialpad_outlined,
      builder: (_) => const ScrollStripExampleView(),
    ),
    _ShowcasePage(
      label: 'Devices',
      icon: Icons.usb_outlined,
      builder: (_) => const DevicesExample(),
    ),
    _ShowcasePage(
      label: 'Touchpad',
      icon: Icons.touch_app_outlined,
      builder: (_) => const TouchpadExample(),
    ),
    _ShowcasePage(
      label: 'Pointing stick',
      icon: Icons.gps_fixed,
      builder: (_) => const PointingStickExample(),
    ),
    _ShowcasePage(
      label: 'Fireflies',
      icon: Icons.auto_awesome,
      builder: (_) => const FirefliesExample(),
    ),
    _ShowcasePage(
      label: 'Radial menu',
      icon: Icons.donut_large,
      builder: (_) => const RadialMenuExample(),
    ),
    _ShowcasePage(
      label: 'PC typing',
      icon: Icons.computer,
      builder: (_) => const HostTypingExample(),
    ),
  ];

  void _select(int index) {
    // The fields and phone keypad pages use the app-wide keyboard.
    final label = _pages[index].label;
    widget.keyboardSettings.isFieldsTabOpen =
        label == 'Fields' || label == 'Phone keypad';
    setState(() => _pageIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final page = _pages[_pageIndex.clamp(0, _pages.length - 1)];
    // A bottom bar stops scaling after a handful of pages, so the pages move
    // to a side rail on wide screens and a drawer on narrow ones.
    final isWide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Layered Keyboard'),
        actions: [
          IconButton(
            onPressed: widget.onToggleThemeMode,
            tooltip: 'Toggle light and dark mode',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      drawer: isWide
          ? null
          : Drawer(
              child: _PageList(
                pages: _pages,
                selectedIndex: _pageIndex,
                closeDrawerFirst: true,
                onSelected: _select,
              ),
            ),
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 220,
                  child: _PageList(
                    pages: _pages,
                    selectedIndex: _pageIndex,
                    onSelected: _select,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: Builder(builder: page.builder)),
              ],
            )
          : Builder(builder: page.builder),
    );
  }
}

/// One page of the showcase and its navigation entry.
class _ShowcasePage {
  const _ShowcasePage({
    required this.label,
    required this.icon,
    required this.builder,
  });

  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}

/// The page list shared by the wide rail and the narrow drawer.
class _PageList extends StatelessWidget {
  const _PageList({
    required this.pages,
    required this.selectedIndex,
    required this.onSelected,
    this.closeDrawerFirst = false,
  });

  final List<_ShowcasePage> pages;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool closeDrawerFirst;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'Examples',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (var i = 0; i < pages.length; i++)
          ListTile(
            leading: Icon(pages[i].icon),
            title: Text(pages[i].label),
            selected: i == selectedIndex,
            onTap: () {
              if (closeDrawerFirst) Navigator.pop(context);
              onSelected(i);
            },
          ),
      ],
    );
  }
}

class _TypingTab extends StatefulWidget {
  const _TypingTab();

  @override
  State<_TypingTab> createState() => _TypingTabState();
}

class _TypingTabState extends State<_TypingTab> {
  final TextEditingController _textController = TextEditingController();
  final UndoHistoryController _undoController = UndoHistoryController();
  final InMemorySuggestionProvider _suggestionProvider =
      InMemorySuggestionProvider();
  final ClipboardPanelController _clipboardController =
      ClipboardPanelController();
  late final Map<String, KeyboardPanel> _clipboardPanels = {
    ...ClipboardPanel.panels(controller: _clipboardController),
    ...TextEditingPanel.panels(),
    ...MenuPanel.panels(),
  };
  late final TextEditingControllerTarget _suggestionTarget =
      TextEditingControllerTarget(_textController);
  late TextInputHandler _handler;
  late final LayeredKeyboardController _keyboardController;

  /// The letters keymap, with a stick when [_stickPlacement] has one.
  ///
  /// It is kept because the toolbar compares keymaps to find its selected tab.
  KeyboardKeymap _lettersKeymap = lettersKeymap();
  PointingStickPlacement? _stickPlacement = PointingStickPlacement.ghvb;
  bool _hasEditMenu = true;
  bool _isStickAKey = false;
  double _stickSize = UsEnKeymap.defaultPointingStickSize;

  void _setPointingStickKey() {
    setState(() {
      _isStickAKey = true;
      _stickPlacement = null;
      _lettersKeymap = UsEnKeymap.withPointingStickKey();
      _keyboardController.keymap = _lettersKeymap;
    });
  }

  void _setPointingStick(PointingStickPlacement? placement, double size) {
    setState(() {
      _isStickAKey = false;
      _stickPlacement = placement;
      _stickSize = size;
      _lettersKeymap = lettersKeymap(
        stick: placement,
        stickSize: size,
        hasEditMenu: _hasEditMenu,
      );
      _keyboardController.keymap = _lettersKeymap;
    });
  }

  bool _listening = false;
  String _themeKey = 'Gboard Auto';
  Color _seedColor = const Color(0xFF00695C);
  TextInputAction _textInputAction = TextInputAction.newline;
  TextCapitalization _capitalization = TextCapitalization.sentences;
  bool _doubleSpacePeriod = true;
  bool _autoReturnOnSpace = true;
  bool _showModifierBar = false;
  bool _showKeyHints = true;
  bool _spacebarTrackpad = true;
  bool _verticalAlternates = false;
  bool _alternateSlide = true;
  KeyboardFeedbackSettings _feedbackSettings = const KeyboardFeedbackSettings(
    enableSounds: true,
  );
  bool _pressAnimation = true;
  String _lastEventLabel = 'Tap a key or slide on the spacebar';

  @override
  void initState() {
    super.initState();
    _handler = TextInputHandler(
      enableDoubleSpacePeriod: _doubleSpacePeriod,
      clipboard: _clipboardController,
    );
    _keyboardController = LayeredKeyboardController(
      keymap: _lettersKeymap,
      returnToDefaultLayerOnSpace: _autoReturnOnSpace,
      onKeyEvent: _handleKeyEvent,
    );
    _syncShift();
  }

  void _syncShift() => _handler.syncAutoCapitalization(
    _keyboardController,
    _textController.value,
    textCapitalization: _capitalization,
  );

  void _handleKeyEvent(LayeredKeyboardEvent event) {
    _handler.applyAndCapitalize(
      _textController,
      _keyboardController,
      event,
      textCapitalization: _capitalization,
      undoController: _undoController,
    );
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
    _handler.dispose();
    _clipboardController.dispose();
    _keyboardController.dispose();
    _suggestionTarget.dispose();
    _textController.dispose();
    _undoController.dispose();
    super.dispose();
  }

  KeyboardTheme? _resolveTheme(Brightness brightness) {
    return switch (_themeKey) {
      'Gboard Auto' =>
        brightness == Brightness.dark
            ? KeyboardThemes.gboardDark
            : KeyboardThemes.gboardLight,
      'Gboard Light' => KeyboardThemes.gboardLight,
      'Gboard Dark' => KeyboardThemes.gboardDark,
      'iOS Light' => KeyboardThemes.iosLight,
      'iOS Dark' => KeyboardThemes.iosDark,
      'Material Light' => KeyboardThemes.materialLight,
      'Material Dark' => KeyboardThemes.materialDark,
      'Windows Light' => KeyboardThemes.windowsLight,
      'Windows Dark' => KeyboardThemes.windowsDark,
      'Dynamic Seed' => KeyboardTheme.fromSeed(
        seedColor: _seedColor,
        brightness: brightness,
      ),
      _ => null,
    };
  }

  /// Keymap tabs, undo, redo and a voice button that records nothing.
  Widget _buildToolbar() {
    return ValueListenableBuilder<UndoHistoryValue>(
      valueListenable: _undoController,
      builder: (context, history, _) => KeyboardToolbar(
        tabs: [
          KeyboardToolbarTab.keymap(_lettersKeymap, label: 'ABC'),
          KeyboardToolbarTab.keymap(
            ProgrammerKeymap.defaultKeymap,
            label: 'Code',
          ),
          KeyboardToolbarTab.keymap(NumericKeymap.defaultKeymap, label: '123'),
          KeyboardToolbarTab.keymap(
            CalculatorKeymap.defaultKeymap,
            icon: Icons.calculate_outlined,
            semanticLabel: 'Calculator',
          ),
          KeyboardToolbarTab.keymap(
            NavigationKeymap.defaultKeymap,
            icon: Icons.open_with,
            semanticLabel: 'Navigation',
          ),
        ],
        items: [
          const KeyboardToolbarItem(
            semanticLabel: 'Menu',
            icon: KeyboardIcons.gridView,
            fill: 1,
            action: KeyboardAction.openPanel(MenuPanel.defaultPanelId),
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Undo',
            icon: KeyboardIcons.undo,
            action: const KeyboardAction.undo(),
            enabled: history.canUndo,
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Redo',
            icon: KeyboardIcons.redo,
            action: const KeyboardAction.redo(),
            enabled: history.canRedo,
          ),
          const KeyboardToolbarItem(
            semanticLabel: 'Clipboard',
            icon: KeyboardIcons.assignment,
            action: KeyboardAction.openPanel(ClipboardPanel.defaultPanelId),
          ),
          KeyboardToolbarItem.privateMode(_keyboardController),
          const KeyboardToolbarItem(
            semanticLabel: 'Text editing',
            icon: KeyboardIcons.textFields,
            action: KeyboardAction.openPanel(TextEditingPanel.defaultPanelId),
          ),
          KeyboardToolbarItem(
            semanticLabel: 'Voice input',
            icon: KeyboardIcons.mic,
            selected: _listening,
            isProminent: true,
            // Speech recognition belongs to the app, so this only toggles.
            onPressed: () => setState(() {
              _listening = !_listening;
              _lastEventLabel = _listening
                  ? 'Listening (connect a speech recognizer here)'
                  : 'Voice input stopped';
            }),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final resolvedTheme = _resolveTheme(brightness);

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
                  undoController: _undoController,
                  autofocus: true,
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
                const SizedBox(height: 16),
                Text('Theme', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final name in const [
                      'Gboard Auto',
                      'Dynamic Seed',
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
                        onSelected: (_) => setState(() => _themeKey = name),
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
                const SizedBox(height: 14),
                Text(
                  'Pointing stick between the letters',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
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
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Edit menu between the letters'),
                  subtitle: const Text('Needs a free corner beside the stick'),
                  value: _hasEditMenu,
                  onChanged: _isStickAKey
                      ? null
                      : (value) {
                          _hasEditMenu = value;
                          _setPointingStick(_stickPlacement, _stickSize);
                        },
                ),
                const SizedBox(height: 14),
                Text(
                  'Enter key',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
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
                const SizedBox(height: 10),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Capitalize sentences'),
                  value: _capitalization == TextCapitalization.sentences,
                  onChanged: (v) {
                    setState(() {
                      _capitalization = v
                          ? TextCapitalization.sentences
                          : TextCapitalization.none;
                    });
                    _syncShift();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Double space types a period'),
                  value: _doubleSpacePeriod,
                  onChanged: (v) {
                    setState(() {
                      _doubleSpacePeriod = v;
                      _handler.dispose();
                      _handler = TextInputHandler(
                        enableDoubleSpacePeriod: v,
                        clipboard: _clipboardController,
                      );
                    });
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Space returns to letters'),
                  value: _autoReturnOnSpace,
                  onChanged: (v) {
                    setState(() {
                      _autoReturnOnSpace = v;
                      _keyboardController.returnToDefaultLayerOnSpace = v;
                    });
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Modifier and layer bar'),
                  value: _showModifierBar,
                  onChanged: (v) => setState(() => _showModifierBar = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Key hints'),
                  value: _showKeyHints,
                  onChanged: (v) => setState(() => _showKeyHints = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Vertical alternates popup'),
                  value: _verticalAlternates,
                  onChanged: (v) => setState(() => _verticalAlternates = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Slide down for the first alternate'),
                  value: _alternateSlide,
                  onChanged: (v) => setState(() => _alternateSlide = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Slide on the spacebar to move the cursor'),
                  value: _spacebarTrackpad,
                  onChanged: (v) => setState(() => _spacebarTrackpad = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Haptics'),
                  value: _feedbackSettings.enableHaptics,
                  onChanged: (v) => setState(
                    () => _feedbackSettings = _feedbackSettings.copyWith(
                      enableHaptics: v,
                    ),
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Click sounds'),
                  value: _feedbackSettings.enableSounds,
                  onChanged: (v) => setState(
                    () => _feedbackSettings = _feedbackSettings.copyWith(
                      enableSounds: v,
                    ),
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sensor feedback'),
                  value: _feedbackSettings.enableSensorFeedback,
                  onChanged: (v) => setState(
                    () => _feedbackSettings = _feedbackSettings.copyWith(
                      enableSensorFeedback: v,
                    ),
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Key press animation'),
                  value: _pressAnimation,
                  onChanged: (v) => setState(() => _pressAnimation = v),
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _keyboardController,
          theme: resolvedTheme,
          textInputAction: _textInputAction,
          spacebarLabel: 'English',
          // Shorter keymaps keep this height, and 5-row ones grow.
          bodyUnits: 4,
          toolbar: _buildToolbar(),
          panels: _clipboardPanels,
          suggestionProvider: _suggestionProvider,
          suggestionTarget: _suggestionTarget,
          modifierBar: _showModifierBar
              ? const ModifierIndicatorBar(showActiveLayers: true)
              : null,
          showKeyHints: _showKeyHints,
          alternatePopupOrientation: _verticalAlternates
              ? AlternatePopupOrientation.vertical
              : AlternatePopupOrientation.horizontal,
          enableAlternateSlide: _alternateSlide,
          enableSpacebarTrackpad: _spacebarTrackpad,
          enableKeyPressAnimation: _pressAnimation,
          feedback: _feedbackSettings.toFeedback(),
        ),
      ],
    );
  }
}

class _LayersTab extends StatefulWidget {
  const _LayersTab();

  @override
  State<_LayersTab> createState() => _LayersTabState();
}

class _LayersTabState extends State<_LayersTab> {
  final TextEditingController _codeController = TextEditingController(
    text: 'void main() {\n  \n}',
  );
  final TextInputHandler _handler = TextInputHandler(
    useSpacesForTab: true,
    tabSize: 2,
  );
  late final LayeredKeyboardController _controller;

  @override
  void initState() {
    super.initState();
    _codeController.selection = const TextSelection.collapsed(offset: 16);
    _controller = LayeredKeyboardController(
      keymap: ProgrammerKeymap.defaultKeymap,
      onKeyEvent: (event) =>
          _handler.applyEventToController(_codeController, event),
    );
  }

  @override
  void dispose() {
    _handler.dispose();
    _controller.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = KeyboardTheme.fromSeed(
      seedColor: colorScheme.primary,
      brightness: colorScheme.brightness,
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
                  controller: _codeController,
                  autofocus: true,
                  onTapOutside: (_) {},
                  keyboardType: TextInputType.none,
                  showCursor: true,
                  minLines: 4,
                  maxLines: 6,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 15),
                  decoration: InputDecoration(
                    labelText: 'Code (ProgrammerKeymap)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) {
                    final stack = _controller.activeLayerNames;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Active layers, bottom to top',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                TextButton(
                                  onPressed: _controller.resetLayers,
                                  child: const Text('Reset'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (var i = 0; i < stack.length; i++)
                                  Chip(
                                    label: Text(
                                      i == stack.length - 1
                                          ? '${stack[i]} (top)'
                                          : stack[i],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tap 123 to toggle "lower" and SYM for one key of '
                              '"raise", or hold Space for "raise". With both on, '
                              'the conditional layer "adjust" appears.',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: theme,
          spacebarLabel: 'HOLD FOR NAV',
          modifierBar: const ModifierIndicatorBar(showActiveLayers: true),
        ),
      ],
    );
  }
}
