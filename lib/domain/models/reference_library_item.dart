import 'dart:typed_data';

/// One accepted reference sample together with its saved small photo.
///
/// Reference photos live for the lifetime of the key profile and are removed
/// when the profile is deleted or its references are replaced.
class ReferenceLibraryItem {
  const ReferenceLibraryItem({
    required this.sampleIndex,
    required this.vector,
    required this.createdAtMs,
    this.thumbnailJpeg,
    this.diagnosticJpeg,
  });

  final int sampleIndex;
  final List<double> vector;
  final int createdAtMs;

  /// Small colour photo captured when this reference was enrolled.
  final Uint8List? thumbnailJpeg;

  /// Debug detection overlay for this exact reference shot, when available.
  final Uint8List? diagnosticJpeg;

  bool get hasPhoto => thumbnailJpeg != null && thumbnailJpeg!.isNotEmpty;
}

/// Photo payload supplied while saving a profile and its references.
class ReferencePhotoData {
  const ReferencePhotoData({
    required this.sampleIndex,
    required this.createdAtMs,
    this.thumbnailJpeg,
    this.diagnosticJpeg,
  });

  final int sampleIndex;
  final int createdAtMs;
  final Uint8List? thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
}
