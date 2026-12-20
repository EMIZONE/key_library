import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/models/processed_key_image.dart';
import '../../domain/ports/embedding_extractor.dart';
import '../../domain/ports/image_preprocessor.dart';
import 'ml_worker_client.dart';
import 'pipeline_config.dart';
import 'worker_protocol.dart';

/// Worker-backed preprocessor for the dimple-face pipeline.
class WorkerDimpleImagePreprocessor implements ImagePreprocessor {
  const WorkerDimpleImagePreprocessor(this._client);

  final MlWorkerClient _client;

  @override
  Future<PreprocessOutcome> process(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    final result = await _client.preprocessDimple(jpegBytes, region: region);
    final image = result.image;
    if (image != null) {
      return PreprocessSuccess(
        image,
        thumbnailJpeg: result.thumbnailJpeg,
        diagnosticJpeg: result.diagnosticJpeg,
      );
    }
    return PreprocessFailure(CaptureQuality(result.issues));
  }
}

/// Worker-backed descriptor extractor for the dimple-face pipeline.
class WorkerDimpleEmbeddingExtractor implements EmbeddingExtractor {
  WorkerDimpleEmbeddingExtractor(this._client);

  final MlWorkerClient _client;

  @override
  String get pipelineId => PipelineContract.dimplePipelineId;

  @override
  int get dimensions => PipelineContract.dimpleDimensions;

  @override
  Future<void> initialize() async {
    final result = await _client.initialize();
    if (!result.modelAvailable) {
      throw ModelUnavailableException(
        result.modelError ?? 'The bundled embedding model is unavailable.',
      );
    }
  }

  @override
  Future<List<double>> embed(ProcessedKeyImage image) async {
    try {
      return await _client.embedDimple(image);
    } on WorkerException catch (error) {
      if (error.isModelUnavailable) {
        throw ModelUnavailableException(error.message);
      }
      throw StateError(error.message);
    }
  }

  @override
  Future<void> dispose() async {}
}
