import 'dart:typed_data';

class NormalizedPoint {
  const NormalizedPoint(this.x, this.y);

  final double x;
  final double y;

  bool get isFinite => x.isFinite && y.isFinite;

  @override
  bool operator ==(Object other) =>
      other is NormalizedPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'NormalizedPoint($x, $y)';
}

/// Which silhouette side was identified as the key's straight spine.
enum KeySpineSide { none, top, bottom }

class ProcessedKeyImage {
  ProcessedKeyImage({
    required this.width,
    required this.height,
    required Uint8List rgb,
    required Uint8List mask,
    this.spineSide = KeySpineSide.none,
    this.cacheToken,
  }) : rgb = rgb,
       mask = mask {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Processed image dimensions must be positive.');
    }
    if (this.rgb.length != width * height * 3) {
      throw ArgumentError(
        'RGB buffer length ${this.rgb.length} does not match ${width}x$height.',
      );
    }
    if (this.mask.length != width * height) {
      throw ArgumentError(
        'Mask buffer length ${this.mask.length} does not match ${width}x$height.',
      );
    }
  }

  final int width;
  final int height;
  final Uint8List rgb;
  final Uint8List mask;

  /// Set when the preprocessor found a confident straight spine and levelled
  /// the blade against it. [KeySpineSide.none] selects the centreline fallback.
  final KeySpineSide spineSide;

  /// Opaque handle to the worker-side copy of this image, when the
  /// preprocessor runs in the ML isolate. The descriptor extractor can then
  /// reuse it instead of shipping rgb and mask back to the worker.
  final int? cacheToken;

  int get foregroundPixels {
    var count = 0;
    for (final value in mask) {
      if (value != 0) count++;
    }
    return count;
  }
}
