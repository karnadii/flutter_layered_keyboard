import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, setEquals;
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import '../lock_lights.dart';
import '../physical_board.dart';
import 'tester_layouts.dart';

/// One key event as the tester logs it.
class TesterLogEntry {
  /// Creates a log entry.
  const TesterLogEntry({
    required this.kind,
    required this.physicalKey,
    required this.logicalKey,
    required this.character,
    this.heldFor,
    this.isChatter = false,
  });

  /// Down, up or repeat.
  final String kind;

  /// The key's position on the board, independent of the OS layout.
  final PhysicalKeyboardKey physicalKey;

  /// What the OS layout made of it.
  final LogicalKeyboardKey logicalKey;

  /// The text it produced, if any.
  final String? character;

  /// How long the key was held, on a release.
  final Duration? heldFor;

  /// Whether this press came too soon after the key's last release.
  final bool isChatter;
}

/// A hardware keyboard tester.
///
/// A full-size ANSI or ISO board, imported from KLE, mirrors the
/// physical keyboard with `HardwareKeyMirror`: a held key lights,
/// every key that went down stays marked as tested, and a key that
/// chattered (went down again sooner than the threshold after its
/// release) is marked as a warning. Below the board are the last
/// key's codes, how many keys are held at once (rollover), an event
/// log with hold times, and the keys pressed that the board lacks.
class KeyboardTesterPage extends StatefulWidget {
  /// Creates the tester page.
  const KeyboardTesterPage({super.key});

  @override
  State<KeyboardTesterPage> createState() => _KeyboardTesterPageState();
}

class _KeyboardTesterPageState extends State<KeyboardTesterPage> {
  static const _maxLogEntries = 200;

  TesterLayout _layout = ansiTesterLayout;
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _layout.keymap,
  );
  final KeyMarks _marks = KeyMarks();

  final List<TesterLogEntry> _log = [];
  final Map<PhysicalKeyboardKey, Duration> _downAt = {};
  final Map<PhysicalKeyboardKey, Duration> _upAt = {};
  final Set<PhysicalKeyboardKey> _tested = {};
  final Set<PhysicalKeyboardKey> _chattered = {};
  final Set<PhysicalKeyboardKey> _offBoard = {};
  KeyEvent? _lastEvent;
  int _maxHeld = 0;
  int _chatterThresholdMs = 30;
  bool _showRepeats = false;

  /// Bumped when a key event changes what the readouts show.
  ///
  /// The board itself is not rebuilt: it listens to the controller's
  /// pressed keys and to [KeyMarks] on its own, so only the text and
  /// lists below it rebuild.
  final ValueNotifier<int> _readoutRevision = ValueNotifier(0);

  /// The lock state the system reports, kept for the lights.
  final ValueNotifier<Set<KeyboardLockMode>> _lockModes = ValueNotifier(
    Set.of(HardwareKeyboard.instance.lockModesEnabled),
  );

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_record);
    FocusManager.instance.addListener(_keepFocus);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_record);
    FocusManager.instance.removeListener(_keepFocus);
    _focusNode.dispose();
    _marks.dispose();
    _readoutRevision.dispose();
    _lockModes.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Keeps keyboard focus on the tester, which handles every key.
  ///
  /// `HardwareKeyboard` handlers see every event, but the focused
  /// widget is sent it too: Space, Enter and the arrows would press or
  /// move between the page's buttons and the gallery's menu. So the
  /// tester holds the primary focus and takes it back whenever a tap
  /// gives it to something else.
  late final FocusNode _focusNode = FocusNode(
    debugLabel: 'Keyboard tester',
    onKeyEvent: (node, event) => KeyEventResult.handled,
  );

  void _keepFocus() {
    if (mounted && !_focusNode.hasPrimaryFocus) _focusNode.requestFocus();
  }

  /// Logs every key event; the mirror lights the board separately.
  bool _record(KeyEvent event) {
    final physical = event.physicalKey;
    final isOnBoard = _layout.slotFor.containsKey(physical);
    TesterLogEntry? entry;
    switch (event) {
      case KeyDownEvent():
        final lastUp = _upAt[physical];
        final isChatter =
            lastUp != null &&
            event.timeStamp - lastUp <
                Duration(milliseconds: _chatterThresholdMs);
        _downAt[physical] = event.timeStamp;
        _tested.add(physical);
        if (isChatter) _chattered.add(physical);
        if (!isOnBoard) _offBoard.add(physical);
        entry = _entry(event, 'DOWN', isChatter: isChatter);
      case KeyUpEvent():
        final downAt = _downAt.remove(physical);
        _upAt[physical] = event.timeStamp;
        entry = _entry(
          event,
          'UP',
          heldFor: downAt == null ? null : event.timeStamp - downAt,
        );
      case KeyRepeatEvent():
        if (_showRepeats) entry = _entry(event, 'REPEAT');
    }
    _lastEvent = event;
    final held = HardwareKeyboard.instance.physicalKeysPressed.length;
    if (held > _maxHeld) _maxHeld = held;
    if (entry != null) {
      _log.insert(0, entry);
      if (_log.length > _maxLogEntries) _log.removeLast();
    }
    final locks = Set.of(HardwareKeyboard.instance.lockModesEnabled);
    if (!setEquals(locks, _lockModes.value)) _lockModes.value = locks;
    _syncMarks();
    _readoutRevision.value++;
    return false;
  }

  TesterLogEntry _entry(
    KeyEvent event,
    String kind, {
    Duration? heldFor,
    bool isChatter = false,
  }) => TesterLogEntry(
    kind: kind,
    physicalKey: event.physicalKey,
    logicalKey: event.logicalKey,
    character: event.character,
    heldFor: heldFor,
    isChatter: isChatter,
  );

  void _syncMarks() {
    _marks.setAll({
      for (final physical in _tested)
        ?_layout.slotFor[physical]: _chattered.contains(physical)
            ? const KeyMark.warning()
            : const KeyMark.success(),
    });
  }

  void _reset() {
    _controller.clearShownPressed();
    setState(() {
      _log.clear();
      _downAt.clear();
      _upAt.clear();
      _tested.clear();
      _chattered.clear();
      _offBoard.clear();
      _lastEvent = null;
      _maxHeld = 0;
    });
    _lockModes.value = Set.of(HardwareKeyboard.instance.lockModesEnabled);
    _syncMarks();
    _readoutRevision.value++;
  }

  void _useLayout(TesterLayout layout) {
    _controller
      ..clearShownPressed()
      ..keymap = layout.keymap;
    setState(() {
      _layout = layout;
      // A key the old board lacked may sit on the new one.
      _offBoard.removeWhere(layout.slotFor.containsKey);
    });
    _marks.clear();
    _syncMarks();
  }

  int get _testedOnBoard => _tested.where(_layout.slotFor.containsKey).length;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      child: _buildPage(theme),
    );
  }

  Widget _buildPage(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Toolbar(
          layout: _layout,
          onLayout: _useLayout,
          onReset: _reset,
          unmapped: [
            for (final key in _layout.unmapped) key.primaryLabel ?? key.id,
          ],
        ),
        const SizedBox(height: 12),
        // Only what a key event changes rebuilds here: the board below
        // listens to the controller and the marks itself.
        ListenableBuilder(
          listenable: _readoutRevision,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Stats(
                tested: _testedOnBoard,
                total: _layout.keyCount,
                held: HardwareKeyboard.instance.physicalKeysPressed.length,
                maxHeld: _maxHeld,
                chattered: _chattered.length,
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<Set<KeyboardLockMode>>(
                valueListenable: _lockModes,
                builder: (context, locks, _) => LockLights(
                  isCapsLock: locks.contains(KeyboardLockMode.capsLock),
                  isNumLock: locks.contains(KeyboardLockMode.numLock),
                  isScrollLock: locks.contains(KeyboardLockMode.scrollLock),
                  note: _lockNote,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        HardwareKeyMirror(
          controller: _controller,
          lookup: PhysicalKeyLookup.layoutOnly,
          consumeEvents: true,
          child: KeymapView(
            keymap: _layout.keymap,
            controller: _controller,
            marks: _marks,
            sizing: const KeyboardSizing.units(),
            theme: physicalBoardTheme(context),
          ),
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: _readoutRevision,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Detected(event: _lastEvent),
              if (_offBoard.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Not on this board:',
                      style: theme.textTheme.bodySmall,
                    ),
                    for (final key in _offBoard)
                      Chip(label: Text(key.debugName ?? _hid(key))),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Event log', style: theme.textTheme.titleSmall),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Show repeats'),
                      Switch(
                        value: _showRepeats,
                        onChanged: (value) =>
                            setState(() => _showRepeats = value),
                      ),
                    ],
                  ),
                ],
              ),
              _EventLog(entries: _log),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              'Chatter threshold: $_chatterThresholdMs ms',
              style: theme.textTheme.bodyMedium,
            ),
            Expanded(
              child: Slider(
                value: _chatterThresholdMs.toDouble(),
                min: 5,
                max: 100,
                divisions: 19,
                label: '$_chatterThresholdMs ms',
                onChanged: (value) =>
                    setState(() => _chatterThresholdMs = value.round()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Where the lock lights come from, and what a platform leaves dark.
  String get _lockNote {
    if (kIsWeb) {
      return 'Lights follow the lock modes the browser reports; it does not '
          'report every one.';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.android =>
        'Lights follow the lock modes the system reports; phones report few, '
            'so a light can stay off while the lock is on.',
      TargetPlatform.macOS =>
        'Lights follow the lock modes the system reports; a keyboard '
            'without Num or Scroll Lock leaves those lights off.',
      _ => 'Lights follow the lock modes the system reports.',
    };
  }
}

String _hid(PhysicalKeyboardKey key) =>
    '0x${key.usbHidUsage.toRadixString(16).padLeft(8, '0')}';

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.layout,
    required this.onLayout,
    required this.onReset,
    required this.unmapped,
  });

  final TesterLayout layout;
  final ValueChanged<TesterLayout> onLayout;
  final VoidCallback onReset;

  /// Keys the KLE import could not place on a switch, by name.
  final List<String> unmapped;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<TesterLayout>(
          segments: [
            for (final option in [ansiTesterLayout, isoTesterLayout])
              ButtonSegment(value: option, label: Text(option.name)),
          ],
          selected: {layout},
          onSelectionChanged: (selection) => onLayout(selection.single),
        ),
        FilledButton.tonalIcon(
          onPressed: onReset,
          icon: const Icon(Icons.restart_alt),
          label: const Text('Reset'),
        ),
        Text(
          'Press keys on your physical keyboard. On a phone without '
          'one there is nothing to test here.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (unmapped.isNotEmpty)
          Text(
            '${unmapped.length} keys have no switch: '
            '${unmapped.take(6).join(', ')}'
            '${unmapped.length > 6 ? ' and ${unmapped.length - 6} more' : ''}.',
            key: const Key('tester-unmapped'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.tertiary,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({
    required this.tested,
    required this.total,
    required this.held,
    required this.maxHeld,
    required this.chattered,
  });

  final int tested;
  final int total;
  final int held;
  final int maxHeld;
  final int chattered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            _Stat(label: 'Tested', value: '$tested / $total'),
            _Stat(label: 'Held now', value: '$held'),
            _Stat(label: 'Max rollover', value: '$maxHeld'),
            _Stat(
              label: 'Chattering',
              value: '$chattered',
              color: chattered > 0 ? theme.colorScheme.error : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: total == 0 ? 0 : tested / total),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color)),
      ],
    );
  }
}

class _Detected extends StatelessWidget {
  const _Detected({required this.event});

  final KeyEvent? event;

  @override
  Widget build(BuildContext context) {
    final event = this.event;
    final character = event?.character;
    final tiles = [
      _CodeTile(
        caption: 'Physical key',
        value: event?.physicalKey.debugName ?? '—',
      ),
      _CodeTile(
        caption: 'Logical key',
        value: event == null
            ? '—'
            : (event.logicalKey.keyLabel.isEmpty
                  ? event.logicalKey.debugName ?? '?'
                  : event.logicalKey.keyLabel),
      ),
      _CodeTile(
        caption: 'USB HID usage',
        value: event == null ? '—' : _hid(event.physicalKey),
      ),
      _CodeTile(
        caption: 'Character',
        value: character == null || character.trim().isEmpty ? '—' : character,
      ),
    ];
    // Four tiles in a line, or two lines of two on a phone.
    return LayoutBuilder(
      builder: (context, constraints) {
        final perRow = constraints.maxWidth < 520 ? 2 : tiles.length;
        return Column(
          children: [
            for (var start = 0; start < tiles.length; start += perRow)
              Row(
                children: [
                  for (final tile in tiles.skip(start).take(perRow))
                    Expanded(child: tile),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.caption, required this.value});

  final String caption;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          children: [
            FittedBox(
              child: Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Text(caption, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _EventLog extends StatelessWidget {
  const _EventLog({required this.entries});

  final List<TesterLogEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace');
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: entries.isEmpty
          ? Center(child: Text('No key events yet', style: style))
          : ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                final held = entry.heldFor;
                final color = switch (entry) {
                  TesterLogEntry(isChatter: true) => scheme.error,
                  TesterLogEntry(kind: 'DOWN') => scheme.primary,
                  _ => null,
                };
                return Text(
                  '${entry.kind.padRight(6)} '
                  '${(entry.physicalKey.debugName ?? '?').padRight(18)} '
                  '${(entry.logicalKey.debugName ?? '?').padRight(18)} '
                  '${held == null ? '' : 'held ${held.inMilliseconds} ms'}'
                  '${entry.isChatter ? '  CHATTER' : ''}',
                  style: style?.copyWith(color: color),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
              },
            ),
    );
  }
}
