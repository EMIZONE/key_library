import '../../domain/models/key_type.dart';

/// Active deterministic pipeline for identifying keys from teeth geometry.
///
/// Version 20 strengthens complex-background handling (focused key on
/// bright/plain or busy defocused scenes: local-axis corridor reconstruction,
/// top-right opening, largest-body cleanup, significant crosshair anchoring)
/// and flattens the displayed teeth-profile baseline (display only).
///
/// Version 19 fits the blade axis locally around the guide crosshair on
/// focus-built silhouettes (a hand/wrist or bow lobe in focus beside the head
/// no longer tilts the axis and the rectified edges), keeping the version 18
/// focus-detail silhouette, tip/end scan limits and edge detrending.
///
/// Version 18 reconstructs the silhouette from in-focus detail on defocused
/// backgrounds (with span-wise fill constrained to blade-width slices), fits
/// the blade axis on the un-filled edge response, anchors the scan to the
/// detected tip and measures the key end / blade shaft with minimum and
/// maximum scan distances, aligns the frame to the central groove midline,
/// and detrends the residual edge tilt of the teeth profile. Adaptive
/// sampling still keeps the rectified blade and descriptor small enough for
/// cooler on-device scanning.
class PipelineContract {
  static const String pipelineId = 'key-blade-geometry-v20.p1';
  static const String preprocessingVersion =
      'quality-gated-contrast-grouped-v20';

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
