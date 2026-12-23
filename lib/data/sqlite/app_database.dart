import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;

import 'ios_backup_exclusion.dart';
import 'schema.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Drift database for the catalog schema.
///
/// v2 adds reference samples; v3 adds short-lived scan history thumbnails;
/// v4 adds persistent reference photos; v5 adds keyrings ("llaveros"),
/// many-to-many memberships, and optional icon colours for keys and keyrings;
/// v8 adds persistent high-quality reference originals for pipeline re-scans.
@DriftDatabase(
  tables: <Type>[
    KeyProfiles,
    ProfileEmbeddings,
    KeyReferenceSamples,
    ScanHistoryEntries,
    KeyReferencePhotos,
    KeyReferenceOriginals,
    Keyrings,
    KeyringMembers,
    AppSettings,
  ],
)
class KeyLibraryDatabase extends _$KeyLibraryDatabase {
  KeyLibraryDatabase(super.executor);

  /// Opens [file] with SQLite on native platforms.
  factory KeyLibraryDatabase.openFile(File file, {bool logStatements = false}) {
    return KeyLibraryDatabase(
      NativeDatabase(
        file,
        logStatements: logStatements,
        setup: (db) {
          db.execute('PRAGMA foreign_keys = ON');
        },
      ),
    );
  }

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from > to) {
        throw StateError('Database downgrade $from -> $to is not supported.');
      }
      if (from < 2) {
        await _migrateV1ToV2();
      }
      if (from < 3) {
        await m.createTable(scanHistoryEntries);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS ix_scan_history_created '
          'ON scan_history (created_at_ms)',
        );
      }
      if (from < 4) {
        await m.createTable(keyReferencePhotos);
      }
      if (from < 5) {
        await m.createTable(keyrings);
        await m.createTable(keyringMembers);
        await m.addColumn(keyProfiles, keyProfiles.colorValue);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS ix_keyring_members_profile '
          'ON keyring_members (profile_id)',
        );
      }
      if (from < 6) {
        await m.createTable(appSettings);
      }
      if (from < 7) {
        await m.addColumn(keyProfiles, keyProfiles.keyType);
      }
      if (from < 9 && from >= 5) {
        await m.addColumn(keyrings, keyrings.sortOrder);
      }
      if (from < 8) {
        await m.createTable(keyReferenceOriginals);
        // Drop rows left behind by scanner pipeline versions that are no
        // longer active for any key type.
        const activePipelineOnly =
            "pipeline_id IN ('key-blade-geometry-v20.p1', 'key-dimple-v6.p1')";
        const activeWithDimensions =
            "(pipeline_id = 'key-blade-geometry-v20.p1' AND dimensions = 768) "
            "OR (pipeline_id = 'key-dimple-v6.p1' AND dimensions = 1152)";
        // Keep rows of profiles that only have an old pipeline (legacy
        // catalogs still need to show them for re-enrollment); only remove
        // stale pipelines for profiles that already have an active one.
        const activeProfiles =
            'SELECT profile_id FROM profile_embeddings '
            'WHERE $activeWithDimensions';
        await customStatement(
          'DELETE FROM profile_embeddings '
          'WHERE NOT ($activeWithDimensions) '
          'AND profile_id IN ($activeProfiles)',
        );
        await customStatement(
          'DELETE FROM key_reference_samples '
          'WHERE NOT ($activeWithDimensions) '
          'AND profile_id IN ($activeProfiles)',
        );
        await customStatement(
          'DELETE FROM key_reference_photos '
          'WHERE NOT ($activePipelineOnly) '
          'AND profile_id IN ($activeProfiles)',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// v2 relaxes the centroid sample-count check and adds per-reference rows.
  /// SQLite cannot alter a CHECK constraint in place, so the centroid table is
  /// rebuilt and all existing metadata and vectors are copied across.
  Future<void> _migrateV1ToV2() async {
    await customStatement(
      'ALTER TABLE profile_embeddings RENAME TO profile_embeddings_v1',
    );
    await customStatement(createProfileEmbeddingsV2Sql);
    await customStatement(
      'INSERT INTO profile_embeddings '
      '(profile_id, pipeline_id, dimensions, sample_count, vector) '
      'SELECT profile_id, pipeline_id, dimensions, sample_count, vector '
      'FROM profile_embeddings_v1',
    );
    await customStatement('DROP TABLE profile_embeddings_v1');
    await customStatement(createEmbeddingsSearchIndexSql);
    await customStatement(createKeyReferenceSamplesSql);
    await customStatement(createReferenceSamplesLookupIndexSql);
  }
}

/// Owns the application's catalog file and its Drift connection.
///
/// The file name and directory resolution intentionally match the legacy
/// sqflite location so existing catalogs are opened in place. sqflite is only
/// used to look up the platform database directory.
class AppDatabase {
  AppDatabase({
    sqflite.DatabaseFactory? factory,
    String? overridePath,
    IosBackupExclusion? backupExclusion,
  }) : _factory = factory,
       _overridePath = overridePath,
       _backupExclusion = backupExclusion ?? IosBackupExclusion();

  final sqflite.DatabaseFactory? _factory;
  final String? _overridePath;
  final IosBackupExclusion _backupExclusion;

  Future<KeyLibraryDatabase>? _openFuture;

  Future<KeyLibraryDatabase> open() {
    return _openFuture ??= _open();
  }

  Future<KeyLibraryDatabase> _open() async {
    final String path;
    if (_overridePath != null) {
      path = _overridePath;
      await Directory(p.dirname(path)).create(recursive: true);
    } else {
      final factory = _factory ?? sqflite.databaseFactory;
      final databaseDirectory = await factory.getDatabasesPath();
      await Directory(databaseDirectory).create(recursive: true);
      await _backupExclusion.excludeDirectory(databaseDirectory);
      path = p.join(databaseDirectory, 'key_library.sqlite');
    }
    final database = KeyLibraryDatabase.openFile(File(path));
    try {
      // Force Drift to run its open/migration checks before returning.
      await database.customSelect('SELECT 1').getSingle();
    } on Object {
      await database.close();
      rethrow;
    }
    return database;
  }

  Future<void> close() async {
    final future = _openFuture;
    _openFuture = null;
    if (future == null) return;
    final database = await future;
    await database.close();
  }
}
