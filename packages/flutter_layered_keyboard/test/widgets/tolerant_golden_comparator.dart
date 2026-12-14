import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Allows minor cross-platform font anti-aliasing differences (e.g. macOS vs
/// Linux Skia) while still failing on real visual or layout regressions.
class TolerantGoldenComparator extends LocalFileComparator {
  /// Compares goldens up to [threshold] of differing pixels.
  TolerantGoldenComparator(super.testFile, {required this.threshold});

  /// The largest share of differing pixels that still passes, from 0 to 1.
  final double threshold;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (!result.passed && result.diffPercent <= threshold) {
      return true;
    }
    if (!result.passed) {
      final error = await generateFailureOutput(result, golden, basedir);
      throw FlutterError(error);
    }
    return true;
  }
}
