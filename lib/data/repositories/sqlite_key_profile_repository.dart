import 'package:drift/drift.dart';

import '../../domain/models/capture_region.dart';
import '../../domain/models/catalog_snapshot.dart';
import '../../domain/models/embedding_math.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/reference_library_item.dart';
import '../../domain/ports/key_profile_repository.dart';
import '../sqlite/app_database.dart';
import 'float32_blob_codec.dart';

class SqliteKeyProfileRepository implements KeyProfileRepository {
  SqliteKeyProfileRepository(this._db);

  final KeyLibraryDatabase _db;

  @override
  Future<List<KeyProfile>> listProfiles() async {
    final query = _db.select(_db.keyProfiles)
      ..orderBy([
        (t) => OrderingTerm.desc(t.updatedAtMs),
        (t) => OrderingTerm.desc(t.id),
      ]);
    final rows = await query.get();
    return rows.map(_profileFromRow).toList(growable: false);
  }

  @override
  Future<KeyProfile?> getProfile(int id) async {
    final query = _db.select(_db.keyProfiles)
      ..where((t) => t.id.equals(id))
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row == null ? null : _profileFromRow(row);
  }

  @override
  Future<Map<int, KeyProfile>> getProfilesByIds(List<int> ids) async {
    if (ids.isEmpty) return <int, KeyProfile>{};
    final uniqueIds = ids.toSet().toList(growable: false);
    final query = _db.select(_db.keyProfiles)
      ..where((t) => t.id.isIn(uniqueIds));
    final rows = await query.get();
    return <int, KeyProfile>{
      for (final row in rows) row.id!: _profileFromRow(row),
    };
  }

  @override
  Future<int> countProfiles() async {
    final count = countAll();
    final row = await (_db.selectOnly(
      _db.keyProfiles,
    )..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<int> countEmbeddings({
    required String pipelineId,
    required int dimensions,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    final count = _db.profileEmbeddings.profileId.count();
    final query = _db.selectOnly(_db.profileEmbeddings)
      ..addColumns([count])
      ..where(
        _db.profileEmbeddings.pipelineId.equals(pipelineId) &
            _db.profileEmbeddings.dimensions.equals(dimensions),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<int> countProfilesMissingEmbedding({
    required String pipelineId,
    required int dimensions,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    final embeddings = _db.profileEmbeddings;
    final matchingEmbedding = _db.select(embeddings)
      ..where(
        (e) =>
            e.profileId.equalsExp(_db.keyProfiles.id) &
            e.pipelineId.equals(pipelineId) &
            e.dimensions.equals(dimensions),
      );
    final count = countAll();
    final query = _db.selectOnly(_db.keyProfiles)
      ..addColumns([count])
      ..where(notExistsQuery(matchingEmbedding));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<bool> hasEmbedding(
    int profileId, {
    required String pipelineId,
    required int dimensions,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    final query = _db.select(_db.profileEmbeddings)
      ..where(
        (t) =>
            t.profileId.equals(profileId) &
            t.pipelineId.equals(pipelineId) &
            t.dimensions.equals(dimensions),
      )
      ..limit(1);
    return (await query.get()).isNotEmpty;
  }

  @override
  Future<KeyProfile> saveProfileWithEmbedding({
    required KeyProfile profile,
    required String pipelineId,
    required int dimensions,
    required int sampleCount,
    required List<double> vector,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    if (sampleCount < 2 || sampleCount > 5) {
      throw ArgumentError.value(
        sampleCount,
        'sampleCount',
        'Must be between 2 and 5.',
      );
    }
    _validateUnitVector(vector, dimensions);
    return _saveProfile(
      profile: profile,
      pipelineId: pipelineId,
      dimensions: dimensions,
      vector: vector,
      references: <List<double>>[for (var i = 0; i < sampleCount; i++) vector],
      referencePhotos: const <ReferencePhotoData>[],
      referenceOriginals: const <ReferenceOriginalData>[],
    );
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
    _validatePipeline(pipelineId, dimensions);
    if (references.length < 2 || references.length > 5) {
      throw ArgumentError.value(
        references.length,
        'references',
        'Must contain between 2 and 5 vectors.',
      );
    }
    _validateUnitVector(centroid, dimensions);
    for (final reference in references) {
      _validateUnitVector(reference, dimensions);
    }
    final seenPhotoIndices = <int>{};
    for (final photo in referencePhotos) {
      if (photo.sampleIndex < 0 || photo.sampleIndex >= references.length) {
        throw ArgumentError.value(
          photo.sampleIndex,
          'referencePhotos',
          'Photo sample index is outside the reference list.',
        );
      }
      if (!seenPhotoIndices.add(photo.sampleIndex)) {
        throw ArgumentError.value(
          photo.sampleIndex,
          'referencePhotos',
          'Duplicate reference photo sample index.',
        );
      }
    }
    final seenOriginalIndices = <int>{};
    for (final original in referenceOriginals) {
      if (original.sampleIndex < 0 ||
          original.sampleIndex >= references.length) {
        throw ArgumentError.value(
          original.sampleIndex,
          'referenceOriginals',
          'Original sample index is outside the reference list.',
        );
      }
      if (!seenOriginalIndices.add(original.sampleIndex)) {
        throw ArgumentError.value(
          original.sampleIndex,
          'referenceOriginals',
          'Duplicate reference original sample index.',
        );
      }
    }
    return _saveProfile(
      profile: profile,
      pipelineId: pipelineId,
      dimensions: dimensions,
      vector: centroid,
      references: references,
      referencePhotos: referencePhotos,
      referenceOriginals: referenceOriginals,
    );
  }

  Future<KeyProfile> _saveProfile({
    required KeyProfile profile,
    required String pipelineId,
    required int dimensions,
    required List<double> vector,
    required List<List<double>> references,
    required List<ReferencePhotoData> referencePhotos,
    required List<ReferenceOriginalData> referenceOriginals,
  }) async {
    final keywayCode = _requireKeyway(profile.keywayCode);
    final manufacturer = _normalizeOptionalText(profile.manufacturer);
    final colorValue = profile.colorValue;
    final keyType = profile.keyType.name;
    final blob = Float32BlobCodec.encode(vector);
    final referenceBlobs = <Uint8List>[
      for (final reference in references) Float32BlobCodec.encode(reference),
    ];
    final sampleCount = references.length;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    return _db.transaction(() async {
      final int profileId;
      final int createdAtMs;
      final existingId = profile.id;
      if (existingId == null) {
        profileId = await _db
            .into(_db.keyProfiles)
            .insert(
              KeyProfilesCompanion.insert(
                keywayCode: keywayCode,
                manufacturer: Value<String?>(manufacturer),
                notes: Value<String>(profile.notes),
                colorValue: Value<int?>(colorValue),
                keyType: Value<String>(keyType),
                createdAtMs: now,
                updatedAtMs: now,
              ),
            );
        createdAtMs = now;
      } else {
        final existing =
            await (_db.select(_db.keyProfiles)
                  ..where((t) => t.id.equals(existingId))
                  ..limit(1))
                .getSingleOrNull();
        if (existing == null) {
          throw StateError('Key profile $existingId does not exist.');
        }
        createdAtMs = existing.createdAtMs;
        final updated =
            await (_db.update(
              _db.keyProfiles,
            )..where((t) => t.id.equals(existingId))).write(
              KeyProfilesCompanion(
                keywayCode: Value<String>(keywayCode),
                manufacturer: Value<String?>(manufacturer),
                notes: Value<String>(profile.notes),
                colorValue: Value<int?>(colorValue),
                keyType: Value<String>(keyType),
                updatedAtMs: Value<int>(now),
              ),
            );
        if (updated != 1) {
          throw StateError('Key profile $existingId could not be updated.');
        }
        profileId = existingId;
      }

      // A profile is identified by its active pipeline only. Drop rows left
      // behind by earlier pipeline versions so backups and storage do not
      // accumulate stale descriptors that the UI never reads.
      await (_db.delete(_db.keyReferencePhotos)..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.pipelineId.equals(pipelineId).not(),
          ))
          .go();
      await (_db.delete(_db.keyReferenceSamples)..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.pipelineId.equals(pipelineId).not(),
          ))
          .go();
      await (_db.delete(_db.profileEmbeddings)..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.pipelineId.equals(pipelineId).not(),
          ))
          .go();

      final updatedEmbedding =
          await (_db.update(_db.profileEmbeddings)..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.pipelineId.equals(pipelineId),
              ))
              .write(
                ProfileEmbeddingsCompanion(
                  dimensions: Value<int>(dimensions),
                  sampleCount: Value<int>(sampleCount),
                  vector: Value<Uint8List>(blob),
                ),
              );
      if (updatedEmbedding == 0) {
        await _db
            .into(_db.profileEmbeddings)
            .insert(
              ProfileEmbeddingsCompanion.insert(
                profileId: profileId,
                pipelineId: pipelineId,
                dimensions: dimensions,
                sampleCount: sampleCount,
                vector: blob,
              ),
            );
      } else if (updatedEmbedding != 1) {
        throw StateError(
          'Embedding for profile $profileId could not be saved.',
        );
      }

      // Individual references are replaced only inside this transaction, so a
      // failure rolls back both the centroid and the previous reference set.
      await (_db.delete(_db.keyReferenceSamples)..where(
            (t) =>
                t.profileId.equals(profileId) & t.pipelineId.equals(pipelineId),
          ))
          .go();
      for (var index = 0; index < referenceBlobs.length; index++) {
        await _db
            .into(_db.keyReferenceSamples)
            .insert(
              KeyReferenceSamplesCompanion.insert(
                profileId: profileId,
                pipelineId: pipelineId,
                dimensions: dimensions,
                sampleIndex: index,
                vector: referenceBlobs[index],
                createdAtMs: now,
              ),
            );
      }

      // Reference photos are replaced in the same transaction as the
      // references. A failed save restores the previous samples and photos.
      await (_db.delete(_db.keyReferencePhotos)..where(
            (t) =>
                t.profileId.equals(profileId) & t.pipelineId.equals(pipelineId),
          ))
          .go();
      for (final photo in referencePhotos) {
        final thumbnail = photo.thumbnailJpeg;
        if (thumbnail == null) continue;
        await _db
            .into(_db.keyReferencePhotos)
            .insert(
              KeyReferencePhotosCompanion.insert(
                profileId: profileId,
                pipelineId: pipelineId,
                sampleIndex: photo.sampleIndex,
                thumbnailJpeg: thumbnail,
                diagnosticJpeg: Value<Uint8List?>(photo.diagnosticJpeg),
                createdAtMs: photo.createdAtMs > 0 ? photo.createdAtMs : now,
              ),
            );
      }

      // Originals are keyed by profile + sample index, not by pipeline, so
      // re-scans can always reuse them. New shots replace their index; existing
      // shots keep their saved original; samples beyond the new count are
      // trimmed.
      await (_db.delete(_db.keyReferenceOriginals)..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.sampleIndex.isBiggerOrEqualValue(sampleCount),
          ))
          .go();
      for (final original in referenceOriginals) {
        await (_db.delete(_db.keyReferenceOriginals)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.sampleIndex.equals(original.sampleIndex),
            ))
            .go();
        await _db
            .into(_db.keyReferenceOriginals)
            .insert(
              KeyReferenceOriginalsCompanion.insert(
                profileId: profileId,
                sampleIndex: original.sampleIndex,
                jpeg: original.jpegBytes,
                width: original.width,
                height: original.height,
                captureRegion: Value<String?>(
                  original.captureRegion?.toJsonString(),
                ),
                createdAtMs: original.createdAtMs > 0
                    ? original.createdAtMs
                    : now,
              ),
            );
      }

      return KeyProfile(
        id: profileId,
        keywayCode: keywayCode,
        manufacturer: manufacturer,
        notes: profile.notes,
        colorValue: colorValue,
        keyType: profile.keyType,
        createdAtMs: createdAtMs,
        updatedAtMs: now,
      );
    });
  }

  @override
  Future<Map<int, List<List<double>>>> readReferenceVectors({
    required List<int> profileIds,
    required String pipelineId,
    required int dimensions,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    if (profileIds.isEmpty) return <int, List<List<double>>>{};
    final uniqueIds = profileIds.toSet().toList(growable: false);
    final query = _db.select(_db.keyReferenceSamples)
      ..where(
        (t) =>
            t.profileId.isIn(uniqueIds) &
            t.pipelineId.equals(pipelineId) &
            t.dimensions.equals(dimensions),
      )
      ..orderBy([
        (t) => OrderingTerm.asc(t.profileId),
        (t) => OrderingTerm.asc(t.sampleIndex),
      ]);
    final rows = await query.get();
    final result = <int, List<List<double>>>{};
    for (final row in rows) {
      final vector = Float32BlobCodec.decode(
        row.vector,
        expectedDimensions: dimensions,
      );
      if (!isUnitNorm(vector)) {
        throw StateError(
          'Stored reference for profile ${row.profileId} is not unit norm.',
        );
      }
      result.putIfAbsent(row.profileId, () => <List<double>>[]).add(vector);
    }
    return <int, List<List<double>>>{
      for (final entry in result.entries)
        entry.key: List<List<double>>.unmodifiable(entry.value),
    };
  }

  @override
  Future<List<ReferenceLibraryItem>> readReferenceLibrary({
    required int profileId,
    required String pipelineId,
    required int dimensions,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    final sampleQuery = _db.select(_db.keyReferenceSamples)
      ..where(
        (t) =>
            t.profileId.equals(profileId) &
            t.pipelineId.equals(pipelineId) &
            t.dimensions.equals(dimensions),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.sampleIndex)]);
    final photoQuery = _db.select(_db.keyReferencePhotos)
      ..where(
        (t) => t.profileId.equals(profileId) & t.pipelineId.equals(pipelineId),
      );
    final samples = await sampleQuery.get();
    final photos = await photoQuery.get();
    final photosByIndex = <int, KeyReferencePhotoRow>{
      for (final photo in photos) photo.sampleIndex: photo,
    };
    final items = <ReferenceLibraryItem>[];
    for (final sample in samples) {
      final vector = Float32BlobCodec.decode(
        sample.vector,
        expectedDimensions: dimensions,
      );
      if (!isUnitNorm(vector)) {
        throw StateError(
          'Stored reference for profile ${sample.profileId} is not unit norm.',
        );
      }
      final photo = photosByIndex[sample.sampleIndex];
      items.add(
        ReferenceLibraryItem(
          sampleIndex: sample.sampleIndex,
          vector: vector,
          createdAtMs: photo?.createdAtMs ?? sample.createdAtMs,
          thumbnailJpeg: photo?.thumbnailJpeg,
          diagnosticJpeg: photo?.diagnosticJpeg,
        ),
      );
    }
    return List<ReferenceLibraryItem>.unmodifiable(items);
  }

  @override
  Future<List<ReferenceOriginalData>> readReferenceOriginals(
    int profileId,
  ) async {
    final query = _db.select(_db.keyReferenceOriginals)
      ..where((t) => t.profileId.equals(profileId))
      ..orderBy([(t) => OrderingTerm.asc(t.sampleIndex)]);
    final rows = await query.get();
    return List<ReferenceOriginalData>.unmodifiable(<ReferenceOriginalData>[
      for (final row in rows)
        ReferenceOriginalData(
          sampleIndex: row.sampleIndex,
          jpegBytes: row.jpeg,
          width: row.width,
          height: row.height,
          captureRegion: CaptureRegion.fromJsonString(row.captureRegion),
          createdAtMs: row.createdAtMs,
        ),
    ]);
  }

  @override
  Future<KeyProfile> updateProfileMetadata(KeyProfile profile) async {
    final profileId = profile.id;
    if (profileId == null) {
      throw ArgumentError('A saved profile ID is required for an update.');
    }
    final keywayCode = _requireKeyway(profile.keywayCode);
    final manufacturer = _normalizeOptionalText(profile.manufacturer);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final updated =
          await (_db.update(
            _db.keyProfiles,
          )..where((t) => t.id.equals(profileId))).write(
            KeyProfilesCompanion(
              keywayCode: Value<String>(keywayCode),
              manufacturer: Value<String?>(manufacturer),
              notes: Value<String>(profile.notes),
              colorValue: Value<int?>(profile.colorValue),
              keyType: Value<String>(profile.keyType.name),
              updatedAtMs: Value<int>(now),
            ),
          );
      if (updated != 1) {
        throw StateError('Key profile $profileId does not exist.');
      }
      final row =
          await (_db.select(_db.keyProfiles)
                ..where((t) => t.id.equals(profileId))
                ..limit(1))
              .getSingleOrNull();
      if (row == null) {
        throw StateError('Key profile $profileId could not be reloaded.');
      }
      return _profileFromRow(row);
    });
  }

  @override
  Future<void> deleteProfile(int id) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.keyringMembers,
      )..where((t) => t.profileId.equals(id))).go();
      await (_db.delete(_db.keyProfiles)..where((t) => t.id.equals(id))).go();
    });
  }

  @override
  Future<List<Keyring>> listKeyrings() async {
    final query = _db.select(_db.keyrings)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.createdAtMs),
        (t) => OrderingTerm.asc(t.id),
      ]);
    final rows = await query.get();
    return rows.map(_keyringFromRow).toList(growable: false);
  }

  @override
  Future<Keyring> createKeyring({required String name, int? colorValue}) async {
    final trimmed = _requireKeyringName(name);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final existing = await _db.select(_db.keyrings).get();
      var nextOrder = 0;
      for (final row in existing) {
        if (row.sortOrder >= nextOrder) nextOrder = row.sortOrder + 1;
      }
      final id = await _db
          .into(_db.keyrings)
          .insert(
            KeyringsCompanion.insert(
              name: trimmed,
              colorValue: Value<int?>(colorValue),
              sortOrder: Value<int>(nextOrder),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );
      return Keyring(
        id: id,
        name: trimmed,
        colorValue: colorValue,
        sortOrder: nextOrder,
        createdAtMs: now,
        updatedAtMs: now,
      );
    });
  }

  @override
  Future<void> reorderKeyrings(List<int> orderedIds) async {
    await _db.transaction(() async {
      final rows = await _db.select(_db.keyrings).get();
      final known = <int>{for (final row in rows) row.id};
      var order = 0;
      for (final id in orderedIds) {
        if (!known.remove(id)) continue;
        await (_db.update(_db.keyrings)..where((t) => t.id.equals(id))).write(
          KeyringsCompanion(sortOrder: Value<int>(order++)),
        );
      }
      for (final id in known) {
        await (_db.update(_db.keyrings)..where((t) => t.id.equals(id))).write(
          KeyringsCompanion(sortOrder: Value<int>(order++)),
        );
      }
    });
  }

  @override
  Future<Keyring> updateKeyring(Keyring keyring) async {
    final id = keyring.id;
    if (id == null) {
      throw ArgumentError('A saved keyring ID is required for an update.');
    }
    final trimmed = _requireKeyringName(keyring.name);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final updated =
          await (_db.update(_db.keyrings)..where((t) => t.id.equals(id))).write(
            KeyringsCompanion(
              name: Value<String>(trimmed),
              colorValue: Value<int?>(keyring.colorValue),
              sortOrder: Value<int>(keyring.sortOrder),
              updatedAtMs: Value<int>(now),
            ),
          );
      if (updated != 1) {
        throw StateError('Keyring $id does not exist.');
      }
      final row =
          await (_db.select(_db.keyrings)
                ..where((t) => t.id.equals(id))
                ..limit(1))
              .getSingle();
      return _keyringFromRow(row);
    });
  }

  @override
  Future<void> deleteKeyring(int id) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.keyringMembers,
      )..where((t) => t.keyringId.equals(id))).go();
      await (_db.delete(_db.keyrings)..where((t) => t.id.equals(id))).go();
    });
  }

  @override
  Future<Map<int, Set<int>>> readAllProfileKeyrings() async {
    final rows = await _db.select(_db.keyringMembers).get();
    final result = <int, Set<int>>{};
    for (final row in rows) {
      result.putIfAbsent(row.profileId, () => <int>{}).add(row.keyringId);
    }
    return <int, Set<int>>{
      for (final entry in result.entries)
        entry.key: Set<int>.unmodifiable(entry.value),
    };
  }

  @override
  Future<Set<int>> readProfileKeyrings(int profileId) async {
    final rows = await (_db.select(
      _db.keyringMembers,
    )..where((t) => t.profileId.equals(profileId))).get();
    return Set<int>.unmodifiable(rows.map((row) => row.keyringId));
  }

  @override
  Future<void> setProfileKeyrings(int profileId, Set<int> keyringIds) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      await (_db.delete(
        _db.keyringMembers,
      )..where((t) => t.profileId.equals(profileId))).go();
      final sorted = keyringIds.toList()..sort();
      for (final keyringId in sorted) {
        await _db
            .into(_db.keyringMembers)
            .insert(
              KeyringMembersCompanion.insert(
                keyringId: keyringId,
                profileId: profileId,
                addedAtMs: now,
              ),
            );
      }
    });
  }

  @override
  Future<EmbeddingPage> readEmbeddingPage({
    required String pipelineId,
    required int dimensions,
    required int afterProfileId,
    required int limit,
  }) async {
    _validatePipeline(pipelineId, dimensions);
    if (afterProfileId < 0) {
      throw ArgumentError.value(afterProfileId, 'afterProfileId');
    }
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Must be positive.');
    }
    final effectiveLimit = limit > 500 ? 500 : limit;
    final query = _db.select(_db.profileEmbeddings)
      ..where(
        (t) =>
            t.pipelineId.equals(pipelineId) &
            t.dimensions.equals(dimensions) &
            t.profileId.isBiggerThanValue(afterProfileId),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.profileId)])
      ..limit(effectiveLimit + 1);
    final rows = await query.get();
    final hasMore = rows.length > effectiveLimit;
    final pageRows = hasMore ? rows.sublist(0, effectiveLimit) : rows;
    final result = <EmbeddingVectorRow>[];
    for (final row in pageRows) {
      final vector = Float32BlobCodec.decode(
        row.vector,
        expectedDimensions: dimensions,
      );
      if (!isUnitNorm(vector)) {
        throw StateError(
          'Stored embedding for profile ${row.profileId} is not unit norm.',
        );
      }
      result.add(
        EmbeddingVectorRow(
          profileId: row.profileId,
          pipelineId: row.pipelineId,
          dimensions: row.dimensions,
          sampleCount: row.sampleCount,
          vector: vector,
        ),
      );
    }
    return EmbeddingPage(
      rows: List<EmbeddingVectorRow>.unmodifiable(result),
      nextAfterProfileId: result.isEmpty
          ? afterProfileId
          : result.last.profileId,
      hasMore: hasMore,
    );
  }

  @override
  Future<Map<String, String>> readAppSettings() async {
    final rows = await _db.select(_db.appSettings).get();
    return <String, String>{for (final row in rows) row.key: row.value};
  }

  @override
  Future<void> writeAppSetting(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  @override
  Future<CatalogSnapshot> exportCatalogSnapshot() async {
    final profiles = await _db.select(_db.keyProfiles).get();
    final keyrings = await _db.select(_db.keyrings).get();
    final members = await _db.select(_db.keyringMembers).get();
    final embeddings = await _db.select(_db.profileEmbeddings).get();
    final samples = await _db.select(_db.keyReferenceSamples).get();
    final photos = await _db.select(_db.keyReferencePhotos).get();
    final originals = await _db.select(_db.keyReferenceOriginals).get();
    final memberships = <int, Set<int>>{};
    for (final member in members) {
      memberships
          .putIfAbsent(member.profileId, () => <int>{})
          .add(member.keyringId);
    }
    return CatalogSnapshot(
      profiles: profiles.map(_profileFromRow).toList(growable: false),
      keyrings: keyrings.map(_keyringFromRow).toList(growable: false),
      memberships: memberships,
      embeddings: <SnapshotEmbedding>[
        for (final row in embeddings)
          SnapshotEmbedding(
            profileId: row.profileId,
            pipelineId: row.pipelineId,
            dimensions: row.dimensions,
            sampleCount: row.sampleCount,
            vector: Float32BlobCodec.decode(
              row.vector,
              expectedDimensions: row.dimensions,
            ),
          ),
      ],
      samples: <SnapshotReferenceSample>[
        for (final row in samples)
          SnapshotReferenceSample(
            profileId: row.profileId,
            pipelineId: row.pipelineId,
            dimensions: row.dimensions,
            sampleIndex: row.sampleIndex,
            vector: Float32BlobCodec.decode(
              row.vector,
              expectedDimensions: row.dimensions,
            ),
            createdAtMs: row.createdAtMs,
          ),
      ],
      photos: <SnapshotReferencePhoto>[
        for (final row in photos)
          SnapshotReferencePhoto(
            profileId: row.profileId,
            pipelineId: row.pipelineId,
            sampleIndex: row.sampleIndex,
            thumbnailJpeg: row.thumbnailJpeg,
            diagnosticJpeg: row.diagnosticJpeg,
            createdAtMs: row.createdAtMs,
          ),
      ],
      originals: <SnapshotReferenceOriginal>[
        for (final row in originals)
          SnapshotReferenceOriginal(
            profileId: row.profileId,
            sampleIndex: row.sampleIndex,
            jpegBytes: row.jpeg,
            width: row.width,
            height: row.height,
            captureRegion: CaptureRegion.fromJsonString(row.captureRegion),
            createdAtMs: row.createdAtMs,
          ),
      ],
    );
  }

  @override
  Future<void> replaceCatalogSnapshot(CatalogSnapshot snapshot) async {
    await _db.transaction(() async {
      await _db.delete(_db.keyringMembers).go();
      await _db.delete(_db.keyReferenceOriginals).go();
      await _db.delete(_db.keyReferencePhotos).go();
      await _db.delete(_db.keyReferenceSamples).go();
      await _db.delete(_db.profileEmbeddings).go();
      await _db.delete(_db.keyProfiles).go();
      await _db.delete(_db.keyrings).go();
      for (final profile in snapshot.profiles) {
        await _db
            .into(_db.keyProfiles)
            .insert(
              KeyProfilesCompanion(
                id: Value<int>(profile.id!),
                keywayCode: Value<String>(profile.keywayCode),
                manufacturer: Value<String?>(profile.manufacturer),
                notes: Value<String>(profile.notes),
                colorValue: Value<int?>(profile.colorValue),
                keyType: Value<String>(profile.keyType.name),
                createdAtMs: Value<int>(profile.createdAtMs),
                updatedAtMs: Value<int>(profile.updatedAtMs),
              ),
            );
      }
      for (final keyring in snapshot.keyrings) {
        if (keyring.id == null) continue;
        await _db
            .into(_db.keyrings)
            .insert(
              KeyringsCompanion(
                id: Value<int>(keyring.id!),
                name: Value<String>(keyring.name),
                colorValue: Value<int?>(keyring.colorValue),
                sortOrder: Value<int>(keyring.sortOrder),
                createdAtMs: Value<int>(keyring.createdAtMs),
                updatedAtMs: Value<int>(keyring.updatedAtMs),
              ),
            );
      }
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      for (final entry in snapshot.memberships.entries) {
        for (final keyringId in entry.value) {
          await _db
              .into(_db.keyringMembers)
              .insert(
                KeyringMembersCompanion.insert(
                  keyringId: keyringId,
                  profileId: entry.key,
                  addedAtMs: now,
                ),
              );
        }
      }
      for (final embedding in snapshot.embeddings) {
        await _db
            .into(_db.profileEmbeddings)
            .insert(
              ProfileEmbeddingsCompanion.insert(
                profileId: embedding.profileId,
                pipelineId: embedding.pipelineId,
                dimensions: embedding.dimensions,
                sampleCount: embedding.sampleCount,
                vector: Float32BlobCodec.encode(embedding.vector),
              ),
            );
      }
      for (final sample in snapshot.samples) {
        await _db
            .into(_db.keyReferenceSamples)
            .insert(
              KeyReferenceSamplesCompanion.insert(
                profileId: sample.profileId,
                pipelineId: sample.pipelineId,
                dimensions: sample.dimensions,
                sampleIndex: sample.sampleIndex,
                vector: Float32BlobCodec.encode(sample.vector),
                createdAtMs: sample.createdAtMs,
              ),
            );
      }
      for (final photo in snapshot.photos) {
        await _db
            .into(_db.keyReferencePhotos)
            .insert(
              KeyReferencePhotosCompanion.insert(
                profileId: photo.profileId,
                pipelineId: photo.pipelineId,
                sampleIndex: photo.sampleIndex,
                thumbnailJpeg: photo.thumbnailJpeg,
                diagnosticJpeg: Value<Uint8List?>(photo.diagnosticJpeg),
                createdAtMs: photo.createdAtMs,
              ),
            );
      }
      for (final original in snapshot.originals) {
        await _db
            .into(_db.keyReferenceOriginals)
            .insert(
              KeyReferenceOriginalsCompanion.insert(
                profileId: original.profileId,
                sampleIndex: original.sampleIndex,
                jpeg: original.jpegBytes,
                width: original.width,
                height: original.height,
                captureRegion: Value<String?>(
                  original.captureRegion?.toJsonString(),
                ),
                createdAtMs: original.createdAtMs,
              ),
            );
      }
    });
  }

  @override
  Future<void> deleteAllCatalogData() async {
    await _db.transaction(() async {
      await _db.delete(_db.keyringMembers).go();
      await _db.delete(_db.keyrings).go();
      await _db.delete(_db.keyReferenceOriginals).go();
      await _db.delete(_db.keyReferencePhotos).go();
      await _db.delete(_db.keyReferenceSamples).go();
      await _db.delete(_db.profileEmbeddings).go();
      await _db.delete(_db.keyProfiles).go();
    });
  }

  static KeyProfile _profileFromRow(KeyProfileRow row) {
    return KeyProfile(
      id: row.id,
      keywayCode: row.keywayCode,
      manufacturer: row.manufacturer,
      notes: row.notes,
      colorValue: row.colorValue,
      keyType: KeyType.fromName(row.keyType),
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }

  static Keyring _keyringFromRow(KeyringRow row) {
    return Keyring(
      id: row.id,
      name: row.name,
      colorValue: row.colorValue,
      sortOrder: row.sortOrder,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }

  static String _requireKeyway(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, 'keywayCode', 'Must not be empty.');
    }
    return trimmed;
  }

  static String _requireKeyringName(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, 'name', 'Must not be empty.');
    }
    return trimmed;
  }

  static String? _normalizeOptionalText(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static void _validateUnitVector(List<double> vector, int dimensions) {
    if (vector.length != dimensions) {
      throw ArgumentError.value(
        vector.length,
        'vector',
        'Expected $dimensions values.',
      );
    }
    if (!isUnitNorm(vector)) {
      throw ArgumentError('Embedding vector must have finite unit norm.');
    }
  }

  static void _validatePipeline(String pipelineId, int dimensions) {
    if (pipelineId.trim().isEmpty) {
      throw ArgumentError.value(pipelineId, 'pipelineId', 'Must not be empty.');
    }
    if (dimensions <= 0) {
      throw ArgumentError.value(dimensions, 'dimensions', 'Must be positive.');
    }
  }
}
