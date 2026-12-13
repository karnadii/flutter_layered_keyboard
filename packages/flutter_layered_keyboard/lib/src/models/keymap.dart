import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../icons/keyboard_icons.dart';
import '../layout/floating_sensor.dart';
import '../layout/keyboard_layout.dart';
import 'conditional_layer.dart';
import 'key_binding.dart';
import 'keyboard_action.dart';
import 'keyboard_layer.dart';
import 'keyboard_sensor.dart';
import 'sensor_binding.dart';

/// A keyboard layout: named layers and the rules that combine them.
///
/// Keys switch between layers (`&to`, `&mo`, `&tog`, `&sl`), and
/// [conditionalLayers] turn a layer on when others are active.
///
/// The layers show layouts: a [KeyboardLayout] tree with a slot for each key.
/// [KeyboardLayer.rows] builds one from rows of keys and registers it on the
/// keymap; a keymap may also pass its own [layouts].
///
/// [sensors] installs the controls that are not keys, such as a touchpad or a
/// knob. They are the same on every layer; what they do is up to
/// [KeyboardLayer.sensorBindings].
@immutable
class Keymap {
  /// Creates a keymap.
  ///
  /// [layers] are keyed by [KeyboardLayer.name]; [defaultLayerName] defaults
  /// to the first layer's name. The optional [layouts] argument holds layouts
  /// written as trees; a [KeyboardLayer.rows] layer brings its own, which this
  /// keymap collects too. A layer with a null layoutId shows
  /// [defaultLayoutId], or else the default layer's layout.
  const Keymap({
    required this.name,
    required this.layers,
    this._defaultLayerName,
    this._layouts = const [],
    this.defaultLayoutId,
    this.conditionalLayers = const [],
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

  /// Checks that every layer finds its layout and every binding its slot.
  ///
  /// Throws an [ArgumentError] for two layers with one name, two layouts
  /// with one id, a layer that names a layout the keymap does not have, a
  /// key binding that has neither a slot in its layer's layout nor a sensor
  /// that presses it, a sensor without a sensor slot in any layout, a sensor
  /// binding without a sensor or that its sensor does not support, options
  /// out of range, and an invalid layout tree. A slot without a binding is
  /// not an error: it is empty space.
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
  Keymap copyWith({
    String? name,
    List<KeyboardLayer>? layers,
    String? defaultLayerName,
    List<KeyboardLayout>? layouts,
    String? defaultLayoutId,
    List<ConditionalLayer>? conditionalLayers,
    Map<String, KeyboardSensor>? sensors,
  }) {
    return Keymap(
      name: name ?? this.name,
      layers: layers ?? this.layers,
      defaultLayerName: defaultLayerName ?? _defaultLayerName,
      layouts: layouts ?? _layouts,
      defaultLayoutId: defaultLayoutId ?? this.defaultLayoutId,
      conditionalLayers: conditionalLayers ?? this.conditionalLayers,
      sensors: sensors ?? this.sensors,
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
          const DeepCollectionEquality().equals(other.sensors, sensors);

  @override
  int get hashCode => Object.hash(
    name,
    _defaultLayerName,
    defaultLayoutId,
    const ListEquality<KeyboardLayout>().hash(_layouts),
    const ListEquality<KeyboardLayer>().hash(layers),
    const ListEquality<ConditionalLayer>().hash(conditionalLayers),
    const DeepCollectionEquality().hash(sensors),
  );
}
