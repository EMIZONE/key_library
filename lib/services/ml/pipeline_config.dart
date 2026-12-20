import '../../domain/models/key_type.dart';

/// Active deterministic pipeline for identifying keys from teeth geometry.
///
/// Version 12 uses adaptive sampling to spend fewer points on flat blade
/// sections and more points around tooth transitions, while keeping the
/// rectified blade and descriptor small enough for cooler on-device scanning.
class PipelineContract {
  static const String pipelineId = 'key-blade-geometry-v12.p1';
  static const String preprocessingVersion =
      'quality-gated-contrast-grouped-v12';

  /// Size of the rectified blade used by the teeth descriptor.
  static const int bladeInputSize = 384;

  /// 384 adaptively placed depth points for each of the two blade edges.
  static const int dimensions = 768;
  static const int analysisSize = 768;
  static const double guideCropFraction = 0.86;
  static const double keyFrameFraction = 0.86;
  static const int teethProfileColumns = 384;
  static const List<int> maskedBackgroundRgb = <int>[235, 235, 235];

  // Dimple key (face pattern) pipeline. Uses the same 768-value storage
  // format as a 16 × 48 gradient fingerprint of the rectified channel between
  // the two longitudinal guide lines. Detected dimple circles are kept only
  // for visual diagnostics and no longer drive the comparison.
  static const String dimplePipelineId = 'key-dimple-v4.p1';
  static const String dimplePreprocessingVersion = 'dimple-channel-gradient-v4';
  static const int dimpleDimensions = 768;
  static const int dimpleGridColumns = 16;
  static const int dimpleGridRows = 48;
  static const int dimpleFaceSize = 512;
  static const int dimpleStripWidth = 64;
  static const int dimpleStripHeight = 256;
}

/// Active embedding pipeline for a key geometry type.
String pipelineIdForKeyType(KeyType type) => type == KeyType.dimple
    ? PipelineContract.dimplePipelineId
    : PipelineContract.pipelineId;

int dimensionsForKeyType(KeyType type) => type == KeyType.dimple
    ? PipelineContract.dimpleDimensions
    : PipelineContract.dimensions;
