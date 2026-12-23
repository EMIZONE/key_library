import 'dart:typed_data';

import 'capture_region.dart';
import 'key_profile.dart';
import 'keyring.dart';

/// Portable copy of the catalog used by backup export/import.
class CatalogSnapshot {
  const CatalogSnapshot({
    required this.profiles,
    required this.keyrings,
    required this.memberships,
    required this.embeddings,
    required this.samples,
    required this.photos,
    this.originals = const <SnapshotReferenceOriginal>[],
  });

  final List<KeyProfile> profiles;
  final List<Keyring> keyrings;

  /// Profile id -> keyring ids.
  final Map<int, Set<int>> memberships;
  final List<SnapshotEmbedding> embeddings;
  final List<SnapshotReferenceSample> samples;
  final List<SnapshotReferencePhoto> photos;
  final List<SnapshotReferenceOriginal> originals;
}

class SnapshotReferenceOriginal {
  const SnapshotReferenceOriginal({
    required this.profileId,
    required this.sampleIndex,
    required this.jpegBytes,
    required this.width,
    required this.height,
    required this.createdAtMs,
    this.captureRegion,
  });

  final int profileId;
  final int sampleIndex;
  final Uint8List jpegBytes;
  final int width;
  final int height;
  final CaptureRegion? captureRegion;
  final int createdAtMs;
}

class SnapshotEmbedding {
  const SnapshotEmbedding({
    required this.profileId,
    required this.pipelineId,
    required this.dimensions,
    required this.sampleCount,
    required this.vector,
  });

  final int profileId;
  final String pipelineId;
  final int dimensions;
  final int sampleCount;
  final List<double> vector;
}

class SnapshotReferenceSample {
  const SnapshotReferenceSample({
    required this.profileId,
    required this.pipelineId,
    required this.dimensions,
    required this.sampleIndex,
    required this.vector,
    required this.createdAtMs,
  });

  final int profileId;
  final String pipelineId;
  final int dimensions;
  final int sampleIndex;
  final List<double> vector;
  final int createdAtMs;
}

class SnapshotReferencePhoto {
  const SnapshotReferencePhoto({
    required this.profileId,
    required this.pipelineId,
    required this.sampleIndex,
    required this.thumbnailJpeg,
    required this.diagnosticJpeg,
    required this.createdAtMs,
  });

  final int profileId;
  final String pipelineId;
  final int sampleIndex;
  final Uint8List thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
  final int createdAtMs;
}
