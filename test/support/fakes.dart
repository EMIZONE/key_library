import 'dart:async';
import 'dart:typed_data';

import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/models/capture_region.dart';
import 'package:offline_key_identifier/domain/models/catalog_snapshot.dart';
import 'package:offline_key_identifier/domain/models/embedding_math.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/keyring.dart';
import 'package:offline_key_identifier/domain/models/processed_key_image.dart';
import 'package:offline_key_identifier/domain/models/reference_library_item.dart';
import 'package:offline_key_identifier/domain/models/scan_history_entry.dart';
import 'package:offline_key_identifier/domain/ports/camera_capture.dart';
import 'package:offline_key_identifier/domain/ports/embedding_extractor.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/ports/key_profile_repository.dart';
import 'package:offline_key_identifier/domain/ports/scan_history_repository.dart';
import 'package:offline_key_identifier/domain/ports/vector_scorer.dart';
import 'package:offline_key_identifier/services/matching/cosine_ranker.dart';

class FakeKeyProfileRepository implements KeyProfileRepository {
  final Map<int, KeyProfile> profiles = <int, KeyProfile>{};
  final Map<int, Map<String, EmbeddingVectorRow>> embeddings =
      <int, Map<String, EmbeddingVectorRow>>{};
  final Map<int, Map<String, List<List<double>>>> referenceSamples =
      <int, Map<String, List<List<double>>>>{};
  final Map<int, Map<String, List<ReferencePhotoData>>> referencePhotos =
      <int, Map<String, List<ReferencePhotoData>>>{};
  final Map<int, Map<int, ReferenceOriginalData>> referenceOriginals =
      <int, Map<int, ReferenceOriginalData>>{};
  final Map<int, Keyring> keyrings = <int, Keyring>{};
  final Map<int, Set<int>> profileKeyrings = <int, Set<int>>{};
  final Map<String, String> appSettings = <String, String>{};
  int _nextKeyringId = 1;
  int _nextId = 1;
  int nowMs = 1000;

  @override
  Future<List<KeyProfile>> listProfiles() async {
    final list = profiles.values.toList()
      ..sort((a, b) {
        final byUpdated = b.updatedAtMs.compareTo(a.updatedAtMs);
        if (byUpdated != 0) return byUpdated;
        return (b.id ?? 0).compareTo(a.id ?? 0);
      });
    return list;
  }

  @override
  Future<KeyProfile?> getProfile(int id) async => profiles[id];

  @override
  Future<Map<int, KeyProfile>> getProfilesByIds(List<int> ids) async {
    return <int, KeyProfile>{
      for (final id in ids)
        if (profiles[id] != null) id: profiles[id]!,
    };
  }

  @override
  Future<int> countProfiles() async => profiles.length;

  @override
  Future<int> countEmbeddings({
    required String pipelineId,
    required int dimensions,
  }) async {
    var count = 0;
    for (final byPipeline in embeddings.values) {
      final row = byPipeline[pipelineId];
      if (row != null && row.dimensions == dimensions) count++;
    }
    return count;
  }

  @override
  Future<int> countProfilesMissingEmbedding({
    required String pipelineId,
    required int dimensions,
  }) async {
    return profiles.length -
        await countEmbeddings(pipelineId: pipelineId, dimensions: dimensions);
  }

  @override
  Future<bool> hasEmbedding(
    int profileId, {
    required String pipelineId,
    required int dimensions,
  }) async {
    final row = embeddings[profileId]?[pipelineId];
    return row != null && row.dimensions == dimensions;
  }

  @override
  Future<KeyProfile> saveProfileWithEmbedding({
    required KeyProfile profile,
    required String pipelineId,
    required int dimensions,
    required int sampleCount,
    required List<double> vector,
  }) async {
    if (!isUnitNorm(vector)) {
      throw ArgumentError('Test repository requires a unit vector.');
    }
    final id = profile.id ?? _nextId++;
    final existing = profiles[id];
    final saved = KeyProfile(
      id: id,
      keywayCode: profile.keywayCode.trim(),
      manufacturer: profile.manufacturer,
      notes: profile.notes,
      colorValue: profile.colorValue,
      keyType: profile.keyType,
      createdAtMs: existing?.createdAtMs ?? nowMs,
      updatedAtMs: nowMs++,
    );
    profiles[id] = saved;
    embeddings.putIfAbsent(id, () => <String, EmbeddingVectorRow>{})
      ..removeWhere((pipeline, _) => pipeline != pipelineId)
      ..[pipelineId] = EmbeddingVectorRow(
        profileId: id,
        pipelineId: pipelineId,
        dimensions: dimensions,
        sampleCount: sampleCount,
        vector: List<double>.unmodifiable(vector),
      );
    referenceSamples.putIfAbsent(id, () => <String, List<List<double>>>{})
      ..removeWhere((pipeline, _) => pipeline != pipelineId)
      ..[pipelineId] = List<List<double>>.generate(
        sampleCount,
        (_) => List<double>.unmodifiable(vector),
        growable: false,
      );
    return saved;
  }

  @override
  Future<KeyProfile> saveProfileWithReferences({
    required KeyProfile profile,
    required String pipelineId,
    required int dimensions,
    required List<double> centroid,
    required List<List<double>> references,
    List<ReferencePhotoData> referencePhotos = const <ReferencePhotoData>[],
    List<ReferenceOriginalData> referenceOriginals =
        const <ReferenceOriginalData>[],
  }) async {
    if (!isUnitNorm(centroid)) {
      throw ArgumentError('Test repository requires a unit centroid.');
    }
    if (references.length < 2 || references.length > 5) {
      throw ArgumentError('Test repository expects 2 to 5 references.');
    }
    for (final reference in references) {
      if (reference.length != dimensions || !isUnitNorm(reference)) {
        throw ArgumentError('Test repository requires unit references.');
      }
    }
    final id = profile.id ?? _nextId++;
    final existing = profiles[id];
    final saved = KeyProfile(
      id: id,
      keywayCode: profile.keywayCode.trim(),
      manufacturer: profile.manufacturer,
      notes: profile.notes,
      colorValue: profile.colorValue,
      keyType: profile.keyType,
      createdAtMs: existing?.createdAtMs ?? nowMs,
      updatedAtMs: nowMs++,
    );
    profiles[id] = saved;
    embeddings.putIfAbsent(id, () => <String, EmbeddingVectorRow>{})
      ..removeWhere((pipeline, _) => pipeline != pipelineId)
      ..[pipelineId] = EmbeddingVectorRow(
        profileId: id,
        pipelineId: pipelineId,
        dimensions: dimensions,
        sampleCount: references.length,
        vector: List<double>.unmodifiable(centroid),
      );
    referenceSamples.putIfAbsent(id, () => <String, List<List<double>>>{})
      ..removeWhere((pipeline, _) => pipeline != pipelineId)
      ..[pipelineId] = <List<double>>[
        for (final reference in references)
          List<double>.unmodifiable(reference),
      ];
    this.referencePhotos.putIfAbsent(
        id,
        () => <String, List<ReferencePhotoData>>{},
      )
      ..removeWhere((pipeline, _) => pipeline != pipelineId)
      ..[pipelineId] = List<ReferencePhotoData>.unmodifiable(referencePhotos);
    final originals = referenceOriginals
        .where((o) => o.sampleIndex < references.length)
        .toList(growable: false);
    final storedOriginals = this.referenceOriginals.putIfAbsent(
      id,
      () => <int, ReferenceOriginalData>{},
    );
    storedOriginals.removeWhere((index, _) => index >= references.length);
    for (final original in originals) {
      storedOriginals[original.sampleIndex] = original;
    }
    return saved;
  }

  @override
  Future<List<ReferenceOriginalData>> readReferenceOriginals(
    int profileId,
  ) async {
    final stored = referenceOriginals[profileId] ?? const {};
    final indices = stored.keys.toList()..sort();
    return <ReferenceOriginalData>[for (final i in indices) stored[i]!];
  }

  @override
  Future<List<ReferenceLibraryItem>> readReferenceLibrary({
    required int profileId,
    required String pipelineId,
    required int dimensions,
  }) async {
    final row = embeddings[profileId]?[pipelineId];
    if (row == null || row.dimensions != dimensions) {
      return const <ReferenceLibraryItem>[];
    }
    final references =
        referenceSamples[profileId]?[pipelineId] ?? const <List<double>>[];
    final photos = <int, ReferencePhotoData>{
      for (final photo
          in referencePhotos[profileId]?[pipelineId] ??
              const <ReferencePhotoData>[])
        photo.sampleIndex: photo,
    };
    return <ReferenceLibraryItem>[
      for (var i = 0; i < references.length; i++)
        ReferenceLibraryItem(
          sampleIndex: i,
          vector: references[i],
          createdAtMs: photos[i]?.createdAtMs ?? nowMs,
          thumbnailJpeg: photos[i]?.thumbnailJpeg,
          diagnosticJpeg: photos[i]?.diagnosticJpeg,
        ),
    ];
  }

  @override
  Future<Map<int, List<List<double>>>> readReferenceVectors({
    required List<int> profileIds,
    required String pipelineId,
    required int dimensions,
  }) async {
    final result = <int, List<List<double>>>{};
    for (final id in profileIds) {
      final row = embeddings[id]?[pipelineId];
      if (row == null || row.dimensions != dimensions) continue;
      final refs = referenceSamples[id]?[pipelineId];
      if (refs != null && refs.isNotEmpty) result[id] = refs;
    }
    return result;
  }

  @override
  Future<KeyProfile> updateProfileMetadata(KeyProfile profile) async {
    final id = profile.id;
    if (id == null || !profiles.containsKey(id)) {
      throw StateError('Profile does not exist.');
    }
    final saved = KeyProfile(
      id: id,
      keywayCode: profile.keywayCode.trim(),
      manufacturer: profile.manufacturer,
      notes: profile.notes,
      colorValue: profile.colorValue,
      keyType: profile.keyType,
      createdAtMs: profiles[id]!.createdAtMs,
      updatedAtMs: nowMs++,
    );
    profiles[id] = saved;
    return saved;
  }

  @override
  Future<void> deleteProfile(int id) async {
    profiles.remove(id);
    embeddings.remove(id);
    referenceSamples.remove(id);
    referencePhotos.remove(id);
    referenceOriginals.remove(id);
    profileKeyrings.remove(id);
    for (final members in profileKeyrings.values) {
      members.remove(id);
    }
  }

  @override
  Future<List<Keyring>> listKeyrings() async {
    final list = keyrings.values.toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        if (byOrder != 0) return byOrder;
        final byCreated = a.createdAtMs.compareTo(b.createdAtMs);
        if (byCreated != 0) return byCreated;
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    return list;
  }

  @override
  Future<Keyring> createKeyring({required String name, int? colorValue}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Must not be empty.');
    }
    final id = _nextKeyringId++;
    var nextOrder = 0;
    for (final existing in keyrings.values) {
      if (existing.sortOrder >= nextOrder) nextOrder = existing.sortOrder + 1;
    }
    final keyring = Keyring(
      id: id,
      name: trimmed,
      colorValue: colorValue,
      sortOrder: nextOrder,
      createdAtMs: nowMs,
      updatedAtMs: nowMs++,
    );
    keyrings[id] = keyring;
    return keyring;
  }

  @override
  Future<Keyring> updateKeyring(Keyring keyring) async {
    final id = keyring.id;
    final existing = id == null ? null : keyrings[id];
    if (existing == null) {
      throw StateError('Keyring does not exist.');
    }
    final trimmed = keyring.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(keyring.name, 'name', 'Must not be empty.');
    }
    final saved = Keyring(
      id: id,
      name: trimmed,
      colorValue: keyring.colorValue,
      sortOrder: keyring.sortOrder,
      createdAtMs: existing.createdAtMs,
      updatedAtMs: nowMs++,
    );
    keyrings[id!] = saved;
    return saved;
  }

  @override
  Future<void> deleteKeyring(int id) async {
    keyrings.remove(id);
    profileKeyrings.remove(id);
    for (final members in profileKeyrings.values) {
      members.remove(id);
    }
  }

  @override
  Future<void> reorderKeyrings(List<int> orderedIds) async {
    var order = 0;
    final remaining = keyrings.keys.toSet();
    for (final id in orderedIds) {
      if (!remaining.remove(id)) continue;
      keyrings[id] = keyrings[id]!.copyWith(sortOrder: order++);
    }
    for (final id in remaining.toList()..sort()) {
      keyrings[id] = keyrings[id]!.copyWith(sortOrder: order++);
    }
  }

  @override
  Future<Map<int, Set<int>>> readAllProfileKeyrings() async {
    final result = <int, Set<int>>{};
    for (final entry in profileKeyrings.entries) {
      if (entry.value.isNotEmpty) {
        result[entry.key] = Set<int>.unmodifiable(entry.value);
      }
    }
    return result;
  }

  @override
  Future<Set<int>> readProfileKeyrings(int profileId) async {
    return Set<int>.unmodifiable(profileKeyrings[profileId] ?? <int>{});
  }

  @override
  Future<void> setProfileKeyrings(int profileId, Set<int> keyringIds) async {
    if (keyringIds.isEmpty) {
      profileKeyrings.remove(profileId);
    } else {
      profileKeyrings[profileId] = <int>{...keyringIds};
    }
  }

  @override
  Future<Map<String, String>> readAppSettings() async =>
      Map<String, String>.from(appSettings);

  @override
  Future<void> writeAppSetting(String key, String value) async {
    appSettings[key] = value;
  }

  @override
  Future<CatalogSnapshot> exportCatalogSnapshot() async {
    final embeddings = <SnapshotEmbedding>[];
    for (final entry in this.embeddings.entries) {
      for (final row in entry.value.values) {
        embeddings.add(
          SnapshotEmbedding(
            profileId: row.profileId,
            pipelineId: row.pipelineId,
            dimensions: row.dimensions,
            sampleCount: row.sampleCount,
            vector: row.vector,
          ),
        );
      }
    }
    final samples = <SnapshotReferenceSample>[];
    for (final entry in referenceSamples.entries) {
      for (final pipeline in entry.value.entries) {
        final refs = pipeline.value;
        for (var i = 0; i < refs.length; i++) {
          final dims = embeddings
              .where(
                (e) => e.profileId == entry.key && e.pipelineId == pipeline.key,
              )
              .map((e) => e.dimensions)
              .firstOrNull;
          if (dims == null) continue;
          samples.add(
            SnapshotReferenceSample(
              profileId: entry.key,
              pipelineId: pipeline.key,
              dimensions: dims,
              sampleIndex: i,
              vector: refs[i],
              createdAtMs: nowMs,
            ),
          );
        }
      }
    }
    final photos = <SnapshotReferencePhoto>[];
    for (final entry in referencePhotos.entries) {
      for (final pipeline in entry.value.entries) {
        for (final photo in pipeline.value) {
          final thumbnail = photo.thumbnailJpeg;
          if (thumbnail == null) continue;
          photos.add(
            SnapshotReferencePhoto(
              profileId: entry.key,
              pipelineId: pipeline.key,
              sampleIndex: photo.sampleIndex,
              thumbnailJpeg: thumbnail,
              diagnosticJpeg: photo.diagnosticJpeg,
              createdAtMs: photo.createdAtMs,
            ),
          );
        }
      }
    }
    final originals = <SnapshotReferenceOriginal>[];
    for (final entry in referenceOriginals.entries) {
      final indices = entry.value.keys.toList()..sort();
      for (final index in indices) {
        final original = entry.value[index]!;
        originals.add(
          SnapshotReferenceOriginal(
            profileId: entry.key,
            sampleIndex: original.sampleIndex,
            jpegBytes: original.jpegBytes,
            width: original.width,
            height: original.height,
            captureRegion: original.captureRegion,
            createdAtMs: original.createdAtMs,
          ),
        );
      }
    }
    return CatalogSnapshot(
      profiles: profiles.values.toList(growable: false),
      keyrings: keyrings.values.toList(growable: false),
      memberships: <int, Set<int>>{
        for (final entry in profileKeyrings.entries)
          entry.key: Set<int>.from(entry.value),
      },
      embeddings: embeddings,
      samples: samples,
      photos: photos,
      originals: originals,
    );
  }

  @override
  Future<void> replaceCatalogSnapshot(CatalogSnapshot snapshot) async {
    profiles.clear();
    embeddings.clear();
    referenceSamples.clear();
    referencePhotos.clear();
    referenceOriginals.clear();
    keyrings.clear();
    profileKeyrings.clear();
    for (final profile in snapshot.profiles) {
      if (profile.id != null) profiles[profile.id!] = profile;
    }
    for (final keyring in snapshot.keyrings) {
      if (keyring.id != null) keyrings[keyring.id!] = keyring;
    }
    for (final entry in snapshot.memberships.entries) {
      profileKeyrings[entry.key] = Set<int>.from(entry.value);
    }
    for (final embedding in snapshot.embeddings) {
      embeddings.putIfAbsent(
        embedding.profileId,
        () => <String, EmbeddingVectorRow>{},
      )[embedding.pipelineId] = EmbeddingVectorRow(
        profileId: embedding.profileId,
        pipelineId: embedding.pipelineId,
        dimensions: embedding.dimensions,
        sampleCount: embedding.sampleCount,
        vector: List<double>.unmodifiable(embedding.vector),
      );
    }
    final groupedSamples = <int, Map<String, List<List<double>>>>{};
    for (final sample in snapshot.samples) {
      final byPipeline = groupedSamples.putIfAbsent(
        sample.profileId,
        () => <String, List<List<double>>>{},
      );
      final list = byPipeline.putIfAbsent(
        sample.pipelineId,
        () => <List<double>>[],
      );
      while (list.length <= sample.sampleIndex) {
        list.add(List<double>.filled(sample.vector.length, 0));
      }
      list[sample.sampleIndex] = List<double>.unmodifiable(sample.vector);
    }
    for (final entry in groupedSamples.entries) {
      referenceSamples[entry.key] = <String, List<List<double>>>{
        for (final pipeline in entry.value.entries)
          pipeline.key: pipeline.value,
      };
    }
    final groupedPhotos = <int, Map<String, List<ReferencePhotoData>>>{};
    for (final photo in snapshot.photos) {
      final byPipeline = groupedPhotos.putIfAbsent(
        photo.profileId,
        () => <String, List<ReferencePhotoData>>{},
      );
      byPipeline
          .putIfAbsent(photo.pipelineId, () => <ReferencePhotoData>[])
          .add(
            ReferencePhotoData(
              sampleIndex: photo.sampleIndex,
              createdAtMs: photo.createdAtMs,
              thumbnailJpeg: photo.thumbnailJpeg,
              diagnosticJpeg: photo.diagnosticJpeg,
            ),
          );
    }
    for (final entry in groupedPhotos.entries) {
      referencePhotos[entry.key] = <String, List<ReferencePhotoData>>{
        for (final pipeline in entry.value.entries)
          pipeline.key: pipeline.value,
      };
    }
    for (final original in snapshot.originals) {
      referenceOriginals.putIfAbsent(
        original.profileId,
        () => <int, ReferenceOriginalData>{},
      )[original.sampleIndex] = ReferenceOriginalData(
        sampleIndex: original.sampleIndex,
        jpegBytes: original.jpegBytes,
        width: original.width,
        height: original.height,
        captureRegion: original.captureRegion,
        createdAtMs: original.createdAtMs,
      );
    }
  }

  @override
  Future<void> deleteAllCatalogData() async {
    profiles.clear();
    embeddings.clear();
    referenceSamples.clear();
    referencePhotos.clear();
    referenceOriginals.clear();
    keyrings.clear();
    profileKeyrings.clear();
  }

  @override
  Future<EmbeddingPage> readEmbeddingPage({
    required String pipelineId,
    required int dimensions,
    required int afterProfileId,
    required int limit,
  }) async {
    final rows = <EmbeddingVectorRow>[];
    final ids = embeddings.keys.where((id) => id > afterProfileId).toList()
      ..sort();
    for (final id in ids) {
      final row = embeddings[id]![pipelineId];
      if (row == null || row.dimensions != dimensions) continue;
      rows.add(row);
    }
    final hasMore = rows.length > limit;
    final page = hasMore ? rows.sublist(0, limit) : rows;
    return EmbeddingPage(
      rows: page,
      nextAfterProfileId: page.isEmpty ? afterProfileId : page.last.profileId,
      hasMore: hasMore,
    );
  }
}

class FakeScanHistoryRepository implements ScanHistoryRepository {
  final List<ScanHistoryEntry> entries = <ScanHistoryEntry>[];
  int _nextId = 1;
  int purgeCalls = 0;

  @override
  Future<int> add(ScanHistoryEntry entry, {int? nowMs}) async {
    final now = nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await purgeExpired(nowMs: now);
    final id = entry.id ?? _nextId++;
    entries.add(
      ScanHistoryEntry(
        id: id,
        createdAtMs: entry.createdAtMs,
        kind: entry.kind,
        profileId: entry.profileId,
        keywayCode: entry.keywayCode,
        resultLabel: entry.resultLabel,
        similarity: entry.similarity,
        pipelineId: entry.pipelineId,
        thumbnailJpeg: entry.thumbnailJpeg,
        diagnosticJpeg: entry.diagnosticJpeg,
      ),
    );
    return id;
  }

  @override
  Future<int> purgeExpired({required int nowMs}) async {
    purgeCalls++;
    final cutoff = nowMs - scanHistoryRetentionMs;
    final before = entries.length;
    entries.removeWhere((entry) => entry.createdAtMs < cutoff);
    return before - entries.length;
  }

  @override
  Future<List<ScanHistoryEntry>> listRecent({
    int limit = 100,
    int? nowMs,
  }) async {
    final now = nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await purgeExpired(nowMs: now);
    final sorted = entries.toList()
      ..sort((a, b) {
        final byTime = b.createdAtMs.compareTo(a.createdAtMs);
        if (byTime != 0) return byTime;
        return (b.id ?? 0).compareTo(a.id ?? 0);
      });
    return sorted.take(limit.clamp(1, 500)).toList(growable: false);
  }

  @override
  Future<ScanHistoryEntry?> getById(int id) async {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  @override
  Future<void> delete(int id) async {
    entries.removeWhere((entry) => entry.id == id);
  }

  @override
  Future<void> clear() async {
    entries.clear();
  }

  @override
  Future<List<ScanHistoryEntry>> exportAll() async =>
      List<ScanHistoryEntry>.unmodifiable(entries);

  @override
  Future<void> replaceAll(List<ScanHistoryEntry> newEntries) async {
    entries
      ..clear()
      ..addAll(newEntries);
  }
}

class FakeVectorScorer implements VectorScorer {
  final List<IdVector> seen = <IdVector>[];
  int calls = 0;

  @override
  Future<List<ScoredVector>> scoreBatch({
    required List<double> query,
    required List<IdVector> batch,
    required int topK,
  }) async {
    calls++;
    seen.addAll(batch);
    return topKInBatch(query: query, batch: batch, topK: topK);
  }
}

class FakeEmbeddingExtractor implements EmbeddingExtractor {
  FakeEmbeddingExtractor({
    this.pipelineId = 'test-pipeline',
    this.dimensions = 3,
    this.initializationError,
    this.vector,
  });

  @override
  final String pipelineId;

  @override
  final int dimensions;

  final Object? initializationError;
  final List<double>? vector;
  int initializeCalls = 0;
  int embedCalls = 0;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    if (initializationError != null) throw initializationError!;
  }

  @override
  Future<List<double>> embed(ProcessedKeyImage image) async {
    embedCalls++;
    return vector ?? List<double>.filled(dimensions, 1 / dimensions);
  }

  @override
  Future<void> dispose() async {}
}

class FakeImagePreprocessor implements ImagePreprocessor {
  FakeImagePreprocessor(this.outcome);

  PreprocessOutcome outcome;
  int calls = 0;

  CaptureRegion? lastRegion;

  @override
  Future<PreprocessOutcome> process(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    calls++;
    lastRegion = region;
    return outcome;
  }
}

class FakeCameraCapture implements CameraCapture {
  FakeCameraCapture({
    this.initializeStatus = CameraPermissionStatus.granted,
    List<CapturedPhoto>? photos,
  }) : photos = photos ?? <CapturedPhoto>[];

  CameraPermissionStatus initializeStatus;
  final List<CapturedPhoto> photos;
  final StreamController<RawPreviewFrame> _frames =
      StreamController<RawPreviewFrame>.broadcast();

  CameraPermissionStatus _status = CameraPermissionStatus.unavailable;
  int initializeCalls = 0;
  int pauseCalls = 0;
  int disposeCalls = 0;
  int captureCalls = 0;
  bool startFramesCalled = false;
  bool stopFramesCalled = false;

  @override
  CameraPermissionStatus get status => _status;

  @override
  Stream<RawPreviewFrame> get previewFrames => _frames.stream;

  @override
  Future<CameraPermissionStatus> initialize() async {
    initializeCalls++;
    _status = initializeStatus;
    return _status;
  }

  @override
  Future<void> startPreviewFrames() async {
    startFramesCalled = true;
  }

  @override
  Future<void> stopPreviewFrames() async {
    stopFramesCalled = true;
  }

  @override
  Future<CapturedPhoto> captureStill() async {
    captureCalls++;
    if (photos.isEmpty)
      return CapturedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3]));
    return photos.removeAt(0);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    if (!_frames.isClosed) await _frames.close();
  }

  void emitFrame(RawPreviewFrame frame) {
    if (!_frames.isClosed) _frames.add(frame);
  }
}

ProcessedKeyImage testProcessedImage() {
  final rgb = Uint8List(16 * 16 * 3);
  for (var i = 0; i < 16 * 16; i++) {
    rgb[i * 3] = 120;
    rgb[i * 3 + 1] = 120;
    rgb[i * 3 + 2] = 125;
  }
  return ProcessedKeyImage(
    width: 16,
    height: 16,
    rgb: rgb,
    mask: Uint8List.fromList(List<int>.filled(16 * 16, 255)),
  );
}

CaptureQuality qualityWith(CaptureIssue issue) {
  return CaptureQuality(<CaptureIssue>[issue]);
}
