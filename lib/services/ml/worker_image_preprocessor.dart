import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/ports/image_preprocessor.dart';
import 'ml_worker_client.dart';

class WorkerImagePreprocessor implements ImagePreprocessor {
  const WorkerImagePreprocessor(this._client);

  final MlWorkerClient _client;

  @override
  Future<PreprocessOutcome> process(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    final result = await _client.preprocess(jpegBytes, region: region);
    final image = result.image;
    if (image != null) {
      return PreprocessSuccess(
        image,
        thumbnailJpeg: result.thumbnailJpeg,
        diagnosticJpeg: result.diagnosticJpeg,
        originalJpeg: result.originalJpeg,
        originalWidth: result.originalWidth,
        originalHeight: result.originalHeight,
      );
    }
    return PreprocessFailure(CaptureQuality(result.issues));
  }
}
