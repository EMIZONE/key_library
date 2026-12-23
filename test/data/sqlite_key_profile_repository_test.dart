import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/float32_blob_codec.dart';
import 'package:offline_key_identifier/data/repositories/sqlite_key_profile_repository.dart';
import 'package:offline_key_identifier/data/sqlite/app_database.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;

const String _pipeline = 'test-pipeline';
const List<double> _e1 = <double>[1, 0, 0, 0];
const List<double> _e2 = <double>[0, 1, 0, 0];
const List<double> _half = <double>[0.5, 0.5, 0.5, 0.5];

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SqliteKeyProfileRepository', () {
    late KeyLibraryDatabase db;
    late SqliteKeyProfileRepository repository;

    setUp(() {
      db = KeyLibraryDatabase(NativeDatabase.memory());
      repository = SqliteKeyProfileRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    Future<KeyProfile> save({
      int? id,
      String keywayCode = 'KW-1',
      String? manufacturer = 'Acme',
      String notes = 'notes',
      String pipelineId = _pipeline,
      int dimensions = 4,
      int sampleCount = 2,
      List<double> vector = _e1,
    }) {
      return repository.saveProfileWithEmbedding(
        profile: KeyProfile(
          id: id,
          keywayCode: keywayCode,
          manufacturer: manufacturer,
          notes: notes,
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: pipelineId,
        dimensions: dimensions,
        sampleCount: sampleCount,
        vector: vector,
      );
    }

    test('saves, lists, gets, counts, and pages embeddings', () async {
      final first = await save(
        keywayCode: '  KW-1  ',
        manufacturer: '  Acme  ',
        notes: 'front door',
        vector: _e1,
      );
      expect(first.id, isNotNull);
      expect(first.keywayCode, 'KW-1');
      expect(first.manufacturer, 'Acme');
      expect(first.notes, 'front door');
      expect(first.createdAtMs, first.updatedAtMs);
      expect(first.createdAtMs, greaterThan(0));

      final second = await save(
        keywayCode: 'KW-2',
        manufacturer: '   ',
        notes: '',
        sampleCount: 3,
        vector: _e2,
      );
      expect(second.id, isNotNull);
      expect(second.id, isNot(first.id));
      expect(second.manufacturer, isNull);

      final id1 = first.id!;
      final id2 = second.id!;
      final profiles = await repository.listProfiles();
      expect(profiles.map((profile) => profile.id).toList(), <int>[id2, id1]);
      expect(profiles.first.keywayCode, 'KW-2');
      expect(profiles.last.notes, 'front door');

      expect(await repository.getProfile(id1), first);
      expect(await repository.getProfile(9999), isNull);

      final byIds = await repository.getProfilesByIds(<int>[
        id1,
        id2,
        id1,
        9999,
      ]);
      expect(byIds.keys.toSet(), <int>{id1, id2});
      expect(byIds[id1], first);
      expect(byIds[id2], second);
      expect(await repository.getProfilesByIds(const <int>[]), isEmpty);

      expect(await repository.countProfiles(), 2);
      expect(
        await repository.countEmbeddings(pipelineId: _pipeline, dimensions: 4),
        2,
      );
      expect(
        await repository.countEmbeddings(pipelineId: 'other', dimensions: 4),
        0,
      );
      expect(
        await repository.countEmbeddings(pipelineId: _pipeline, dimensions: 8),
        0,
      );
      expect(
        await repository.countProfilesMissingEmbedding(
          pipelineId: _pipeline,
          dimensions: 4,
        ),
        0,
      );
      expect(
        await repository.countProfilesMissingEmbedding(
          pipelineId: 'other',
          dimensions: 4,
        ),
        2,
      );
      expect(
        await repository.countProfilesMissingEmbedding(
          pipelineId: _pipeline,
          dimensions: 8,
        ),
        2,
      );
      expect(
        await repository.hasEmbedding(
          id1,
          pipelineId: _pipeline,
          dimensions: 4,
        ),
        isTrue,
      );
      expect(
        await repository.hasEmbedding(id1, pipelineId: 'other', dimensions: 4),
        isFalse,
      );
      expect(
        await repository.hasEmbedding(
          id1,
          pipelineId: _pipeline,
          dimensions: 8,
        ),
        isFalse,
      );

      final firstPage = await repository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: 0,
        limit: 1,
      );
      expect(firstPage.rows.map((row) => row.profileId).toList(), <int>[id1]);
      expect(firstPage.nextAfterProfileId, id1);
      expect(firstPage.hasMore, isTrue);
      expect(firstPage.rows.single.pipelineId, _pipeline);
      expect(firstPage.rows.single.dimensions, 4);
      expect(firstPage.rows.single.sampleCount, 2);
      expect(firstPage.rows.single.vector, _e1);
      expect(
        () => firstPage.rows.add(firstPage.rows.single),
        throwsUnsupportedError,
      );

      final secondPage = await repository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: id1,
        limit: 1,
      );
      expect(secondPage.rows.map((row) => row.profileId).toList(), <int>[id2]);
      expect(secondPage.nextAfterProfileId, id2);
      expect(secondPage.hasMore, isFalse);
      expect(secondPage.rows.single.sampleCount, 3);
      expect(secondPage.rows.single.vector, _e2);

      final emptyPage = await repository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: id2,
        limit: 10,
      );
      expect(emptyPage.rows, isEmpty);
      expect(emptyPage.nextAfterProfileId, id2);
      expect(emptyPage.hasMore, isFalse);
    });

    test('updates an existing profile and embedding in place', () async {
      final initial = await save(
        id: null,
        keywayCode: 'OLD',
        manufacturer: 'Acme',
        notes: 'first',
        vector: _e1,
      );
      final id = initial.id!;

      final updated = await save(
        id: id,
        keywayCode: ' NEW ',
        manufacturer: '   ',
        notes: 'updated',
        sampleCount: 3,
        vector: _e2,
      );
      expect(updated.id, id);
      expect(updated.keywayCode, 'NEW');
      expect(updated.manufacturer, isNull);
      expect(updated.notes, 'updated');
      expect(updated.createdAtMs, initial.createdAtMs);
      expect(updated.updatedAtMs, greaterThanOrEqualTo(initial.updatedAtMs));
      expect(await repository.countProfiles(), 1);

      final page = await repository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: 0,
        limit: 10,
      );
      expect(page.rows, hasLength(1));
      expect(page.rows.single.sampleCount, 3);
      expect(page.rows.single.vector, _e2);

      await save(
        id: id,
        keywayCode: 'SECOND PIPELINE',
        pipelineId: 'second-pipeline',
        sampleCount: 2,
        vector: _half,
      );
      expect(await repository.countProfiles(), 1);
      // Saving a new pipeline replaces the stale one for this profile.
      expect(
        await repository.countEmbeddings(pipelineId: _pipeline, dimensions: 4),
        0,
      );
      expect(
        await repository.countEmbeddings(
          pipelineId: 'second-pipeline',
          dimensions: 4,
        ),
        1,
      );
      final secondPipelinePage = await repository.readEmbeddingPage(
        pipelineId: 'second-pipeline',
        dimensions: 4,
        afterProfileId: 0,
        limit: 10,
      );
      expect(secondPipelinePage.rows.single.vector, _half);

      await expectLater(
        save(id: 9999, keywayCode: 'MISSING', vector: _e1),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Key profile 9999 does not exist.',
          ),
        ),
      );
      expect(await repository.countProfiles(), 1);
    });

    test('updates metadata and cascades deletes', () async {
      final saved = await save(
        keywayCode: 'OLD',
        manufacturer: 'Old Maker',
        notes: 'old notes',
      );
      final id = saved.id!;

      final updated = await repository.updateProfileMetadata(
        KeyProfile(
          id: id,
          keywayCode: '  NEW  ',
          manufacturer: '  New Maker  ',
          notes: 'new notes',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
      );
      expect(updated.id, id);
      expect(updated.keywayCode, 'NEW');
      expect(updated.manufacturer, 'New Maker');
      expect(updated.notes, 'new notes');
      expect(updated.createdAtMs, saved.createdAtMs);
      expect(updated.updatedAtMs, greaterThanOrEqualTo(saved.updatedAtMs));
      expect(await repository.getProfile(id), updated);

      final cleared = await repository.updateProfileMetadata(
        KeyProfile(
          id: id,
          keywayCode: 'NEW',
          manufacturer: '   ',
          notes: '',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
      );
      expect(cleared.manufacturer, isNull);
      expect(cleared.notes, '');
      expect(cleared.createdAtMs, saved.createdAtMs);

      await expectLater(
        repository.updateProfileMetadata(
          const KeyProfile(
            keywayCode: 'ANON',
            notes: '',
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.updateProfileMetadata(
          const KeyProfile(
            id: 9999,
            keywayCode: 'MISSING',
            notes: '',
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Key profile 9999 does not exist.',
          ),
        ),
      );

      await repository.deleteProfile(id);
      expect(await repository.getProfile(id), isNull);
      expect(await repository.countProfiles(), 0);
      expect(
        await repository.countEmbeddings(pipelineId: _pipeline, dimensions: 4),
        0,
      );
      final page = await repository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: 0,
        limit: 10,
      );
      expect(page.rows, isEmpty);
      await repository.deleteProfile(id);
    });

    test('rejects invalid save, lookup, and paging arguments', () async {
      await expectLater(save(pipelineId: '   '), throwsA(isA<ArgumentError>()));
      await expectLater(save(dimensions: 0), throwsA(isA<ArgumentError>()));
      await expectLater(save(sampleCount: 1), throwsA(isA<ArgumentError>()));
      await expectLater(save(sampleCount: 6), throwsA(isA<ArgumentError>()));
      await expectLater(
        save(vector: const <double>[1, 0]),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        save(vector: const <double>[2, 0, 0, 0]),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        save(vector: const <double>[double.nan, 0, 0, 0]),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(save(keywayCode: '   '), throwsA(isA<ArgumentError>()));
      expect(await repository.countProfiles(), 0);

      await expectLater(
        repository.countEmbeddings(pipelineId: '  ', dimensions: 4),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.countEmbeddings(pipelineId: _pipeline, dimensions: 0),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.countProfilesMissingEmbedding(
          pipelineId: '  ',
          dimensions: 4,
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.countProfilesMissingEmbedding(
          pipelineId: _pipeline,
          dimensions: 0,
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.hasEmbedding(1, pipelineId: '  ', dimensions: 4),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.hasEmbedding(1, pipelineId: _pipeline, dimensions: 0),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.readEmbeddingPage(
          pipelineId: _pipeline,
          dimensions: 4,
          afterProfileId: -1,
          limit: 10,
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.readEmbeddingPage(
          pipelineId: _pipeline,
          dimensions: 4,
          afterProfileId: 0,
          limit: 0,
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.readEmbeddingPage(
          pipelineId: '  ',
          dimensions: 4,
          afterProfileId: 0,
          limit: 10,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'pages only matching embeddings and rejects non-unit stored data',
      () async {
        final profiles = <KeyProfile>[];
        for (var i = 0; i < 5; i++) {
          profiles.add(await save(keywayCode: 'KW-$i', vector: _e1));
        }
        final otherDims = await save(
          keywayCode: 'DIMS-8',
          dimensions: 8,
          vector: const <double>[1, 0, 0, 0, 0, 0, 0, 0],
        );
        expect(otherDims.id, isNotNull);

        final page1 = await repository.readEmbeddingPage(
          pipelineId: _pipeline,
          dimensions: 4,
          afterProfileId: 0,
          limit: 2,
        );
        expect(
          page1.rows.map((row) => row.profileId).toList(),
          profiles.take(2).map((profile) => profile.id).toList(),
        );
        expect(page1.hasMore, isTrue);
        expect(page1.nextAfterProfileId, profiles[1].id);

        final page2 = await repository.readEmbeddingPage(
          pipelineId: _pipeline,
          dimensions: 4,
          afterProfileId: page1.nextAfterProfileId,
          limit: 2,
        );
        expect(
          page2.rows.map((row) => row.profileId).toList(),
          profiles.skip(2).take(2).map((profile) => profile.id).toList(),
        );
        expect(page2.hasMore, isTrue);
        expect(page2.nextAfterProfileId, profiles[3].id);

        final page3 = await repository.readEmbeddingPage(
          pipelineId: _pipeline,
          dimensions: 4,
          afterProfileId: page2.nextAfterProfileId,
          limit: 2,
        );
        expect(page3.rows.map((row) => row.profileId).toList(), <int>[
          profiles[4].id!,
        ]);
        expect(page3.hasMore, isFalse);
        expect(page3.nextAfterProfileId, profiles[4].id);

        final invalidVector = Float32BlobCodec.encode(const <double>[
          2,
          0,
          0,
          0,
        ]);
        await db.customStatement(
          'UPDATE profile_embeddings SET vector = ? '
          'WHERE profile_id = ? AND pipeline_id = ?',
          <Object?>[invalidVector, profiles.first.id, _pipeline],
        );
        await expectLater(
          repository.readEmbeddingPage(
            pipelineId: _pipeline,
            dimensions: 4,
            afterProfileId: 0,
            limit: 10,
          ),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              'Stored embedding for profile ${profiles.first.id} is not unit norm.',
            ),
          ),
        );
      },
    );

    test('stores two to five aligned references with the centroid', () async {
      final references = <List<double>>[
        _e1,
        _half,
        _e2,
        const <double>[0.8, 0.0, 0.6, 0.0],
        const <double>[0.0, 0.6, 0.0, 0.8],
      ];
      final saved = await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'MULTI',
          notes: 'front and back',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: _pipeline,
        dimensions: 4,
        centroid: _half,
        references: references,
      );
      final id = saved.id!;
      final page = await repository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: 0,
        limit: 10,
      );
      expect(page.rows.single.sampleCount, 5);
      expect(page.rows.single.vector, _half);
      final stored = await repository.readReferenceVectors(
        profileIds: <int>[id],
        pipelineId: _pipeline,
        dimensions: 4,
      );
      expect(stored[id], hasLength(5));
      for (var i = 0; i < references.length; i++) {
        for (var j = 0; j < references[i].length; j++) {
          expect(stored[id]![i][j], closeTo(references[i][j], 1e-6));
        }
      }

      // Saving a smaller replacement set replaces only this pipeline's refs.
      await repository.saveProfileWithReferences(
        profile: saved,
        pipelineId: _pipeline,
        dimensions: 4,
        centroid: _e1,
        references: const <List<double>>[_e1, _e1],
      );
      final replaced = await repository.readReferenceVectors(
        profileIds: <int>[id],
        pipelineId: _pipeline,
        dimensions: 4,
      );
      expect(replaced[id], hasLength(2));

      await repository.saveProfileWithReferences(
        profile: saved,
        pipelineId: 'second-pipeline',
        dimensions: 4,
        centroid: _e2,
        references: const <List<double>>[_e2, _e2, _e2],
      );
      final other = await repository.readReferenceVectors(
        profileIds: <int>[id],
        pipelineId: 'second-pipeline',
        dimensions: 4,
      );
      expect(other[id], hasLength(3));
      final original = await repository.readReferenceVectors(
        profileIds: <int>[id],
        pipelineId: _pipeline,
        dimensions: 4,
      );
      expect(original[id], isNull);
    });

    test('rejects invalid references and cascades reference deletes', () async {
      final saved = await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'CASCADE',
          notes: '',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: _pipeline,
        dimensions: 4,
        centroid: _e1,
        references: const <List<double>>[_e1, _half],
      );
      final id = saved.id!;
      for (final invalid in <List<List<double>>>[
        <List<double>>[_e1],
        <List<double>>[_e1, _e1, _e1, _e1, _e1, _e1],
      ]) {
        await expectLater(
          repository.saveProfileWithReferences(
            profile: saved,
            pipelineId: _pipeline,
            dimensions: 4,
            centroid: _e1,
            references: invalid,
          ),
          throwsArgumentError,
        );
      }
      await expectLater(
        repository.saveProfileWithReferences(
          profile: saved,
          pipelineId: _pipeline,
          dimensions: 4,
          centroid: _e1,
          references: const <List<double>>[
            _e1,
            <double>[2, 0, 0, 0],
          ],
        ),
        throwsArgumentError,
      );
      // The failed saves leave the original references intact.
      final stillThere = await repository.readReferenceVectors(
        profileIds: <int>[id],
        pipelineId: _pipeline,
        dimensions: 4,
      );
      expect(stillThere[id], hasLength(2));

      await repository.deleteProfile(id);
      expect(
        await db.select(db.keyReferenceSamples).get(),
        isEmpty,
        reason: 'References cascade when their profile is deleted.',
      );
    });
  });

  group('AppDatabase lifecycle', () {
    test('creates nested directories and reopens saved data', () async {
      final directory = await Directory.systemTemp.createTemp(
        'key_library_app_database_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = p.join(directory.path, 'nested', 'catalog.sqlite');

      final appDatabase = AppDatabase(overridePath: path);
      final database = await appDatabase.open();
      expect(identical(await appDatabase.open(), database), isTrue);
      final repository = SqliteKeyProfileRepository(database);
      final saved = await repository.saveProfileWithEmbedding(
        profile: const KeyProfile(
          keywayCode: 'KW-1',
          manufacturer: 'Acme',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: _pipeline,
        dimensions: 4,
        sampleCount: 2,
        vector: _e1,
      );
      await appDatabase.close();
      await appDatabase.close();
      expect(File(path).existsSync(), isTrue);

      final reopenedAppDatabase = AppDatabase(overridePath: path);
      final reopened = await reopenedAppDatabase.open();
      final reopenedRepository = SqliteKeyProfileRepository(reopened);
      expect(await reopenedRepository.getProfile(saved.id!), saved);
      final page = await reopenedRepository.readEmbeddingPage(
        pipelineId: _pipeline,
        dimensions: 4,
        afterProfileId: 0,
        limit: 10,
      );
      expect(page.rows.single.vector, _e1);
      await reopenedAppDatabase.close();
    });

    test(
      'uses the legacy key_library.sqlite file in the database path',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'key_library_default_path_',
        );
        addTearDown(() => directory.delete(recursive: true));
        final appDatabase = AppDatabase(
          factory: _FakeDatabaseFactory(directory.path),
        );
        final database = await appDatabase.open();
        expect(
          File(p.join(directory.path, 'key_library.sqlite')).existsSync(),
          isTrue,
        );
        expect(await SqliteKeyProfileRepository(database).countProfiles(), 0);
        await appDatabase.close();
      },
    );
  });
}

class _FakeDatabaseFactory implements sqflite.DatabaseFactory {
  _FakeDatabaseFactory(this.path);

  final String path;

  @override
  Future<String> getDatabasesPath() async => path;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
