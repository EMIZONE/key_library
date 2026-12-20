import 'dart:typed_data';

/// Low-resolution scan photos are kept for seven days and then purged.
const int scanHistoryRetentionMs = 7 * 24 * 60 * 60 * 1000;

enum ScanHistoryKind { identify, reference }

/// One short-lived review entry. Photos stay in app-private storage only.
class ScanHistoryEntry {
  const ScanHistoryEntry({
    this.id,
    required this.createdAtMs,
    required this.kind,
    this.profileId,
    this.keywayCode,
    this.resultLabel,
    this.similarity,
    required this.pipelineId,
    required this.thumbnailJpeg,
    this.diagnosticJpeg,
  });

  final int? id;
  final int createdAtMs;
  final ScanHistoryKind kind;
  final int? profileId;
  final String? keywayCode;
  final String? resultLabel;
  final double? similarity;
  final String pipelineId;
  final Uint8List thumbnailJpeg;

  /// Debug detection overlay showing the mask, blade window, and edge points.
  final Uint8List? diagnosticJpeg;
}
