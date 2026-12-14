import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:material_ui/material_ui.dart';

/// A [KeyboardDataStore] a host writes itself, kept only in memory and
/// shouting everything it holds, so this page can show what the panels
/// persist.
///
/// A real app swaps the map for `shared_preferences` (or any storage)
/// without touching the wiring around it: the panels only ever see the
/// [KeyboardDataStore] interface. Seeded with one recent emoji, so the
/// store's load path is visible before anything is tapped.
class VisibleKeyboardDataStore extends ChangeNotifier
    implements KeyboardDataStore {
  /// Creates the store, seeded with a recent rocket emoji.
  VisibleKeyboardDataStore() {
    _values[EmojiPanelController.storeKey] = <String>['🚀'];
  }

  final Map<String, List<String>> _values = <String, List<String>>{};

  /// What is stored right now, by key.
  Map<String, List<String>> get snapshot =>
      Map<String, List<String>>.unmodifiable(<String, List<String>>{
        for (final MapEntry<String, List<String>> entry in _values.entries)
          entry.key: List<String>.unmodifiable(entry.value),
      });

  @override
  Future<List<String>?> read(String key) async {
    final List<String>? values = _values[key];
    return values == null ? null : List<String>.of(values);
  }

  @override
  Future<void> write(String key, List<String> values) async {
    _values[key] = List<String>.of(values);
    notifyListeners();
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
    notifyListeners();
  }
}

/// The host's own [ClipboardHistory]: what the keyboard cuts or copies,
/// remembered where the host can see it, and forwarded to the clipboard
/// panel's controller, which shows and persists it.
///
/// The composer only knows this interface — `InputComposer(
/// clipboardHistory: ...)` — so a host keeps its own history (and shows
/// it, here) while the panel keeps the copy it displays.
class HostClipboardHistory extends ChangeNotifier implements ClipboardHistory {
  /// Creates the history, forwarding kept texts to [panel].
  HostClipboardHistory(this._panel);

  final ClipboardPanelController _panel;
  final List<String> _texts = <String>[];

  /// The texts kept so far, newest first.
  List<String> get texts => List<String>.unmodifiable(_texts);

  @override
  void add(String text) {
    _texts.remove(text);
    _texts.insert(0, text);
    _panel.add(text);
    notifyListeners();
  }
}

/// A page showing how a host wires the panel and persistence seams:
/// panel controllers over a [KeyboardDataStore], a host
/// [ClipboardHistory] on the composer, and a panel map on the keyboard.
class PanelsPersistenceExample extends StatefulWidget {
  /// Creates the panels and persistence page.
  const PanelsPersistenceExample({super.key});

  @override
  State<PanelsPersistenceExample> createState() =>
      _PanelsPersistenceExampleState();
}

class _PanelsPersistenceExampleState extends State<PanelsPersistenceExample> {
  // The wiring, kept out of `build` so panel state outlives one frame:
  // one store feeds both controllers, the host history forwards to the
  // clipboard panel's controller, and the composer keeps through it.
  final VisibleKeyboardDataStore _store = VisibleKeyboardDataStore();
  late final ClipboardPanelController _clipboardPanel =
      ClipboardPanelController(store: _store);
  late final EmojiPanelController _emojiPanel = EmojiPanelController(
    store: _store,
  );
  late final HostClipboardHistory _clipboardHistory = HostClipboardHistory(
    _clipboardPanel,
  );
  late final InputComposer _composer = InputComposer(
    clipboardHistory: _clipboardHistory,
  );
  late final Map<String, KeyboardPanel> _panels = <String, KeyboardPanel>{
    ...EmojiPanel.panels(controller: _emojiPanel),
    ...ClipboardPanel.panels(controller: _clipboardPanel),
  };
  final TextEditingController _text = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'Panels field');
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focusNode,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    // The emoji key beside the spacebar opens the emoji panel.
    keymap: UsEnKeymap.build(hasEmojiKey: true),
  );

  @override
  void initState() {
    super.initState();
    _controller.attachTarget(_target, composer: _composer);
  }

  @override
  void dispose() {
    _controller.dispose();
    _target.dispose();
    _composer.dispose();
    _clipboardHistory.dispose();
    _emojiPanel.dispose();
    _clipboardPanel.dispose();
    _store.dispose();
    _text.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Widget _storeReadout() {
    return ListenableBuilder(
      listenable: _store,
      builder: (BuildContext context, Widget? child) {
        final Map<String, List<String>> snapshot = _store.snapshot;
        final List<String> lines = <String>[
          for (final MapEntry<String, List<String>> entry in snapshot.entries)
            '${entry.key}: ${entry.value.join(' ')}',
        ];
        return Text(
          lines.isEmpty ? 'The store is empty.' : lines.join('\n'),
          key: const Key('panels-store'),
          style: Theme.of(context).textTheme.bodySmall,
        );
      },
    );
  }

  Widget _historyReadout() {
    return ListenableBuilder(
      listenable: _clipboardHistory,
      builder: (BuildContext context, Widget? child) {
        final List<String> texts = _clipboardHistory.texts;
        return Text(
          texts.isEmpty
              ? 'Nothing copied yet — select text, then tap Copy above.'
              : texts.join('\n'),
          key: const Key('panels-history'),
          style: Theme.of(context).textTheme.bodySmall,
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Panels and persistence',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  'Open the emoji and clipboard panels from the toolbar '
                  '(or the emoji key): pick an emoji, type, select the '
                  'text and tap Copy. Everything the panels keep lands '
                  'in the host store and history below, live.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('panels-field'),
                  controller: _text,
                  focusNode: _focusNode,
                  autofocus: true,
                  keyboardType: TextInputType.none,
                  decoration: const InputDecoration(
                    labelText: 'Typed with the panels keyboard',
                    border: OutlineInputBorder(),
                  ),
                ),
                _sectionTitle('Host clipboard history'),
                _historyReadout(),
                _sectionTitle('Visible KeyboardDataStore'),
                _storeReadout(),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: Theme.of(context).brightness == Brightness.dark
              ? KeyboardTheme.materialDark
              : KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
          panels: _panels,
          toolbar: KeyboardToolbar(
            items: <KeyboardToolbarItem>[
              const KeyboardToolbarItem(
                semanticLabel: 'Emoji',
                icon: KeyboardIcons.sentimentSatisfied,
                action: KeyboardAction.openPanel(KeyboardPanelIds.emoji),
              ),
              const KeyboardToolbarItem(
                semanticLabel: 'Clipboard',
                icon: KeyboardIcons.assignment,
                action: KeyboardAction.openPanel(KeyboardPanelIds.clipboard),
              ),
              const KeyboardToolbarItem(
                semanticLabel: 'Copy',
                icon: KeyboardIcons.contentCopy,
                action: KeyboardAction.copy(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
