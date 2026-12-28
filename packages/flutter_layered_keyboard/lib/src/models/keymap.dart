import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

import '../copy_with.dart';
import '../behaviors/tap_dance_behavior.dart';
import '../devices/emulated_key.dart';
import '../icons/keyboard_icons.dart';
import '../layout/floating_sensor.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_node.dart';
import 'conditional_layer.dart';
import 'key_binding.dart';
import 'key_combo.dart';
import 'keyboard_action.dart';
import 'keyboard_layer.dart';
import 'keyboard_sensor.dart';
import 'sensor_binding.dart';

/// Where [Keymap.keyIdForPhysical] looks for the slot a physical key is on.
///
/// Closed: a `switch` over every value needs no default case.
enum PhysicalKeyLookup {
  /// Only the layout's [KeyboardLayout.physicalKeys].
  ///
  /// A key the layout does not name has no slot, even when a binding would
  /// guess one. A tester that knows the real board uses this, so a key is
  /// never lit on a guess.
  layoutOnly,

  /// The layout's map first, then the guesses from the bindings.
  ///
  /// The default: a layout that says where its keys are decides, and a
  /// layout without physical keys keeps working as before.
  layoutThenBindings,

  /// Only the guesses from the bindings, ignoring the layout's map.
  bindingsOnly,
}

/// A keyboard layout: named layers and the rules that combine them.
///
/// Keys switch between layers (`&to`, `&mo`, `&tog`, `&sl`),
/// [conditionalLayers] turn a layer on when others are active, and [combos]
/// make several keys pressed together fire one binding.
///
/// The layers show layouts: a [KeyboardLayout] tree with a slot for each key.
/// [KeyboardLayer.rows] builds one from rows of keys and registers it on the
/// keymap; a keymap may also pass its own [layouts].
///
/// [sensors] installs the controls that are not keys, such as a touchpad or a
/// knob. They are the same on every layer; what they do is up to
/// [KeyboardLayer.sensorBindings].
@immutable
final class Keymap {
  /// Creates a keymap.
  ///
  /// [layers] are keyed by [KeyboardLayer.name]; [defaultLayerName] defaults
  /// to the first layer's name. The optional [layouts] argument holds layouts
  /// written as trees; a [KeyboardLayer.rows] layer brings its own, which this
  /// keymap collects too. A layer with a null layoutId shows
  /// [defaultLayoutId], or else the default layer's layout. [combos] are
  /// key combinations that fire one binding when pressed together.
  const Keymap({
    required this.name,
    required this.layers,
    this._defaultLayerName,
    this._layouts = const [],
    this.defaultLayoutId,
    this.conditionalLayers = const [],
    this.combos = const [],
    this.sensors = const {},
  });

  /// The name of this keymap.
  final String name;

  /// The layers, each keyed by [KeyboardLayer.name].
  final List<KeyboardLayer> layers;

  /// The layer shown first: [defaultLayerName] as given, or the first
  /// layer's name when none was given.
  String get defaultLayerName => _defaultLayerName ?? layers.first.name;

  final String? _defaultLayerName;

  /// The layout a layer with a null layoutId shows.
  ///
  /// Null uses the default layer's layout, or the first layout there is.
  final String? defaultLayoutId;

  /// Rules such as: with `lower` and `raise` active, add `adjust`.
  final List<ConditionalLayer> conditionalLayers;

  /// Key combinations that fire one binding when pressed together.
  ///
  /// A combo of slot ids replaces the keys' own actions while it is active;
  /// see [KeyCombo].
  final List<KeyCombo> combos;

  /// The touchpads, sticks, wheels, knobs and other controls, by id.
  ///
  /// A sensor is shown in every sensor slot with its id.
  final Map<String, KeyboardSensor> sensors;

  final List<KeyboardLayout> _layouts;

  /// Every layout of this keymap, keyed by [KeyboardLayout.id].
  ///
  /// It holds the layouts given to the constructor and those that
  /// [KeyboardLayer.rows] layers built.
  List<KeyboardLayout> get layouts => _layoutsCache[this] ??= _collectLayouts();

  // The class is const, so what is derived from it is cached beside it.
  static final Expando<List<KeyboardLayout>> _layoutsCache = Expando();

  List<KeyboardLayout> _collectLayouts() {
    final byId = <String, KeyboardLayout>{};
    for (final layout in _layouts) {
      byId[layout.id] = layout;
    }
    for (final layer in layers) {
      final layout = layer.layout;
      final id = layer.layoutId;
      if (layout != null && id != null) byId.putIfAbsent(id, () => layout);
    }
    return List<KeyboardLayout>.unmodifiable(byId.values);
  }

  /// The names of the layers, in order.
  Iterable<String> get layerNames => layers.map((layer) => layer.name);

  /// The layer named [layerName], or null when there is none.
  KeyboardLayer? layer(String layerName) {
    for (final candidate in layers) {
      if (candidate.name == layerName) return candidate;
    }
    return null;
  }

  /// The layout with id [id], or null when there is none.
  KeyboardLayout? layout(String id) {
    for (final candidate in layouts) {
      if (candidate.id == id) return candidate;
    }
    return null;
  }

  /// The id of the layout a layer with a null layoutId shows.
  String? get resolvedDefaultLayoutId {
    final explicit = defaultLayoutId;
    if (explicit != null) return explicit;
    final defaultLayer = layers.isEmpty
        ? null
        : layer(defaultLayerName) ?? layers.first;
    if (defaultLayer?.layoutId != null) return defaultLayer!.layoutId;
    return layouts.firstOrNull?.id;
  }

  /// The layout named [layoutId], or [resolvedDefaultLayoutId] for null.
  KeyboardLayout? layoutFor(String? layoutId) =>
      layout(layoutId ?? resolvedDefaultLayoutId ?? '');

  /// The height of the tallest layout, in row units, pinned rows included.
  ///
  /// It is the keymap-wide height: a keyboard sized to it never resizes when
  /// it switches layers. Zero when the keymap has no layouts.
  double get bodyUnits => layouts.fold(
    0.0,
    (tallest, layout) =>
        math.max(tallest, layout.intrinsicUnits + layout.pinnedUnits),
  );

  /// How many units wide this keymap is, for true-unit sizing.
  ///
  /// It is the widest of its layouts, so switching layers does not
  /// resize a keyboard sized in true units. See
  /// [KeyboardLayout.widthUnits]. Zero when the keymap has no
  /// layouts.
  double get widthUnits => layouts.fold(
    0.0,
    (widest, layout) => math.max(widest, layout.widthUnits),
  );

  /// How many units tall this keymap is, for true-unit sizing.
  ///
  /// It is the tallest of its layouts, so switching layers does not
  /// resize a keyboard sized in true units. See
  /// [KeyboardLayout.heightUnits]. Zero when the keymap has no
  /// layouts.
  double get heightUnits => layouts.fold(
    0.0,
    (tallest, layout) => math.max(tallest, layout.heightUnits),
  );

  /// The layer named [defaultLayerName], or the first layer if there is none.
  ///
  /// Throws a [StateError] if there are no layers.
  KeyboardLayer get defaultLayer {
    if (layers.isEmpty) {
      throw StateError('Keymap "$name" has no layers');
    }
    return layer(defaultLayerName) ?? layers.first;
  }

  /// The layer named [layerName], or [defaultLayer] if there is none.
  KeyboardLayer layerFor(String layerName) {
    return layer(layerName) ?? defaultLayer;
  }

  /// The bindings of [layer] in reading order: by their place in
  /// the layer's layout, then any binding with no place in it.
  List<MapEntry<String, KeyBinding>> _orderedBindings(KeyboardLayer layer) {
    final ordered = <MapEntry<String, KeyBinding>>[];
    final seen = <String>{};
    void addBinding(String slotId) {
      final binding = layer.bindings[slotId];
      if (binding != null && seen.add(slotId)) {
        ordered.add(MapEntry(slotId, binding));
      }
    }

    void walk(LayoutNode node) {
      switch (node) {
        case KeySlot(:final id):
          addBinding(id);
        case SensorSlot() || Gap():
          break;
        case RowNode(:final children) || ColumnNode(:final children):
          for (final child in children) {
            walk(child.node);
          }
        case GridNode(:final cells):
          final sorted = [...cells]
            ..sort((a, b) {
              final byRow = a.row.compareTo(b.row);
              return byRow != 0 ? byRow : a.column.compareTo(b.column);
            });
          for (final cell in sorted) {
            walk(cell.node);
          }
        case CanvasNode(:final children):
          final sorted = [...children]
            ..sort((a, b) {
              final byY = a.y.compareTo(b.y);
              return byY != 0 ? byY : a.x.compareTo(b.x);
            });
          for (final child in sorted) {
            walk(child.node);
          }
        case ScrollNode(:final children):
          for (final child in children) {
            walk(child);
          }
        case KeyGroupNode(:final memberIds):
          for (final id in memberIds) {
            addBinding(id);
          }
        case UnlistedLayoutNode():
          throw StateError('Never made.');
      }
    }

    final layout = layoutFor(layer.layoutId);
    if (layout != null) {
      walk(layout.root);
      final pinned = layout.pinnedRoot;
      if (pinned != null) walk(pinned);
    }
    for (final slotId in layer.bindings.keys) {
      if (seen.add(slotId)) {
        ordered.add(MapEntry(slotId, layer.bindings[slotId]!));
      }
    }
    return ordered;
  }

  /// The layer a lookup searches: [layerName]'s, or the default
  /// layer's when [layerName] is null or names no layer.
  KeyboardLayer? _lookupLayer(String? layerName) {
    if (layers.isEmpty) return null;
    if (layerName == null) return defaultLayer;
    return layer(layerName) ?? defaultLayer;
  }

  /// The ids of the keys of one layer whose binding passes [test],
  /// in reading order.
  ///
  /// [layerName] null searches the default layer. A keymap editor
  /// uses this to find every key that does one thing, such as every
  /// layer key.
  Iterable<String> keyIdsWhere(
    bool Function(KeyBinding binding) test, {
    String? layerName,
  }) sync* {
    final searched = _lookupLayer(layerName);
    if (searched == null) return;
    for (final entry in _orderedBindings(searched)) {
      if (test(entry.value)) yield entry.key;
    }
  }

  /// The id of the key [key] presses on one layer, or null.
  ///
  /// [layerName] null searches the default layer. [lookup] decides where
  /// to look: by default the layer's layout's
  /// [KeyboardLayout.physicalKeys] first, then guesses from the bindings.
  /// With [PhysicalKeyLookup.layoutOnly] only the layout is asked, and with
  /// [PhysicalKeyLookup.bindingsOnly] only the guesses are.
  ///
  /// The guesses are tried in this order, and the first in reading order
  /// wins within each:
  ///
  /// 1. A binding whose action is `DeviceKeyAction(key)`, or a
  ///    chord that contains it as its only non-modifier key.
  /// 2. A binding whose character or label matches the key's
  ///    logical key label, case aside: a letter key matches the
  ///    `a` key, a digit key the `1` key, and so on.
  /// 3. The built-in roles: Enter, Backspace, Space, Shift, Tab,
  ///    Caps Lock and Escape (a dismiss key, as Escape closes a
  ///    keyboard) mapped to their keys.
  ///
  /// A keyboard tester uses this to light the key a physical key
  /// belongs to; how a firmware keycode maps is the host's own.
  String? keyIdForPhysical(
    PhysicalKeyboardKey key, {
    String? layerName,
    PhysicalKeyLookup lookup = PhysicalKeyLookup.layoutThenBindings,
  }) {
    final searched = _lookupLayer(layerName);
    if (searched == null) return null;
    if (lookup != PhysicalKeyLookup.bindingsOnly) {
      final placed = layoutFor(searched.layoutId)?.physicalKeyIds[key];
      if (placed != null) return placed;
      if (lookup == PhysicalKeyLookup.layoutOnly) return null;
    }
    final ordered = _orderedBindings(searched);

    for (final entry in ordered) {
      if (_isDeviceKeyMatch(entry.value, key)) return entry.key;
    }

    final labels = _logicalLabels(key);
    if (labels.isNotEmpty) {
      for (final entry in ordered) {
        for (final candidate in _bindingCharacters(entry.value)) {
          if (labels.contains(candidate.toLowerCase())) {
            return entry.key;
          }
        }
      }
    }

    for (final entry in ordered) {
      if (_isRoleMatch(entry.value, key)) return entry.key;
    }
    return null;
  }

  static bool _isModifierKey(PhysicalKeyboardKey key) => switch (key) {
    PhysicalKeyboardKey.controlLeft ||
    PhysicalKeyboardKey.controlRight ||
    PhysicalKeyboardKey.altLeft ||
    PhysicalKeyboardKey.altRight ||
    PhysicalKeyboardKey.shiftLeft ||
    PhysicalKeyboardKey.shiftRight ||
    PhysicalKeyboardKey.metaLeft ||
    PhysicalKeyboardKey.metaRight => true,
    _ => false,
  };

  static bool _actionIsDeviceKeyMatch(
    KeyboardAction action,
    PhysicalKeyboardKey key,
  ) {
    if (action is DeviceKeyAction) return action.key == key;
    if (action is DeviceKeyChordAction) {
      final nonModifiers = [
        for (final chordKey in action.keys)
          if (!_isModifierKey(chordKey)) chordKey,
      ];
      return nonModifiers.length == 1 && nonModifiers.single == key;
    }
    return false;
  }

  static bool _isDeviceKeyMatch(KeyBinding binding, PhysicalKeyboardKey key) =>
      _actionIsDeviceKeyMatch(binding.action, key) ||
      (binding.shiftedAction != null &&
          _actionIsDeviceKeyMatch(binding.shiftedAction!, key));

  /// The logical labels of [key], lowercased: `a` for a letter key,
  /// `1` for a digit key, `-` for the minus key, and so on.
  static Set<String> _logicalLabels(PhysicalKeyboardKey key) {
    final labels = <String>{};
    final emulated = emulatedKeyLabel(key);
    if (emulated != null) {
      labels
        ..add(emulated.label.toLowerCase())
        ..add(emulated.spokenLabel.toLowerCase());
    }
    final extra = switch (key) {
      PhysicalKeyboardKey.minus => '-',
      PhysicalKeyboardKey.equal => '=',
      PhysicalKeyboardKey.bracketLeft => '[',
      PhysicalKeyboardKey.bracketRight => ']',
      PhysicalKeyboardKey.semicolon => ';',
      PhysicalKeyboardKey.quote => "'",
      PhysicalKeyboardKey.backslash => r'\',
      PhysicalKeyboardKey.comma => ',',
      PhysicalKeyboardKey.period => '.',
      PhysicalKeyboardKey.slash => '/',
      PhysicalKeyboardKey.backquote => '`',
      PhysicalKeyboardKey.space => ' ',
      PhysicalKeyboardKey.enter => 'enter',
      PhysicalKeyboardKey.backspace => 'backspace',
      PhysicalKeyboardKey.tab => 'tab',
      PhysicalKeyboardKey.escape => 'escape',
      PhysicalKeyboardKey.numpadEnter => 'enter',
      PhysicalKeyboardKey.numpad0 => '0',
      PhysicalKeyboardKey.numpad1 => '1',
      PhysicalKeyboardKey.numpad2 => '2',
      PhysicalKeyboardKey.numpad3 => '3',
      PhysicalKeyboardKey.numpad4 => '4',
      PhysicalKeyboardKey.numpad5 => '5',
      PhysicalKeyboardKey.numpad6 => '6',
      PhysicalKeyboardKey.numpad7 => '7',
      PhysicalKeyboardKey.numpad8 => '8',
      PhysicalKeyboardKey.numpad9 => '9',
      PhysicalKeyboardKey.numpadAdd => '+',
      PhysicalKeyboardKey.numpadSubtract => '-',
      PhysicalKeyboardKey.numpadMultiply => '*',
      PhysicalKeyboardKey.numpadDivide => '/',
      PhysicalKeyboardKey.numpadDecimal => '.',
      _ => null,
    };
    if (extra != null) labels.add(extra);
    return labels;
  }

  static List<String> _actionCharacters(KeyboardAction action) =>
      switch (action) {
        CharacterAction(:final character) => [character],
        MultiTapAction(:final characters) => characters,
        MacroAction(:final value) => [value],
        HoldTapAction(:final tap) => _actionCharacters(tap),
        _ => const [],
      };

  static List<String> _bindingCharacters(KeyBinding binding) => [
    ..._actionCharacters(binding.action),
    if (binding.shiftedAction != null)
      ..._actionCharacters(binding.shiftedAction!),
    binding.label ?? '',
    binding.shiftedLabel ?? '',
    binding.action.defaultLabel,
  ];

  static bool _isRoleMatch(KeyBinding binding, PhysicalKeyboardKey key) {
    if (_actionIsRole(binding.action, key)) return true;
    final action = binding.action;
    if (action is HoldTapAction && _actionIsRole(action.tap, key)) {
      return true;
    }
    if (key == PhysicalKeyboardKey.escape) {
      final names = [
        binding.label?.toLowerCase(),
        binding.semanticLabel?.toLowerCase(),
      ];
      return names.contains('esc') || names.contains('escape');
    }
    return false;
  }

  static bool _actionIsRole(KeyboardAction action, PhysicalKeyboardKey key) =>
      switch (key) {
        PhysicalKeyboardKey.enter ||
        PhysicalKeyboardKey.numpadEnter => action is EnterAction,
        PhysicalKeyboardKey.backspace => action is BackspaceAction,
        PhysicalKeyboardKey.space => action is SpaceAction,
        PhysicalKeyboardKey.shiftLeft || PhysicalKeyboardKey.shiftRight =>
          action is ShiftAction ||
              (action is ModifierAction && action.type == ModifierType.shift) ||
              (action is OneShotModifierAction &&
                  action.type == ModifierType.shift),
        PhysicalKeyboardKey.tab => action is TabAction,
        PhysicalKeyboardKey.capsLock => action is CapsLockAction,
        PhysicalKeyboardKey.escape => action is DismissKeyboardAction,
        _ => false,
      };

  /// Checks that every layer finds its layout and every binding its slot.
  ///
  /// Throws an [ArgumentError] for two layers with one name, an unknown
  /// default layer name, a conditional layer with empty `ifLayerNames` or an
  /// unknown layer name, a combo with fewer than two keys, a negative
  /// timeout or an unknown layer name, two layouts with one id, a layer that
  /// names a layout the keymap does not have, a key binding that has neither
  /// a slot in its layer's layout nor a sensor that presses it, an invalid
  /// behaviour (such as nested behaviours or a [TapDanceBehavior] with empty
  /// `taps`), a sensor without a sensor slot in any layout, a sensor binding
  /// without a sensor or that its sensor does not support, options out of
  /// range, and an invalid layout tree. A slot without a binding is not an
  /// error: it is empty space.
  void validate() {
    if (layers.isEmpty) {
      throw StateError('Keymap "$name" has no layers');
    }
    final seenNames = <String>{};
    for (final layer in layers) {
      if (!seenNames.add(layer.name)) {
        throw ArgumentError.value(
          layer.name,
          'Keymap "$name"',
          'Duplicate layer name "${layer.name}"',
        );
      }
    }
    if (_defaultLayerName != null && !seenNames.contains(_defaultLayerName)) {
      throw ArgumentError.value(
        _defaultLayerName,
        'Keymap "$name"',
        'Unknown default layer "$_defaultLayerName"',
      );
    }
    for (final rule in conditionalLayers) {
      if (rule.ifLayerNames.isEmpty) {
        throw ArgumentError.value(
          rule.ifLayerNames,
          'Keymap "$name"',
          'ConditionalLayer for "${rule.thenLayerName}" has no ifLayerNames',
        );
      }
      for (final requiredName in rule.ifLayerNames) {
        if (!seenNames.contains(requiredName)) {
          throw ArgumentError.value(
            requiredName,
            'Keymap "$name"',
            'ConditionalLayer references unknown layer "$requiredName"',
          );
        }
      }
      if (!seenNames.contains(rule.thenLayerName)) {
        throw ArgumentError.value(
          rule.thenLayerName,
          'Keymap "$name"',
          'ConditionalLayer references unknown layer "${rule.thenLayerName}"',
        );
      }
    }
    for (final combo in combos) {
      _validateCombo(combo, seenNames);
    }
    final declared = <String, KeyboardLayout>{};
    for (final layout in _layouts) {
      if (declared.containsKey(layout.id)) {
        throw ArgumentError.value(
          layout.id,
          'Keymap "$name"',
          'Duplicate layout id "${layout.id}"',
        );
      }
      declared[layout.id] = layout;
    }
    for (final layer in layers) {
      final embedded = layer.layout;
      final id = layer.layoutId;
      if (embedded != null && id != null) {
        if (declared.putIfAbsent(id, () => embedded) != embedded) {
          throw ArgumentError.value(
            id,
            'Keymap "$name"',
            'Two different layouts have the id "$id"',
          );
        }
      }
    }

    final all = layouts;
    for (final layout in all) {
      layout.validate();
    }

    _validateSensors();
    final pressKeyIds = {
      for (final sensor in sensors.values) ?sensor.pressKeyId,
    };
    for (final layer in layers) {
      final layout = layoutFor(layer.layoutId);
      if (layout == null) {
        throw ArgumentError.value(
          layer.layoutId,
          'layer "${layer.name}"',
          'Unknown layout id "${layer.layoutId ?? resolvedDefaultLayoutId}"',
        );
      }
      final slots = layout.keyIds.toSet();
      for (final id in layer.bindings.keys) {
        if (!slots.contains(id) && !pressKeyIds.contains(id)) {
          throw ArgumentError.value(
            id,
            'layer "${layer.name}"',
            'Binding "$id" has no slot in layout "${layout.id}", and '
                'no sensor presses it',
          );
        }
      }
      for (final MapEntry(key: id, value: binding) in layer.bindings.entries) {
        _validateBehaviorActions(layer.name, id, binding.action);
        final shifted = binding.shiftedAction;
        if (shifted != null) _validateBehaviorActions(layer.name, id, shifted);
        for (final alternate in binding.alternates) {
          _validateBehaviorActions(layer.name, id, alternate.action);
        }
      }
      for (final MapEntry(key: id, value: binding)
          in layer.sensorBindings.entries) {
        _validateSensorBinding(layer, id, binding);
        for (final action in binding.actions) {
          _validateBehaviorActions(layer.name, id, action);
        }
      }
    }

    final defaultId = resolvedDefaultLayoutId;
    if (defaultId != null && layout(defaultId) == null) {
      throw ArgumentError.value(
        defaultId,
        'Keymap "$name"',
        'Unknown default layout id "$defaultId"',
      );
    }
  }

  /// Checks one combo: two keys or more, a timeout that is not negative,
  /// known layer names, and a binding with valid behaviour actions.
  void _validateCombo(KeyCombo combo, Set<String> layerNames) {
    final label = combo.keyIds.join('+');
    if (combo.keyIds.length < 2) {
      throw ArgumentError.value(
        combo.keyIds,
        'Keymap "$name"',
        'KeyCombo "$label" needs at least two keys',
      );
    }
    if (combo.timeout < Duration.zero) {
      throw ArgumentError.value(
        combo.timeout,
        'Keymap "$name"',
        'KeyCombo "$label" has a negative timeout',
      );
    }
    for (final layerName in combo.layerNames ?? const <String>{}) {
      if (!layerNames.contains(layerName)) {
        throw ArgumentError.value(
          layerName,
          'Keymap "$name"',
          'KeyCombo "$label" references unknown layer "$layerName"',
        );
      }
    }
    _validateBehaviorActions('combo', label, combo.binding.action);
    final shifted = combo.binding.shiftedAction;
    if (shifted != null) _validateBehaviorActions('combo', label, shifted);
    for (final alternate in combo.binding.alternates) {
      _validateBehaviorActions('combo', label, alternate.action);
    }
  }

  /// Rejects a behaviour action nested in a macro, a hold-tap or the
  /// actions a behaviour emits: those would nest timelines.
  void _validateBehaviorActions(
    String layerName,
    String id,
    KeyboardAction action, {
    bool nested = false,
  }) {
    switch (action) {
      case BehaviorAction(:final behavior):
        if (nested) {
          throw ArgumentError.value(
            id,
            'layer "$layerName"',
            'A behaviour action may not appear inside a macro, a hold-tap '
                'or another behaviour on layer "$layerName", binding "$id": '
                'behaviours cannot nest timelines',
          );
        }
        if (behavior is TapDanceBehavior && behavior.taps.isEmpty) {
          throw ArgumentError.value(
            behavior.taps,
            'layer "$layerName"',
            'TapDanceBehavior on binding "$id" must have at least one tap',
          );
        }
        for (final emitted in behavior.emittedActions) {
          _validateBehaviorActions(layerName, id, emitted, nested: true);
        }
      case HoldTapAction(:final tap, :final hold):
        _validateBehaviorActions(layerName, id, tap, nested: true);
        _validateBehaviorActions(layerName, id, hold, nested: true);
      case MacroSequenceAction(:final actions):
        for (final step in actions) {
          _validateBehaviorActions(layerName, id, step, nested: true);
        }
      default:
        break;
    }
  }

  void _validateSensors() {
    final sensorIds = {for (final layout in layouts) ...layout.sensorIds};
    for (final MapEntry(key: id, value: sensor) in sensors.entries) {
      if (!sensorIds.contains(id)) {
        throw ArgumentError.value(
          id,
          'Keymap "$name"',
          'Sensor "$id" has no sensor slot in any layout',
        );
      }
      sensor.validate();
    }
  }

  void _validateSensorBinding(
    KeyboardLayer layer,
    String id,
    SensorBinding binding,
  ) {
    final sensor = sensors[id];
    if (sensor == null) {
      throw ArgumentError.value(
        id,
        'layer "${layer.name}"',
        'Unknown sensor "$id"',
      );
    }
    if (!sensor.supports(binding)) {
      final needsSteps = sensor is ValueSensor && binding is StepBinding;
      throw ArgumentError.value(
        binding,
        'layer "${layer.name}"',
        needsSteps
            ? 'Sensor "$id" needs steps for a StepBinding'
            : 'Sensor "$id" is a ${sensor.runtimeType}, which does not '
                  'support a ${binding.runtimeType}',
      );
    }
    binding.validate();
  }

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  Keymap Function({
    String name,
    List<KeyboardLayer> layers,
    String? defaultLayerName,
    List<KeyboardLayout> layouts,
    String? defaultLayoutId,
    List<ConditionalLayer> conditionalLayers,
    List<KeyCombo> combos,
    Map<String, KeyboardSensor> sensors,
  })
  get copyWith => _copyWith;

  Keymap _copyWith({
    Object? name = unset,
    Object? layers = unset,
    Object? defaultLayerName = unset,
    Object? layouts = unset,
    Object? defaultLayoutId = unset,
    Object? conditionalLayers = unset,
    Object? combos = unset,
    Object? sensors = unset,
  }) {
    return Keymap(
      name: given(name, this.name),
      layers: given(layers, this.layers),
      defaultLayerName: given(defaultLayerName, _defaultLayerName),
      layouts: given(layouts, _layouts),
      defaultLayoutId: given(defaultLayoutId, this.defaultLayoutId),
      conditionalLayers: given(conditionalLayers, this.conditionalLayers),
      combos: given(combos, this.combos),
      sensors: given(sensors, this.sensors),
    );
  }

  /// A copy with [layer] added, replacing one of the same name.
  Keymap withLayer(KeyboardLayer layer) {
    final exists = layers.any((candidate) => candidate.name == layer.name);
    return copyWith(
      layers: [
        for (final candidate in layers)
          if (candidate.name == layer.name) layer else candidate,
        if (!exists) layer,
      ],
    );
  }

  /// A copy with [layer] in the place of the layer of the same name.
  ///
  /// This is the edit a keymap editor makes: it changes one layer
  /// with `KeyboardLayer.withBinding` and puts it back here. Throws
  /// an [ArgumentError] when no layer has that name. The result is
  /// validated, so a binding on a slot the layer's layout does not
  /// have is rejected here.
  Keymap replaceLayer(KeyboardLayer layer) {
    if (!layers.any((candidate) => candidate.name == layer.name)) {
      throw ArgumentError.value(
        layer.name,
        'layer',
        'Keymap "$name" has no layer "${layer.name}" to replace',
      );
    }
    final result = copyWith(
      layers: [
        for (final candidate in layers)
          if (candidate.name == layer.name) layer else candidate,
      ],
    );
    result.validate();
    return result;
  }

  /// A copy with [layer] added at the end.
  ///
  /// Throws an [ArgumentError] when a layer of that name is already
  /// here. The result is validated, as [replaceLayer] validates.
  Keymap addLayer(KeyboardLayer layer) {
    if (layers.any((candidate) => candidate.name == layer.name)) {
      throw ArgumentError.value(
        layer.name,
        'layer',
        'Keymap "$name" already has a layer "${layer.name}"',
      );
    }
    final result = copyWith(layers: [...layers, layer]);
    result.validate();
    return result;
  }

  /// A copy with every key icon redrawn from [fontFamily].
  ///
  /// Each binding's icon (and active icon) keeps its glyph and takes the
  /// new family, as [KeyboardIcons.inFontFamily] does: pass
  /// `'MaterialSymbolsOutlined'` or `'MaterialSymbolsSharp'` to restyle
  /// the built-in keymaps' rounded glyphs. Sensor icons are not keys
  /// and keep their own families.
  Keymap withIconFontFamily(String fontFamily) {
    KeyBinding remap(KeyBinding binding) {
      if (binding.icon == null && binding.activeIcon == null) return binding;
      return binding.copyWith(
        icon: binding.icon == null
            ? null
            : KeyboardIcons.inFontFamily(binding.icon!, fontFamily),
        activeIcon: binding.activeIcon == null
            ? null
            : KeyboardIcons.inFontFamily(binding.activeIcon!, fontFamily),
      );
    }

    return copyWith(
      layers: [
        for (final layer in layers)
          layer.copyWith(
            bindings: {
              for (final binding in layer.bindings.entries)
                binding.key: remap(binding.value),
            },
          ),
      ],
    );
  }

  /// A copy without the layer named [layerName].
  Keymap withoutLayer(String layerName) {
    return copyWith(
      layers: [
        for (final layer in layers)
          if (layer.name != layerName) layer,
      ],
    );
  }

  /// A copy with [sensor] in a [floating] sensor between keys of a layer.
  ///
  /// It works on any keymap, a built-in one too, and on any layout. The keys
  /// are named by slot id, by their own id or by the character they type:
  ///
  /// ```dart
  /// final keymap = myKeymap.withFloatingSensor(
  ///   const FloatingSensor(
  ///     'stick',
  ///     between: ['j', 'k', 'n', 'm'],
  ///   ),
  ///   const PointingStickSensor(),
  ///   binding: const DirectionBinding.arrows(),
  /// );
  /// ```
  ///
  /// [layerName] is the layer to change, or null for the default one. Other
  /// layers with the same layout get the sensor and the [binding] too, because
  /// the cut keycaps belong to the layout. A layer that binds the sensor
  /// already keeps its binding.
  ///
  /// Throws an [ArgumentError] when the layer, its layout or a key is missing,
  /// when the layout already has a sensor or key with the sensor's id, or when
  /// the keymap has another sensor with it.
  Keymap withFloatingSensor(
    FloatingSensor floating,
    KeyboardSensor sensor, {
    SensorBinding? binding,
    String? layerName,
  }) {
    if ((sensors[floating.id] ?? sensor) != sensor) {
      throw ArgumentError.value(
        floating.id,
        'floating',
        'Keymap "$name" has another sensor with this id',
      );
    }
    final layer = this.layer(layerName ?? defaultLayerName);
    final resolvedDefaultLayoutId = this.resolvedDefaultLayoutId;
    final layoutId = layer?.layoutId ?? resolvedDefaultLayoutId;
    final layout = layoutId == null ? null : this.layout(layoutId);
    if (layer == null || layout == null) {
      throw ArgumentError.value(
        layerName ?? defaultLayerName,
        'layerName',
        'Keymap "$name" has no such layer with a layout',
      );
    }
    final changed = KeyboardLayout.validated(
      layout.id,
      layout.root,
      pinnedRoot: layout.pinnedRoot,
      floatingSensors: [
        ...layout.floatingSensors,
        bindFloatingSensor(floating, layer.bindings),
      ],
      physicalKeys: layout.physicalKeys,
    );

    KeyboardLayer change(KeyboardLayer layer) {
      if ((layer.layoutId ?? resolvedDefaultLayoutId) != layoutId) return layer;
      final bound = layer.copyWith(
        sensorBindings: {floating.id: ?binding, ...layer.sensorBindings},
      );
      return layer.layout == null ? bound : bound.withRowsLayout(changed);
    }

    return copyWith(
      sensors: {...sensors, floating.id: sensor},
      layouts: [
        for (final candidate in _layouts)
          if (candidate.id == layoutId) changed else candidate,
      ],
      layers: [for (final candidate in layers) change(candidate)],
    );
  }

  /// A copy with every binding of every layer replaced by what [transform]
  /// returns.
  Keymap mapBindings(
    KeyBinding Function(String layerName, String id, KeyBinding key) transform,
  ) {
    return copyWith(
      layers: [
        for (final layer in layers)
          layer.mapBindings((id, key) => transform(layer.name, id, key)),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Keymap &&
          other.name == name &&
          other._defaultLayerName == _defaultLayerName &&
          other.defaultLayoutId == defaultLayoutId &&
          const ListEquality<KeyboardLayout>().equals(
            other._layouts,
            _layouts,
          ) &&
          const ListEquality<KeyboardLayer>().equals(other.layers, layers) &&
          const ListEquality<ConditionalLayer>().equals(
            other.conditionalLayers,
            conditionalLayers,
          ) &&
          const ListEquality<KeyCombo>().equals(other.combos, combos) &&
          const DeepCollectionEquality().equals(other.sensors, sensors);

  @override
  int get hashCode => Object.hash(
    name,
    _defaultLayerName,
    defaultLayoutId,
    const ListEquality<KeyboardLayout>().hash(_layouts),
    const ListEquality<KeyboardLayer>().hash(layers),
    const ListEquality<ConditionalLayer>().hash(conditionalLayers),
    const ListEquality<KeyCombo>().hash(combos),
    const DeepCollectionEquality().hash(sensors),
  );
}
