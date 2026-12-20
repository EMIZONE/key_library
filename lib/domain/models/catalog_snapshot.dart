import 'dart:typed_data';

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
  });

  final List<KeyProfile> profiles;
  final List<Keyring> keyrings;

  /// Profile id -> keyring ids.
  final Map<int, Set<int>> memberships;
  final List<SnapshotEmbedding> embeddings;
  final List<SnapshotReferenceSample> samples;
  final List<SnapshotReferencePhoto> photos;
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
