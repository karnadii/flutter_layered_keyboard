import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'layers_keymap.dart';

/// One layer of the stack, as the page explains it.
class _LayerInfo {
  const _LayerInfo(this.id, this.name, this.description);

  final String id;
  final String name;
  final String description;
}

const _layersTopFirst = [
  _LayerInfo(
    LayersLayerIds.code,
    'Code',
    'Keywords and snippets. Appears on its own while Numbers and '
        'Navigate are both on.',
  ),
  _LayerInfo(
    LayersLayerIds.navigate,
    'Navigate',
    'Arrow keys where H J K L sit, Home, End and editing commands.',
  ),
  _LayerInfo(
    LayersLayerIds.numbers,
    'Numbers',
    'Digits and their shifted symbols, bracket pairs, Tab.',
  ),
  _LayerInfo(
    LayersLayerIds.letters,
    'Letters',
    'QWERTY, with the numbers on long press. Always on, underneath.',
  ),
];

/// The Layers page: one keyboard whose bottom-left keys switch
/// layers on and off, stacked so the top layer is the one typed on.
class LayersExampleView extends StatefulWidget {
  const LayersExampleView({super.key});

  @override
  State<LayersExampleView> createState() => _LayersExampleViewState();
}

class _LayersExampleViewState extends State<LayersExampleView> {
  static const _initialCode =
      "void main() {\n"
      '  final layers = LayeredKeyboard();\n'
      '  print(layers);\n'
      '}';

  final TextEditingController _codeController = TextEditingController(
    text: _initialCode,
  );
  final FocusNode _focusNode = FocusNode(debugLabel: 'Code field');
  final _composer = InputComposer(useSpacesForTab: true, tabSize: 2);
  late final TextEditingControllerTarget _target;
  late final LayeredKeyboardController _controller;

  @override
  void initState() {
    super.initState();
    _codeController.selection = TextSelection.collapsed(
      offset: _initialCode.indexOf('layers') + 'layers'.length,
    );
    _target = TextEditingControllerTarget(
      _codeController,
      focusNode: _focusNode,
    );
    _controller = LayeredKeyboardController(keymap: LayersKeymap.keymap);
    _controller.attachTarget(_target, composer: _composer);
  }

  @override
  void dispose() {
    _target.dispose();
    _composer.dispose();
    _controller.dispose();
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // Square caps at even spacing, so the wide bottom-row keys read
    // as keys of the same board instead of pills among squares.
    final theme =
        KeyboardTheme.fromSeed(
          seedColor: colorScheme.primary,
          brightness: colorScheme.brightness,
        ).copyWith(
          horizontalKeySpacing: 3,
          verticalKeySpacing: 3,
          keyBorderRadius: BorderRadius.circular(6),
          actionKeyBorderRadius: BorderRadius.circular(6),
          primaryKeyBorderRadius: BorderRadius.circular(6),
          layerKeyBorderRadius: BorderRadius.circular(6),
        );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Layers, stacked',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'One keyboard, four layers stacked on each other. '
                  'The two keys at the bottom left switch a layer on '
                  'or off; the layer on top is the one you type on.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _codeController,
                  focusNode: _focusNode,
                  autofocus: true,
                  onTapOutside: (_) {},
                  keyboardType: TextInputType.none,
                  showCursor: true,
                  minLines: 4,
                  maxLines: 4,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 15),
                  decoration: InputDecoration(
                    labelText: 'Code — type here',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _stackCard(context),
                const SizedBox(height: 16),
                _tryCard(context),
              ],
            ),
          ),
        ),
        LayeredKeyboard(controller: _controller, theme: theme),
      ],
    );
  }

  Widget _stackCard(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final active = _controller.activeLayerNames;
        final top = active.last;
        final codeOn = active.contains(LayersLayerIds.code);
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
                      'The layer stack, top first',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    TextButton(
                      onPressed: _controller.resetLayers,
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                for (final layer in _layersTopFirst)
                  _stackRow(
                    context,
                    layer,
                    isOn: active.contains(layer.id),
                    isTop: layer.id == top,
                  ),
                if (codeOn) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Numbers and Navigate are both on, so the '
                          'conditional Code layer appeared on top.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'A key a layer does not use is transparent: the key '
                  'below it shows through and still works.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stackRow(
    BuildContext context,
    _LayerInfo layer, {
    required bool isOn,
    required bool isTop,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isTop ? Icons.layers : Icons.layers_outlined,
            size: 18,
            color: isOn ? colorScheme.primary : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  layer.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: isOn ? FontWeight.w600 : null,
                    color: isOn ? null : colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  layer.description,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Chip(
            visualDensity: VisualDensity.compact,
            backgroundColor: isTop ? colorScheme.primaryContainer : null,
            side: BorderSide(
              color: isTop ? Colors.transparent : colorScheme.outlineVariant,
            ),
            label: Text(
              isTop
                  ? 'top'
                  : isOn
                  ? 'on'
                  : 'off',
            ),
          ),
        ],
      ),
    );
  }

  Widget _tryCard(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final numbersOn = _controller.isLayerActive(LayersLayerIds.numbers);
        final navigateOn = _controller.isLayerActive(LayersLayerIds.navigate);
        final codeOn = _controller.isLayerActive(LayersLayerIds.code);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Try it in steps',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                _step(
                  context,
                  number: 1,
                  done: numbersOn,
                  title: 'Numbers and symbols',
                  description:
                      'Tap 123 at the bottom left of the keyboard. '
                      'Digits, symbols and bracket pairs take the '
                      'letters’ place. Tap 123 again to go back.',
                  buttonKey: const ValueKey('layers-try-numbers'),
                  buttonLabel: numbersOn ? 'Turn off' : 'Turn on',
                  onPressed: () =>
                      _controller.toggleLayer(LayersLayerIds.numbers),
                ),
                _step(
                  context,
                  number: 2,
                  done: navigateOn,
                  title: 'Navigate and edit',
                  description:
                      'Tap NAV, beside 123. Arrows stand where '
                      'H J K L are, with Home, End, cut, copy, paste '
                      'and undo on the top row.',
                  buttonKey: const ValueKey('layers-try-navigate'),
                  buttonLabel: navigateOn ? 'Turn off' : 'Turn on',
                  onPressed: () =>
                      _controller.toggleLayer(LayersLayerIds.navigate),
                ),
                _step(
                  context,
                  number: 3,
                  done: codeOn,
                  title: 'Both together: a conditional layer',
                  description:
                      'With 123 and NAV both on, the Code layer '
                      'appears on top by itself, holding keywords '
                      'and snippets. Tap ABC to clear every layer '
                      'and return to letters.',
                  buttonKey: const ValueKey('layers-try-both'),
                  buttonLabel: codeOn ? 'Back to letters' : 'Turn both on',
                  onPressed: () {
                    if (codeOn) {
                      _controller.resetLayers();
                    } else {
                      if (!numbersOn) {
                        _controller.toggleLayer(LayersLayerIds.numbers);
                      }
                      if (!navigateOn) {
                        _controller.toggleLayer(LayersLayerIds.navigate);
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _step(
    BuildContext context, {
    required int number,
    required bool done,
    required String title,
    required String description,
    required Key buttonKey,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: done
                ? colorScheme.primary
                : colorScheme.primaryContainer,
            foregroundColor: done
                ? colorScheme.onPrimary
                : colorScheme.onPrimaryContainer,
            child: done
                ? const Icon(Icons.check, size: 14)
                : Text(
                    '$number',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            key: buttonKey,
            onPressed: onPressed,
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}
