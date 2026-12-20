import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import '../../domain/models/processed_key_image.dart';

class ModelUnavailableException implements Exception {
  const ModelUnavailableException(this.message);

  final String message;

  @override
  String toString() => 'ModelUnavailableException: $message';
}

class WorkerException implements Exception {
  const WorkerException(this.code, this.message);

  final String code;
  final String message;

  bool get isModelUnavailable => code == 'modelUnavailable';

  @override
  String toString() => 'WorkerException($code): $message';
}

class MlWorkerStartResult {
  const MlWorkerStartResult({
    required this.modelAvailable,
    required this.modelError,
  });

  final bool modelAvailable;
  final String? modelError;
}

class PreprocessWorkerResult {
  const PreprocessWorkerResult.success(
    ProcessedKeyImage this.image, {
    this.thumbnailJpeg,
    this.diagnosticJpeg,
  }) : issues = const <CaptureIssue>[];

  const PreprocessWorkerResult.failure(this.issues)
    : image = null,
      thumbnailJpeg = null,
      diagnosticJpeg = null;

  final ProcessedKeyImage? image;
  final List<CaptureIssue> issues;
  final Uint8List? thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
}

List<int> normalizeByteList(Object? value) {
  if (value is Uint8List) return value;
  if (value is List<int>) return value;
  if (value is List) return value.cast<int>();
  return const <int>[];
}
