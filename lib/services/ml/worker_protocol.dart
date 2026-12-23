import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import '../../domain/models/processed_key_image.dart';

class WorkerException implements Exception {
  const WorkerException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'WorkerException($code): $message';
}

class PreprocessWorkerResult {
  const PreprocessWorkerResult.success(
    ProcessedKeyImage this.image, {
    this.thumbnailJpeg,
    this.diagnosticJpeg,
    this.originalJpeg,
    this.originalWidth,
    this.originalHeight,
  }) : issues = const <CaptureIssue>[];

  const PreprocessWorkerResult.failure(this.issues)
    : image = null,
      thumbnailJpeg = null,
      diagnosticJpeg = null,
      originalJpeg = null,
      originalWidth = null,
      originalHeight = null;

  final ProcessedKeyImage? image;
  final List<CaptureIssue> issues;
  final Uint8List? thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
  final Uint8List? originalJpeg;
  final int? originalWidth;
  final int? originalHeight;
}

// ignore_for_file: unused_element

List<int> normalizeByteList(Object? value) {
  if (value is Uint8List) return value;
  if (value is List<int>) return value;
  if (value is List) return value.cast<int>();
  return const <int>[];
}
