/// Identifies a logical key across layers.
///
/// A transparent key with an id falls through to the nearest key with the same
/// id, wherever it sits in the layer below. A key without an id falls through
/// to the same slot id instead, which a rows-built layer names by position.
///
/// When several keys in one layer share an id, the first in reading order
/// wins, and transparent keys are skipped. The highest layer below is always
/// searched first.
///
/// ```dart
/// // On the symbols layer, this slot shows the spacebar of the layer below,
/// // even if the two layers arrange their keys differently.
/// KeyBinding.transparent(id: const KeyId('space'))
/// ```
extension type const KeyId(String value) implements Object {}
