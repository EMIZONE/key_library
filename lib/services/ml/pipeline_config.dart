import '../../domain/models/key_type.dart';

/// Active deterministic pipeline for identifying keys from teeth geometry.
///
/// Version 16 adds focus/sharpness cues for defocused complex backgrounds
/// (blurry background patches are dropped while in-focus metal detail is kept
/// and hollow blade silhouettes are reconstructed span-wise), a robust blade
/// tip direction based on the thickest silhouette region (occluded head rims
/// no longer fake a clipped key) and a narrower analysis inset. Adaptive
/// sampling still keeps the rectified blade and descriptor small enough for
/// cooler on-device scanning.
class PipelineContract {
  static const String pipelineId = 'key-blade-geometry-v16.p1';
  static const String preprocessingVersion =
      'quality-gated-contrast-grouped-v16';

  /// Size of the rectified blade used by the teeth descriptor.
  static const int bladeInputSize = 384;

  /// 384 adaptively placed depth points for each of the two blade edges.
  static const int dimensions = 768;
  static const int analysisSize = 768;
  static const double guideCropFraction = 0.86;
  static const double keyFrameFraction = 0.86;
  static const int teethProfileColumns = 384;
  static const List<int> maskedBackgroundRgb = <int>[235, 235, 235];

  // Dimple key (face pattern) pipeline. 24 × 48 (1152 values) gradient
  // fingerprint of the rectified channel around the dimple relief.
  // Detected dimple circles are kept only for visual diagnostics and the
  // capture gate; they do not drive the comparison.
  static const String dimplePipelineId = 'key-dimple-v6.p1';
  static const String dimplePreprocessingVersion = 'dimple-channel-gradient-v6';
  static const int dimpleDimensions = 1152;
  static const int dimpleGridColumns = 24;
  static const int dimpleGridRows = 48;
  static const int dimpleFaceSize = 512;
  static const int dimpleStripWidth = 96;
  static const int dimpleStripHeight = 256;
}

/// Active embedding pipeline for a key geometry type.
String pipelineIdForKeyType(KeyType type) => type == KeyType.dimple
    ? PipelineContract.dimplePipelineId
    : PipelineContract.pipelineId;

int dimensionsForKeyType(KeyType type) => type == KeyType.dimple
    ? PipelineContract.dimpleDimensions
    : PipelineContract.dimensions;
