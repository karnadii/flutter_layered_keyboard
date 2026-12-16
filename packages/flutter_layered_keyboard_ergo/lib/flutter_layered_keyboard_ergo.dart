/// Ergogen-style key placement for `flutter_layered_keyboard`.
///
/// Build an `ErgoConfig` in Dart, or parse the `points` section of
/// an Ergogen YAML config with `ErgoConfig.parseYaml`, then resolve
/// it into millimetre points and a core layout:
///
/// ```dart
/// import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
///
/// final config = ErgoConfig.parseYaml(source);
/// final result = config.resolve();
/// final layout = result.toLayout();
/// ```
library;

export 'src/ergo_anchor.dart';
export 'src/ergo_config.dart';
export 'src/ergo_exceptions.dart';
export 'src/ergo_key.dart';
export 'src/ergo_point.dart' hide ergoValidateUnit;
export 'src/ergo_units.dart';
