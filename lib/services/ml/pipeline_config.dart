import '../../domain/models/key_type.dart';
import '../../domain/models/pipeline_manifest.dart';

/// Active deterministic pipeline for identifying keys from teeth geometry.
///
/// Version 4 uses adaptive sampling to spend fewer points on flat blade
/// sections and more points around tooth transitions, while keeping the
/// rectified blade and descriptor small enough for cooler on-device scanning.
class PipelineContract {
  static const String pipelineId = 'key-blade-geometry-v12.p1';
  static const String preprocessingVersion =
      'quality-gated-contrast-grouped-v12';
  static const String modelAsset = 'assets/models/key_embedding_v1.tflite';
  static const String manifestAsset = 'assets/models/key_embedding_v1.json';

  /// Tensor input size of the bundled, currently unused neural model.
  static const int inputSize = 224;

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

/// Frozen contract of the historical neural model bundled with the app.
///
/// The deterministic teeth pipeline no longer executes this model. Keeping
/// its original manifest contract separate lets the asset remain valid while
/// the geometry descriptor evolves independently.
class NeuralModelContract {
  const NeuralModelContract._();

  static const String pipelineId = 'key-blade-geometry-v2.p1';
  static const String preprocessingVersion = 'adaptive-blade-geometry-v2';
  static const int dimensions = 576;
  static const int analysisSize = 768;
  static const int bladeInputSize = 320;
  static const int teethProfileColumns = 288;
  static const double guideCropFraction = 0.86;
  static const double keyFrameFraction = 0.86;
  static const List<int> maskedBackgroundRgb = <int>[235, 235, 235];

  static const TensorContract expectedInput = TensorContract(
    name: 'image',
    shape: <int>[1, 224, 224, 3],
    dtype: 'float32',
  );

  static const TensorContract expectedOutput = TensorContract(
    name: 'embedding',
    shape: <int>[1, 576],
    dtype: 'float32',
  );
}
