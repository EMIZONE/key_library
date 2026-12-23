import 'dart:typed_data';

import '../models/capture_quality.dart';
import '../models/capture_region.dart';
import '../models/processed_key_image.dart';

sealed class PreprocessOutcome {
  const PreprocessOutcome();
}

class PreprocessSuccess extends PreprocessOutcome {
  const PreprocessSuccess(
    this.image, {
    this.thumbnailJpeg,
    this.diagnosticJpeg,
    this.originalJpeg,
    this.originalWidth,
    this.originalHeight,
  });

  final ProcessedKeyImage image;

  /// Low-resolution review photo for app-private scan history.
  final Uint8List? thumbnailJpeg;

  /// Debug overlay showing the selected mask, blade window, and edge points.
  final Uint8List? diagnosticJpeg;

  /// High-quality reference copy (max 1920 px, JPEG q88) kept for re-scans.
  final Uint8List? originalJpeg;
  final int? originalWidth;
  final int? originalHeight;
}

class PreprocessFailure extends PreprocessOutcome {
  const PreprocessFailure(this.quality);

  final CaptureQuality quality;
}

abstract class ImagePreprocessor {
  /// Processes a captured photo. When [region] is provided it is the
  /// normalized area of the oriented image that was shown inside the guide.
  Future<PreprocessOutcome> process(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  });
}
