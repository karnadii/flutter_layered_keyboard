import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'fields_example.dart';
import 'in_memory_suggestion_provider.dart';
import 'math_example.dart';
import 'scroll_strip_example.dart';
import 'tv_example.dart';

void main() {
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
      builder: (context, child) =>
          AppKeyboard(settings: _keyboardSettings, child: child!),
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
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
      body: switch (_tabIndex) {
        0 => FieldsExampleView(settings: widget.keyboardSettings),
        1 => const _TypingTab(),
        2 => const _LayersTab(),
        3 => const MathExampleView(),
        4 => const _GamepadTab(),
        5 => const TVExampleView(),
        _ => const ScrollStripExampleView(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) {
          widget.keyboardSettings.isFieldsTabOpen = idx == 0;
          setState(() => _tabIndex = idx);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.edit_note), label: 'Fields'),
          NavigationDestination(
            icon: Icon(Icons.keyboard_alt_outlined),
            selectedIcon: Icon(Icons.keyboard_alt),
            label: 'Typing',
          ),
          NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers),
            label: 'Layers',
          ),
          NavigationDestination(icon: Icon(Icons.functions), label: 'Math'),
          NavigationDestination(
            icon: Icon(Icons.sports_esports),
            label: 'Gamepad',
          ),
          NavigationDestination(
            icon: Icon(Icons.tv_outlined),
            selectedIcon: Icon(Icons.tv),
            label: 'D-pad',
          ),
          NavigationDestination(
            icon: Icon(Icons.dialpad_outlined),
            selectedIcon: Icon(Icons.dialpad),
            label: 'Numpad',
          ),
        ],
      ),
    );
  }
}

/// The default haptics, plus the system click.
class _ClickFeedback implements KeyboardFeedback {
  const _ClickFeedback();

  @override
  void perform(KeyboardFeedbackType type, KeyBinding key) {
    const KeyboardHapticFeedback().perform(type, key);
    if (type == KeyboardFeedbackType.press) {
      SystemSound.play(SystemSoundType.click);
    }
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
  late final TextEditingControllerTarget _suggestionTarget =
      TextEditingControllerTarget(_textController);
  late TextInputHandler _handler;
  late final LayeredKeyboardController _keyboardController;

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
  bool _feedback = true;
  bool _pressAnimation = false;
  String _lastEventLabel = 'Tap a key or slide on the spacebar';

  @override
  void initState() {
    super.initState();
    _handler = TextInputHandler(enableDoubleSpacePeriod: _doubleSpacePeriod);
    _keyboardController = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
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
          KeyboardToolbarTab.keymap(UsEnKeymap.defaultKeymap, label: 'ABC'),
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
          KeyboardToolbarItem(
            semanticLabel: 'Voice input',
            icon: KeyboardIcons.mic,
            selected: _listening,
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
                      _handler = TextInputHandler(enableDoubleSpacePeriod: v);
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
                  title: const Text('Haptics and click sound'),
                  value: _feedback,
                  onChanged: (v) => setState(() => _feedback = v),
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
          // Holds one height across 4-row and 5-row keymaps.
          bodyUnits: 4,
          toolbar: _buildToolbar(),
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
          feedback: _feedback ? const _ClickFeedback() : KeyboardFeedback.none,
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

const _gamepadLayout = KeyboardLayout(
  'gamepad',
  CanvasNode(
    width: 8,
    height: 6,
    children: [
      // Shoulder buttons along the top.
      PlacedChild(
        KeySlot(KeyId('l1'), shape: KeyShape.stadium()),
        x: 0.3,
        y: 0.4,
        width: 3,
        height: 0.8,
      ),
      PlacedChild(
        KeySlot(KeyId('r1'), shape: KeyShape.stadium()),
        x: 4.7,
        y: 0.4,
        width: 3,
        height: 0.8,
      ),
      // A Steam-style trackpad between the shoulders and the buttons.
      PlacedChild(
        RegionSlot('trackpad', shape: KeyShape.roundedRectangle(radius: 0.12)),
        x: 3.0,
        y: 1.4,
        width: 2.0,
        height: 1.2,
      ),
      // A joystick above the D-pad.
      PlacedChild(
        RegionSlot('joystick', shape: KeyShape.ellipse()),
        x: 0.3,
        y: 1.3,
        width: 2.4,
        height: 1.0,
      ),
      // D-pad region on the left.
      PlacedChild(
        RegionSlot('dpad', shape: KeyShape.roundedRectangle(radius: 0.12)),
        x: 0.2,
        y: 2.4,
        width: 3,
        height: 3,
      ),
      // Start and Select pills between the clusters.
      PlacedChild(
        KeySlot(KeyId('select'), shape: KeyShape.stadium()),
        x: 3.55,
        y: 3,
        width: 0.9,
        height: 0.6,
      ),
      PlacedChild(
        KeySlot(KeyId('start'), shape: KeyShape.stadium()),
        x: 3.55,
        y: 4,
        width: 0.9,
        height: 0.6,
      ),
      // A radial edit menu under the Start and Select pills.
      PlacedChild(
        RegionSlot('radial', shape: KeyShape.roundedRectangle(radius: 0.2)),
        x: 3.3,
        y: 4.9,
        width: 1.4,
        height: 0.7,
      ),
      // Face buttons in a diamond on the right.
      PlacedChild(
        KeySlot(KeyId('y'), shape: KeyShape.ellipse()),
        x: 6,
        y: 2.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('x'), shape: KeyShape.ellipse()),
        x: 5,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('b'), shape: KeyShape.ellipse()),
        x: 7,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('a'), shape: KeyShape.ellipse()),
        x: 6,
        y: 4.4,
        width: 1,
        height: 1,
      ),
    ],
  ),
);

final _gamepadKeymap = KeyboardKeymap(
  name: 'gamepad',
  defaultLayerName: 'default',
  layouts: const {'gamepad': _gamepadLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'gamepad',
      bindings: {
        const KeyId('l1'): KeyBinding.char('q', label: 'L1'),
        const KeyId('r1'): KeyBinding.char('e', label: 'R1'),
        const KeyId('y'): KeyBinding.char('y', label: 'Y'),
        const KeyId('x'): KeyBinding.char('x', label: 'X'),
        const KeyId('b'): KeyBinding.char('b', label: 'B'),
        const KeyId('a'): KeyBinding.char('a', label: 'A'),
        const KeyId('select'): KeyBinding.char(
          ' ',
          label: 'SELECT',
          role: KeyRole.primary,
        ),
        const KeyId('start'): KeyBinding.char(
          ' ',
          label: 'START',
          role: KeyRole.primary,
        ),
      },
      regions: const {
        'trackpad': TrackpadRegion(semanticLabel: 'Touch pad'),
        'joystick': JoystickRegion(semanticLabel: 'Stick'),
        'dpad': DPadRegion(
          centerAction: KeyboardAction.enter(),
          semanticLabel: 'Direction pad',
        ),
        'radial': RadialMenuRegion(
          semanticLabel: 'Edit actions',
          items: [
            RadialMenuItem(
              action: KeyboardAction.custom('copy'),
              label: 'Copy',
            ),
            RadialMenuItem(
              action: KeyboardAction.custom('paste'),
              label: 'Paste',
            ),
            RadialMenuItem(
              action: KeyboardAction.custom('selectAll'),
              label: 'Select all',
            ),
            RadialMenuItem(
              action: KeyboardAction.custom('undo'),
              label: 'Undo',
            ),
          ],
        ),
      },
    ),
  },
);

/// A gamepad of a D-pad region, a joystick, round face buttons and pill
/// Start/Select, placed freely on a canvas.
class _GamepadTab extends StatefulWidget {
  const _GamepadTab();

  @override
  State<_GamepadTab> createState() => _GamepadTabState();
}

class _GamepadTabState extends State<_GamepadTab> {
  final ValueNotifier<String> _last = ValueNotifier('Press a face button');
  final ValueNotifier<Offset> _stickVector = ValueNotifier(Offset.zero);
  late final LayeredKeyboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LayeredKeyboardController(
      keymap: _gamepadKeymap,
      onKeyEvent: (event) {
        if (event.type != LayeredKeyboardEventType.keyTap) return;
        _last.value = event.key.label ?? 'Button';
      },
    );
    _controller.addRegionEventListener(_onRegionEvent);
  }

  /// Shows what the regions report, so their events are visible.
  void _onRegionEvent(KeyboardRegionEvent event) {
    if (event case JoystickMoveEvent(:final vector)) {
      _stickVector.value = vector;
    }
    _last.value = switch (event) {
      RegionTouchStartEvent() => 'Touch',
      RegionTouchEndEvent() => 'Touch ended',
      TrackpadMoveEvent(:final delta) =>
        'Move ${delta.dx.toStringAsFixed(0)}, ${delta.dy.toStringAsFixed(0)}',
      TrackpadScrollEvent(:final delta) =>
        'Scroll ${delta.dx.toStringAsFixed(0)}, ${delta.dy.toStringAsFixed(0)}',
      TrackpadTapEvent() => 'Tap',
      TrackpadTwoFingerTapEvent() => 'Two-finger tap',
      JoystickMoveEvent(:final vector) =>
        'Stick ${vector.dx.toStringAsFixed(2)}, '
            '${vector.dy.toStringAsFixed(2)}',
    };
  }

  @override
  void dispose() {
    _controller.removeRegionEventListener(_onRegionEvent);
    _controller.dispose();
    _last.dispose();
    _stickVector.dispose();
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
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<String>(
                  valueListenable: _last,
                  builder: (context, value, _) => Text(
                    value,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<Offset>(
                  valueListenable: _stickVector,
                  builder: (context, vector, _) => Text(
                    'Stick ${vector.dx.toStringAsFixed(2)}, '
                    '${vector.dy.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: 320,
            height: 320,
            child: LayeredKeyboard(
              controller: _controller,
              theme: theme,
              height: 320,
              shapeHitPolicy: KeyShapeHitPolicy.nearest,
            ),
          ),
        ),
      ],
    );
  }
}
