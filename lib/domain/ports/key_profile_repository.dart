import '../models/catalog_snapshot.dart';
import '../models/key_profile.dart';
import '../models/keyring.dart';
import '../models/reference_library_item.dart';

class EmbeddingVectorRow {
  const EmbeddingVectorRow({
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

class EmbeddingPage {
  const EmbeddingPage({
    required this.rows,
    required this.nextAfterProfileId,
    required this.hasMore,
  });

  final List<EmbeddingVectorRow> rows;
  final int nextAfterProfileId;
  final bool hasMore;
}

abstract class KeyProfileRepository {
  Future<List<KeyProfile>> listProfiles();

  Future<KeyProfile?> getProfile(int id);

  Future<Map<int, KeyProfile>> getProfilesByIds(List<int> ids);

  Future<int> countProfiles();

  Future<int> countEmbeddings({
    required String pipelineId,
    required int dimensions,
  });

  Future<int> countProfilesMissingEmbedding({
    required String pipelineId,
    required int dimensions,
  });

  Future<bool> hasEmbedding(
    int profileId, {
    required String pipelineId,
    required int dimensions,
  });

  /// Saves profile metadata and a centroid embedding only.
  ///
  /// Prefer [saveProfileWithReferences] for new enrollments so individual
  /// accepted references are kept for verification during identification.
  Future<KeyProfile> saveProfileWithEmbedding({
    required KeyProfile profile,
    required String pipelineId,
    required int dimensions,
    required int sampleCount,
    required List<double> vector,
  });

  /// Atomically saves profile metadata, the centroid embedding, and two to
  /// five unit-length accepted references. Replaces prior references for the
  /// same profile and pipeline only after every input has been validated.
  Future<KeyProfile> saveProfileWithReferences({
    required KeyProfile profile,
    required String pipelineId,
    required int dimensions,
    required List<double> centroid,
    required List<List<double>> references,
    List<ReferencePhotoData> referencePhotos = const <ReferencePhotoData>[],
    List<ReferenceOriginalData> referenceOriginals =
        const <ReferenceOriginalData>[],
  });

  /// High-quality source photos kept for future pipeline re-scans.
  Future<List<ReferenceOriginalData>> readReferenceOriginals(int profileId);

  /// Loads accepted reference vectors together with their persistent small
  /// photos, ordered by sample index. References without photos are included
  /// with a null thumbnail.
  Future<List<ReferenceLibraryItem>> readReferenceLibrary({
    required int profileId,
    required String pipelineId,
    required int dimensions,
  });

  /// Loads accepted reference vectors for the given profiles, ordered by
  /// sample index. Profiles saved without individual references return none.
  Future<Map<int, List<List<double>>>> readReferenceVectors({
    required List<int> profileIds,
    required String pipelineId,
    required int dimensions,
  });

  Future<KeyProfile> updateProfileMetadata(KeyProfile profile);

  Future<void> deleteProfile(int id);

  /// Lists user-defined keyrings ("llaveros") ordered by creation.
  Future<List<Keyring>> listKeyrings();

  /// Creates a keyring with a trimmed, non-empty name and optional colour.
  Future<Keyring> createKeyring({required String name, int? colorValue});

  /// Renames or recolours an existing keyring.
  Future<Keyring> updateKeyring(Keyring keyring);

  /// Deletes only the keyring grouping; member keys are never deleted.
  Future<void> deleteKeyring(int id);

  /// Persists the catalog order of keyrings; ids not listed keep their order
  /// after the listed ones.
  Future<void> reorderKeyrings(List<int> orderedIds);

  /// Returns every profile's keyring memberships: profile id -> keyring ids.
  Future<Map<int, Set<int>>> readAllProfileKeyrings();

  /// Returns the keyring ids that contain [profileId].
  Future<Set<int>> readProfileKeyrings(int profileId);

  /// Replaces the full set of keyrings a profile belongs to.
  Future<void> setProfileKeyrings(int profileId, Set<int> keyringIds);

  /// Non-sensitive app preferences stored as key/value pairs.
  Future<Map<String, String>> readAppSettings();

  Future<void> writeAppSetting(String key, String value);

  /// Full catalog snapshot for backup export.
  Future<CatalogSnapshot> exportCatalogSnapshot();

  /// Atomically replaces all catalog data with [snapshot].
  Future<void> replaceCatalogSnapshot(CatalogSnapshot snapshot);

  /// Deletes every key, keyring, reference, photo and embedding.
  Future<void> deleteAllCatalogData();

  Future<EmbeddingPage> readEmbeddingPage({
    required String pipelineId,
    required int dimensions,
    required int afterProfileId,
    required int limit,
  });
}
