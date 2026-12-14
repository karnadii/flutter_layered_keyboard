import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The tap-dance and mod-morph keymap.
///
/// The first key is a [TapDanceBehavior]: one tap types `a`, a second tap
/// inside the term types `b`, a third `!`, and holding it keeps Shift
/// down for the next key. The second key is a [ModMorphBehavior]: `/`
/// normally, `?` while Shift is on. Plain `x` and `y` keys show what the
/// held Shift does, and the bottom row is Shift, space and Backspace.
final Keymap tapDanceKeymap = Keymap(
  name: 'tap-dance',
  defaultLayerName: 'default',
  layers: <KeyboardLayer>[
    KeyboardLayer.rows('default', <List<RowItem>>[
      <RowItem>[
        KeyBinding.behavior(
          const TapDanceBehavior(
            taps: <KeyboardAction>[
              KeyboardAction.character('a'),
              KeyboardAction.character('b'),
              KeyboardAction.character('!'),
            ],
            hold: KeyboardAction.modifier(ModifierType.shift),
          ),
          label: 'a/b',
          semanticLabel:
              'Tap dance key: tap for a, double tap for b, triple '
              'tap for exclamation, hold for Shift',
        ),
        KeyBinding.behavior(
          const ModMorphBehavior(
            normal: KeyboardAction.character('/'),
            morphed: KeyboardAction.character('?'),
          ),
          label: '/',
          semanticLabel:
              'Mod-morph key: slash, or question mark while Shift is on',
        ),
        KeyBinding.character('x'),
        KeyBinding.character('y'),
      ],
      <RowItem>[
        const KeyBinding.shift(),
        KeyBinding.space(),
        const KeyBinding.backspace(),
      ],
    ]),
  ],
);

/// A page comparing the two built-in behaviours by typing with them.
class TapDanceExample extends StatefulWidget {
  /// Creates the tap-dance and mod-morph page.
  const TapDanceExample({super.key});

  @override
  State<TapDanceExample> createState() => _TapDanceExampleState();
}

class _TapDanceExampleState extends State<TapDanceExample> {
  final TextEditingController _text = TextEditingController();
  final InputComposer _composer = InputComposer();
  String _lastAction = 'none yet';
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: tapDanceKeymap,
    onKeyEvent: _onKeyEvent,
    // A short term, so the page's dances resolve quickly; a host sets
    // the same term once on the controller for every behaviour key.
    tappingTerm: const Duration(milliseconds: 200),
  );

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (!mounted || event.type != LayeredKeyboardEventType.keyTap) return;
    setState(() => _lastAction = event.effectiveAction.defaultLabel);
  }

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
    _text.dispose();
    super.dispose();
  }

  Widget _legendRow(String keyName, String meaning) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          style: theme.textTheme.bodyMedium,
          children: <InlineSpan>[
            TextSpan(
              text: '$keyName — ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: meaning),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Tap dance and mod-morph',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('tap-dance-field'),
                  controller: _text,
                  autofocus: true,
                  keyboardType: TextInputType.none,
                  decoration: const InputDecoration(
                    labelText: 'Typed by the behaviour keys',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Last action: $_lastAction',
                  key: const Key('tap-dance-last'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _legendRow(
                  'a/b (tap dance)',
                  'single tap a, double tap b, triple tap ! — each tap '
                      'waits out the tapping term. Hold it instead to '
                      'keep Shift down, then tap x for X.',
                ),
                _legendRow(
                  '/ (mod-morph)',
                  'types / normally; tap Shift first and it types ? '
                      '(Shift is taken off for that tap and put back '
                      'after). Its label follows the morph while '
                      'Shift is on.',
                ),
                _legendRow(
                  'Shift, x, y',
                  'plain keys to show the held-Shift and morphed output '
                      'next to the unshifted ones.',
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: Theme.of(context).brightness == Brightness.dark
              ? KeyboardTheme.materialDark
              : KeyboardTheme.materialLight,
          sizing: const KeyboardSizing.stretched(bodyUnits: 2),
          feedback: KeyboardFeedback.none,
        ),
      ],
    );
  }
}
