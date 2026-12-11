import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../icons/keyboard_icons.dart';
import '../layout/floating_region.dart';
import '../layout/keyboard_layout.dart';
import 'conditional_layer.dart';
import 'key_binding.dart';
import 'key_id.dart';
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
class KeyboardKeymap {
  /// Creates a keymap. [layers] must contain [defaultLayerName].
  ///
  /// The optional `layouts` argument holds layouts written as trees. A
  /// [KeyboardLayer.rows] layer brings its own, which this keymap collects too.
  /// A layer with a null layoutId shows [defaultLayoutId], or else the default
  /// layer's layout.
  const KeyboardKeymap({
    required this.name,
    required this.layers,
    required this.defaultLayerName,
    this._layouts = const {},
    this.defaultLayoutId,
    this.conditionalLayers = const [],
    this.sensors = const {},
  });

  /// The name of this keymap.
  final String name;

  /// The layers by name.
  final Map<String, KeyboardLayer> layers;

  /// The layer shown first.
  final String defaultLayerName;

  /// The layout a layer with a null layoutId shows.
  ///
  /// Null uses the default layer's layout, or the first layout there is.
  final String? defaultLayoutId;

  /// Rules such as: with `lower` and `raise` active, add `adjust`.
  final List<ConditionalLayer> conditionalLayers;

  /// The touchpads, sticks, wheels, knobs and other controls, by id.
  ///
  /// A sensor is shown in every region slot with its id.
  final Map<String, KeyboardSensor> sensors;

  final Map<String, KeyboardLayout> _layouts;

  /// Every layout of this keymap, by id.
  ///
  /// It holds the layouts given to the constructor and those that
  /// [KeyboardLayer.rows] layers built.
  Map<String, KeyboardLayout> get layouts =>
      _layoutsCache[this] ??= _collectLayouts();

  // The class is const, so what is derived from it is cached beside it.
  static final Expando<Map<String, KeyboardLayout>> _layoutsCache = Expando();

  Map<String, KeyboardLayout> _collectLayouts() {
    final all = Map<String, KeyboardLayout>.of(_layouts);
    for (final layer in layers.values) {
      final layout = layer.layout;
      final id = layer.layoutId;
      if (layout != null && id != null) all[id] = layout;
    }
    return Map<String, KeyboardLayout>.unmodifiable(all);
  }

  /// The id of the layout a layer with a null layoutId shows.
  String? get resolvedDefaultLayoutId {
    final explicit = defaultLayoutId;
    if (explicit != null) return explicit;
    final defaultLayer = layers[defaultLayerName];
    if (defaultLayer?.layoutId != null) return defaultLayer!.layoutId;
    return layouts.keys.firstOrNull;
  }

  /// The layout named [layoutId], or [resolvedDefaultLayoutId] for null.
  KeyboardLayout? layoutFor(String? layoutId) =>
      layouts[layoutId ?? resolvedDefaultLayoutId];

  /// The height of the tallest layout, in row units, pinned rows included.
  ///
  /// It is the keymap-wide height: a keyboard sized to it never resizes when
  /// it switches layers. Zero when the keymap has no layouts.
  double get bodyUnits => layouts.values.fold(
    0.0,
    (tallest, layout) =>
        math.max(tallest, layout.intrinsicUnits + layout.pinnedUnits),
  );

  /// The layer named [defaultLayerName], or the first layer if there is none.
  ///
  /// Throws a [StateError] if there are no layers.
  KeyboardLayer get defaultLayer {
    if (layers.isEmpty) {
      throw StateError('KeyboardKeymap "$name" has no layers');
    }
    return layers[defaultLayerName] ?? layers.values.first;
  }

  /// The layer named [layerName], or [defaultLayer] if there is none.
  KeyboardLayer layerFor(String layerName) {
    return layers[layerName] ?? defaultLayer;
  }

  /// Checks that every layer finds its layout and every binding its slot.
  ///
  /// Throws an [ArgumentError] for a layer that names a layout the keymap does
  /// not have, two layouts with one id that differ, a key binding that has
  /// neither a slot in its layer's layout nor a sensor that presses it, a
  /// sensor without a region slot in any layout, a sensor binding without a
  /// sensor or that its sensor does not support, options out of range, and an
  /// invalid layout tree. A slot without a binding is not an error: it is empty
  /// space.
  void validate() {
    if (layers.isEmpty) {
      throw StateError('KeyboardKeymap "$name" has no layers');
    }
    final declared = Map<String, KeyboardLayout>.of(_layouts);
    for (final layer in layers.values) {
      final embedded = layer.layout;
      final id = layer.layoutId;
      if (embedded != null && id != null) {
        if (declared.putIfAbsent(id, () => embedded) != embedded) {
          throw ArgumentError.value(
            id,
            'KeyboardKeymap "$name"',
            'Two different layouts have the id "$id"',
          );
        }
      }
    }

    final all = layouts;
    for (final entry in all.entries) {
      entry.value.validate();
    }

    _validateSensors();
    final pressKeys = {for (final sensor in sensors.values) ?sensor.pressKey};
    for (final layer in layers.values) {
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
        if (!slots.contains(id) && !pressKeys.contains(id)) {
          throw ArgumentError.value(
            id.value,
            'layer "${layer.name}"',
            'Binding "${id.value}" has no slot in layout "${layout.id}", and '
                'no sensor presses it',
          );
        }
      }
      for (final MapEntry(key: id, value: binding)
          in layer.sensorBindings.entries) {
        _validateSensorBinding(layer, id, binding);
      }
    }

    final defaultId = resolvedDefaultLayoutId;
    if (defaultId != null && !all.containsKey(defaultId)) {
      throw ArgumentError.value(
        defaultId,
        'KeyboardKeymap "$name"',
        'Unknown default layout id "$defaultId"',
      );
    }
  }

  void _validateSensors() {
    final regionIds = {
      for (final layout in layouts.values) ...layout.regionIds,
    };
    for (final MapEntry(key: id, value: sensor) in sensors.entries) {
      if (!regionIds.contains(id)) {
        throw ArgumentError.value(
          id,
          'KeyboardKeymap "$name"',
          'Sensor "$id" has no region slot in any layout',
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
  KeyboardKeymap copyWith({
    String? name,
    Map<String, KeyboardLayer>? layers,
    String? defaultLayerName,
    Map<String, KeyboardLayout>? layouts,
    String? defaultLayoutId,
    List<ConditionalLayer>? conditionalLayers,
    Map<String, KeyboardSensor>? sensors,
  }) {
    return KeyboardKeymap(
      name: name ?? this.name,
      layers: layers ?? this.layers,
      defaultLayerName: defaultLayerName ?? this.defaultLayerName,
      layouts: layouts ?? _layouts,
      defaultLayoutId: defaultLayoutId ?? this.defaultLayoutId,
      conditionalLayers: conditionalLayers ?? this.conditionalLayers,
      sensors: sensors ?? this.sensors,
    );
  }

  /// A copy with [layer] added, replacing one of the same name.
  KeyboardKeymap withLayer(KeyboardLayer layer) {
    return copyWith(layers: {...layers, layer.name: layer});
  }

  /// A copy with every key icon redrawn from [fontFamily].
  ///
  /// Each binding's icon (and active icon) keeps its glyph and takes the
  /// new family, as [KeyboardIcons.inFontFamily] does: pass
  /// `'MaterialSymbolsOutlined'` or `'MaterialSymbolsSharp'` to restyle
  /// the built-in keymaps' rounded glyphs. Sensor icons are not keys
  /// and keep their own families.
  KeyboardKeymap withIconFontFamily(String fontFamily) {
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
      layers: {
        for (final entry in layers.entries)
          entry.key: entry.value.copyWith(
            bindings: {
              for (final binding in entry.value.bindings.entries)
                binding.key: remap(binding.value),
            },
          ),
      },
    );
  }

  /// A copy without the layer named [layerName].
  KeyboardKeymap withoutLayer(String layerName) {
    final nextLayers = Map<String, KeyboardLayer>.of(layers)..remove(layerName);
    return copyWith(layers: nextLayers);
  }

  /// A copy with [sensor] in a [floating] region between keys of a layer.
  ///
  /// It works on any keymap, a built-in one too, and on any layout. The keys
  /// are named by slot id, by their own id or by the character they type:
  ///
  /// ```dart
  /// final keymap = myKeymap.withFloatingRegion(
  ///   const FloatingRegion(
  ///     'stick',
  ///     between: [KeyId('j'), KeyId('k'), KeyId('n'), KeyId('m')],
  ///   ),
  ///   const PointingStickSensor(),
  ///   binding: const DirectionBinding.arrows(),
  /// );
  /// ```
  ///
  /// [layerName] is the layer to change, or null for the default one. Other
  /// layers with the same layout get the region and the [binding] too, because
  /// the cut keycaps belong to the layout. A layer that binds the sensor
  /// already keeps its binding.
  ///
  /// Throws an [ArgumentError] when the layer, its layout or a key is missing,
  /// when the layout already has a region or key with the region's id, or when
  /// the keymap has another sensor with it.
  KeyboardKeymap withFloatingRegion(
    FloatingRegion floating,
    KeyboardSensor sensor, {
    SensorBinding? binding,
    String? layerName,
  }) {
    if ((sensors[floating.id] ?? sensor) != sensor) {
      throw ArgumentError.value(
        floating.id,
        'floating',
        'KeyboardKeymap "$name" has another sensor with this id',
      );
    }
    final layer = layers[layerName ?? defaultLayerName];
    final defaultLayoutId = resolvedDefaultLayoutId;
    final layoutId = layer?.layoutId ?? defaultLayoutId;
    final layout = layouts[layoutId];
    if (layer == null || layout == null) {
      throw ArgumentError.value(
        layerName ?? defaultLayerName,
        'layerName',
        'KeyboardKeymap "$name" has no such layer with a layout',
      );
    }
    final changed = KeyboardLayout.validated(
      layout.id,
      layout.root,
      pinnedRoot: layout.pinnedRoot,
      floatingRegions: [
        ...layout.floatingRegions,
        bindFloatingRegion(floating, layer.bindings),
      ],
    );

    KeyboardLayer change(KeyboardLayer layer) {
      if ((layer.layoutId ?? defaultLayoutId) != layoutId) return layer;
      final bound = layer.copyWith(
        sensorBindings: {floating.id: ?binding, ...layer.sensorBindings},
      );
      return layer.layout == null ? bound : bound.withRowsLayout(changed);
    }

    return copyWith(
      sensors: {...sensors, floating.id: sensor},
      layouts: {
        for (final MapEntry(:key, :value) in _layouts.entries)
          key: key == layoutId ? changed : value,
      },
      layers: {
        for (final MapEntry(:key, :value) in layers.entries) key: change(value),
      },
    );
  }

  /// A copy with every binding of every layer replaced by what [transform]
  /// returns.
  KeyboardKeymap mapBindings(
    KeyBinding Function(String layerName, KeyId id, KeyBinding key) transform,
  ) {
    return copyWith(
      layers: layers.map(
        (layerName, layer) => MapEntry(
          layerName,
          layer.mapBindings((id, key) => transform(layerName, id, key)),
        ),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardKeymap &&
          other.name == name &&
          other.defaultLayerName == defaultLayerName &&
          other.defaultLayoutId == defaultLayoutId &&
          const DeepCollectionEquality().equals(other._layouts, _layouts) &&
          const DeepCollectionEquality().equals(other.layers, layers) &&
          const ListEquality<ConditionalLayer>().equals(
            other.conditionalLayers,
            conditionalLayers,
          ) &&
          const DeepCollectionEquality().equals(other.sensors, sensors);

  @override
  int get hashCode => Object.hash(
    name,
    defaultLayerName,
    defaultLayoutId,
    const DeepCollectionEquality().hash(_layouts),
    const DeepCollectionEquality().hash(layers),
    const ListEquality<ConditionalLayer>().hash(conditionalLayers),
    const DeepCollectionEquality().hash(sensors),
  );
}
