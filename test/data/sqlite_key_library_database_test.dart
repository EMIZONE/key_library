import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/float32_blob_codec.dart';
import 'package:offline_key_identifier/data/sqlite/app_database.dart';
import 'package:offline_key_identifier/data/sqlite/schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('KeyLibraryDatabase', () {
    late KeyLibraryDatabase db;

    setUp(() {
      db = KeyLibraryDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('creates the v9 schema with foreign keys enabled', () async {
      final foreignKeys = await db
          .customSelect('PRAGMA foreign_keys')
          .getSingle();
      expect(foreignKeys.data.values.single, 1);

      final userVersion = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(userVersion.data.values.single, 9);

      final entities = await db
          .customSelect(
            "SELECT type, name, tbl_name FROM sqlite_master "
            "WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name",
          )
          .get();
      expect(
        entities
            .map(
              (row) => (
                row.data['type'] as String,
                row.data['name'] as String,
                row.data['tbl_name'] as String,
              ),
            )
            .toList(),
        <(String, String, String)>[
          ('index', 'ix_embeddings_search', 'profile_embeddings'),
          ('index', 'ix_keyring_members_profile', 'keyring_members'),
          ('index', 'ix_scan_history_created', 'scan_history'),
          ('index', 'ux_reference_samples_lookup', 'key_reference_samples'),
          ('table', 'app_settings', 'app_settings'),
          ('table', 'key_profiles', 'key_profiles'),
          ('table', 'key_reference_originals', 'key_reference_originals'),
          ('table', 'key_reference_photos', 'key_reference_photos'),
          ('table', 'key_reference_samples', 'key_reference_samples'),
          ('table', 'keyring_members', 'keyring_members'),
          ('table', 'keyrings', 'keyrings'),
          ('table', 'profile_embeddings', 'profile_embeddings'),
          ('table', 'scan_history', 'scan_history'),
        ],
      );

      final keyProfileColumns = await db
          .customSelect("PRAGMA table_info('key_profiles')")
          .get();
      expect(
        keyProfileColumns
            .map(
              (row) => (
                row.data['name'] as String,
                row.data['type'] as String,
                row.data['notnull'] as int,
                row.data['dflt_value'],
                row.data['pk'] as int,
              ),
            )
            .toList(),
        <(String, String, int, Object?, int)>[
          ('id', 'INTEGER', 0, null, 1),
          ('keyway_code', 'TEXT', 1, null, 0),
          ('manufacturer', 'TEXT', 0, null, 0),
          ('notes', 'TEXT', 1, "''", 0),
          ('color_value', 'INTEGER', 0, null, 0),
          ('key_type', 'TEXT', 1, "'teeth'", 0),
          ('created_at_ms', 'INTEGER', 1, null, 0),
          ('updated_at_ms', 'INTEGER', 1, null, 0),
        ],
      );

      final embeddingColumns = await db
          .customSelect("PRAGMA table_info('profile_embeddings')")
          .get();
      expect(
        embeddingColumns
            .map(
              (row) => (
                row.data['name'] as String,
                row.data['type'] as String,
                row.data['notnull'] as int,
                row.data['pk'] as int,
              ),
            )
            .toList(),
        <(String, String, int, int)>[
          ('profile_id', 'INTEGER', 1, 1),
          ('pipeline_id', 'TEXT', 1, 2),
          ('dimensions', 'INTEGER', 1, 0),
          ('sample_count', 'INTEGER', 1, 0),
          ('vector', 'BLOB', 1, 0),
        ],
      );

      final indexColumns = await db
          .customSelect("PRAGMA index_info('ix_embeddings_search')")
          .get();
      expect(
        indexColumns.map((row) => row.data['name'] as String).toList(),
        <String>['pipeline_id', 'dimensions', 'profile_id'],
      );
    });

    test('stores profiles and embeddings and cascades deletes', () async {
      final vector = Float32BlobCodec.encode(<double>[0.0, 1.0, 0.0, 0.0]);
      final profileId = await db
          .into(db.keyProfiles)
          .insert(
            KeyProfilesCompanion.insert(
              keywayCode: 'KW-1',
              createdAtMs: 100,
              updatedAtMs: 100,
            ),
          );
      expect(profileId, 1);

      await db
          .into(db.profileEmbeddings)
          .insert(
            ProfileEmbeddingsCompanion.insert(
              profileId: profileId,
              pipelineId: 'pipeline',
              dimensions: 4,
              sampleCount: 3,
              vector: vector,
            ),
          );

      final profile = await db.select(db.keyProfiles).getSingle();
      expect(profile.id, profileId);
      expect(profile.keywayCode, 'KW-1');
      expect(profile.manufacturer, isNull);
      expect(profile.notes, '');

      final embedding = await db.select(db.profileEmbeddings).getSingle();
      expect(embedding.profileId, profileId);
      expect(embedding.pipelineId, 'pipeline');
      expect(embedding.dimensions, 4);
      expect(embedding.sampleCount, 3);
      expect(embedding.vector, vector);

      await (db.delete(
        db.keyProfiles,
      )..where((t) => t.id.equals(profileId))).go();
      expect(await db.select(db.keyProfiles).get(), isEmpty);
      expect(await db.select(db.profileEmbeddings).get(), isEmpty);
    });

    test('enforces profile and embedding checks', () async {
      Future<void> expectSqliteError(Future<void> Function() action) async {
        await expectLater(action(), throwsA(isA<SqliteException>()));
      }

      await expectSqliteError(
        () => db.customStatement(
          'INSERT INTO key_profiles (keyway_code, created_at_ms, updated_at_ms) '
          "VALUES ('   ', 1, 1)",
        ),
      );
      expect(await db.select(db.keyProfiles).get(), isEmpty);

      final profileId = await db
          .into(db.keyProfiles)
          .insert(
            KeyProfilesCompanion.insert(
              keywayCode: 'KW-1',
              createdAtMs: 100,
              updatedAtMs: 100,
            ),
          );
      final validVector = Float32BlobCodec.encode(<double>[1.0, 0.0, 0.0, 0.0]);

      Future<void> insertEmbedding({
        int? profile = 1,
        String pipeline = 'pipeline',
        int dimensions = 4,
        int sampleCount = 2,
        Object? vector,
      }) {
        return db.customStatement(
          'INSERT INTO profile_embeddings '
          '(profile_id, pipeline_id, dimensions, sample_count, vector) '
          'VALUES (?, ?, ?, ?, ?)',
          <Object?>[
            profile ?? profileId,
            pipeline,
            dimensions,
            sampleCount,
            vector ?? validVector,
          ],
        );
      }

      await expectSqliteError(() => insertEmbedding(dimensions: 0));
      await expectSqliteError(() => insertEmbedding(sampleCount: 1));
      await expectSqliteError(() => insertEmbedding(sampleCount: 6));
      await expectSqliteError(() => insertEmbedding(vector: Uint8List(12)));
      await expectSqliteError(() => insertEmbedding(vector: 'abcd'));
      await expectSqliteError(() => insertEmbedding(profile: 999));

      await insertEmbedding();
      await expectSqliteError(() => insertEmbedding());
      await expectSqliteError(
        () => insertEmbedding(pipeline: 'other', dimensions: 0),
      );
      await expectSqliteError(
        () => insertEmbedding(pipeline: 'other', sampleCount: 1),
      );
      await insertEmbedding(pipeline: 'other', sampleCount: 5);

      final stored = await db.select(db.profileEmbeddings).get();
      expect(stored, hasLength(2));
      expect(stored.map((row) => row.sampleCount).toSet(), <int>{2, 5});
    });

    test('rejects opening a newer schema version', () async {
      final directory = await Directory.systemTemp.createTemp(
        'key_library_drift_version_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File(p.join(directory.path, 'newer.sqlite'));
      final legacy = sqlite.sqlite3.open(file.path);
      legacy.execute('PRAGMA user_version = 10');
      legacy.close();

      final newer = KeyLibraryDatabase.openFile(file);
      addTearDown(newer.close);
      await expectLater(
        newer.customSelect('SELECT 1').get(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Database downgrade 10 -> 9 is not supported.',
          ),
        ),
      );
    });
  });

  group('KeyLibraryDatabase legacy v1 compatibility', () {
    test('migrates an existing sqflite v1 catalog and preserves data', () async {
      final directory = await Directory.systemTemp.createTemp(
        'key_library_drift_legacy_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File(p.join(directory.path, 'key_library.sqlite'));
      final profileVector = Float32BlobCodec.encode(<double>[
        0.5,
        0.5,
        0.5,
        0.5,
      ]);
      const pipelineId = 'key-mobilenetv3s-float32-224-v1.p1';

      final legacy = sqlite.sqlite3.open(file.path);
      legacy.execute(createKeyProfilesSql);
      legacy.execute(createProfileEmbeddingsSql);
      legacy.execute(createEmbeddingsSearchIndexSql);
      legacy.execute(
        'INSERT INTO key_profiles '
        '(id, keyway_code, manufacturer, notes, created_at_ms, updated_at_ms) '
        "VALUES (7, 'SC1', 'Schlage', 'front door', 1000, 2000)",
      );
      legacy.execute(
        'INSERT INTO profile_embeddings '
        '(profile_id, pipeline_id, dimensions, sample_count, vector) '
        'VALUES (?, ?, 4, 3, ?)',
        <Object?>[7, pipelineId, profileVector],
      );
      legacy.execute('PRAGMA user_version = 1');
      legacy.close();

      final db = KeyLibraryDatabase.openFile(file);
      addTearDown(db.close);

      final profiles = await db.select(db.keyProfiles).get();
      expect(profiles, hasLength(1));
      expect(profiles.single.id, 7);
      expect(profiles.single.keywayCode, 'SC1');
      expect(profiles.single.manufacturer, 'Schlage');
      expect(profiles.single.notes, 'front door');
      expect(profiles.single.createdAtMs, 1000);
      expect(profiles.single.updatedAtMs, 2000);

      final embeddings = await db.select(db.profileEmbeddings).get();
      expect(embeddings, hasLength(1));
      expect(embeddings.single.profileId, 7);
      expect(embeddings.single.pipelineId, pipelineId);
      expect(embeddings.single.dimensions, 4);
      expect(embeddings.single.sampleCount, 3);
      expect(embeddings.single.vector, profileVector);

      final schemaAfter = await db
          .customSelect(
            'SELECT type, name, tbl_name, sql FROM sqlite_master '
            "WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name",
          )
          .get();
      final entityNames = schemaAfter
          .map((row) => row.data['name'] as String)
          .toSet();
      expect(
        entityNames,
        containsAll(<String>{
          'key_profiles',
          'profile_embeddings',
          'key_reference_photos',
          'key_reference_samples',
          'keyrings',
          'keyring_members',
          'scan_history',
          'ix_embeddings_search',
          'ix_keyring_members_profile',
          'ix_scan_history_created',
          'ux_reference_samples_lookup',
        }),
      );
      expect(
        await db.select(db.keyReferenceSamples).get(),
        isEmpty,
        reason: 'Legacy centroids have no individual references to copy.',
      );
      final userVersion = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(userVersion.data.values.single, 9);
      final foreignKeys = await db
          .customSelect('PRAGMA foreign_keys')
          .getSingle();
      expect(foreignKeys.data.values.single, 1);

      final newProfileId = await db
          .into(db.keyProfiles)
          .insert(
            KeyProfilesCompanion.insert(
              keywayCode: 'KW-2',
              createdAtMs: 3000,
              updatedAtMs: 3000,
            ),
          );
      expect(newProfileId, greaterThan(7));
      await db
          .into(db.profileEmbeddings)
          .insert(
            ProfileEmbeddingsCompanion.insert(
              profileId: newProfileId,
              pipelineId: pipelineId,
              dimensions: 4,
              sampleCount: 5,
              vector: Float32BlobCodec.encode(<double>[1.0, 0.0, 0.0, 0.0]),
            ),
          );
      await db
          .into(db.keyReferenceSamples)
          .insert(
            KeyReferenceSamplesCompanion.insert(
              profileId: newProfileId,
              pipelineId: pipelineId,
              dimensions: 4,
              sampleIndex: 0,
              vector: Float32BlobCodec.encode(<double>[1.0, 0.0, 0.0, 0.0]),
              createdAtMs: 3000,
            ),
          );
      await db.close();

      final reopened = sqlite.sqlite3.open(file.path);
      addTearDown(reopened.close);
      expect(
        reopened.select('SELECT COUNT(*) AS c FROM key_profiles').single['c'],
        2,
      );
      expect(
        reopened
            .select('SELECT COUNT(*) AS c FROM profile_embeddings')
            .single['c'],
        2,
      );
      expect(
        reopened
            .select('SELECT COUNT(*) AS c FROM key_reference_samples')
            .single['c'],
        1,
      );
      expect(reopened.userVersion, 9);
    });
  });
}
