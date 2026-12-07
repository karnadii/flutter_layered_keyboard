import 'package:flutter/widgets.dart';

import '../models/key_label_builder.dart';

/// Runs a [KeyLabelBuilder] with the ambient text and icon colors set to the
/// color it was given.
///
/// The builder keeps the constraints of the surface, so it can measure the
/// room it has.
class CustomKeyLabel extends StatelessWidget {
  /// Creates the content of [builder].
  const CustomKeyLabel({super.key, required this.builder, required this.info});

  /// Builds the content.
  final KeyLabelBuilder builder;

  /// What the builder is told.
  final KeyLabelInfo info;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: TextStyle(color: info.color),
      child: IconTheme.merge(
        data: IconThemeData(color: info.color),
        child: Builder(builder: (context) => builder(context, info)),
      ),
    );
  }
}
