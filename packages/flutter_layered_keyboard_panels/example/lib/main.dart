import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the panels example.
///
/// A keyboard with the emoji and clipboard panels registered, opened
/// from its toolbar. Both controllers keep their lists in an
/// [InMemoryKeyboardDataStore] here; in a real app that store would
/// persist between runs.
void main() => runApp(const ExampleApp());

/// The example app: a [LayeredKeyboardInput] with two panels.
class ExampleApp extends StatefulWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final InMemoryKeyboardDataStore _store = InMemoryKeyboardDataStore();

  /// What the keyboard cuts or copies, kept for the clipboard panel.
  late final ClipboardPanelController _clipboard = ClipboardPanelController(
    store: _store,
  );

  /// The emoji panel's recent emoji, kept across keyboards.
  late final EmojiPanelController _emoji = EmojiPanelController(store: _store);

  /// The panels the keyboard can open, kept out of `build` so their
  /// state outlives one keyboard.
  late final Map<String, KeyboardPanel> _panels = {
    ...EmojiPanel.panels(controller: _emoji),
    ...ClipboardPanel.panels(controller: _clipboard),
  };

  /// The keymap, with the emoji key beside the spacebar.
  static final Keymap _keymap = UsEnKeymap.build(hasEmojiKey: true);

  @override
  void initState() {
    super.initState();
    _clipboard.add('Saved note from the example');
  }

  @override
  void dispose() {
    _clipboard.dispose();
    _emoji.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Panels example',
      builder: (context, child) => LayeredKeyboardInput(
        resolveKeymap: (_, _) => _keymap,
        clipboardHistory: _clipboard,
        panels: _panels,
        toolbar: const KeyboardToolbar(
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Emoji',
              icon: KeyboardIcons.sentimentSatisfied,
              action: KeyboardAction.openPanel(KeyboardPanelIds.emoji),
            ),
            KeyboardToolbarItem(
              semanticLabel: 'Clipboard',
              icon: KeyboardIcons.assignment,
              action: KeyboardAction.openPanel(KeyboardPanelIds.clipboard),
            ),
          ],
        ),
        child: child!,
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('Panels example')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: TextField(
            decoration: InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Type, select and copy — then open the clipboard',
            ),
          ),
        ),
      ),
    );
  }
}
