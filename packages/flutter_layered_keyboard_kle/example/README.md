# flutter_layered_keyboard_kle_example

A KLE layout written in Dart with `Kle.key` and `Kle.props`, resolved with
`KleDocument.resolve`, shown in a `KeymapView` with the stacked legend
layout, and exported back with `toSource`. Run it with `flutter run` after
`flutter pub get`.

Custom Dart key IDs are kept by `resolve()`, but KLE source cannot carry
them. Export and reimport preserves geometry, legends, and supported KLE
properties; reimport assigns positional IDs.
