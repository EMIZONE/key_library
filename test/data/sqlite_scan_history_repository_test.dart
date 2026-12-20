import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/sqlite_scan_history_repository.dart';
import 'package:offline_key_identifier/data/sqlite/app_database.dart';
import 'package:offline_key_identifier/domain/models/scan_history_entry.dart';

void main() {
  late KeyLibraryDatabase db;
  late SqliteScanHistoryRepository repository;

  setUp(() async {
    db = KeyLibraryDatabase(NativeDatabase.memory());
    repository = SqliteScanHistoryRepository(db);
    await db
        .into(db.keyProfiles)
        .insert(
          KeyProfilesCompanion.insert(
            keywayCode: 'KW-1',
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  ScanHistoryEntry entry({
    required int createdAtMs,
    ScanHistoryKind kind = ScanHistoryKind.identify,
    int? profileId,
    List<int>? diagnostic,
  }) {
    return ScanHistoryEntry(
      createdAtMs: createdAtMs,
      kind: kind,
      profileId: profileId,
      keywayCode: 'KW-1',
      resultLabel: 'Best match',
      similarity: 0.93,
      pipelineId: 'pipeline',
      thumbnailJpeg: Uint8List.fromList(<int>[0xFF, 0xD8, 1, 2, 3]),
      diagnosticJpeg: diagnostic == null
          ? null
          : Uint8List.fromList(diagnostic),
    );
  }

  test('lists newest first and preserves diagnostic bytes', () async {
    final now = DateTime.utc(2026, 12, 19).millisecondsSinceEpoch;
    await repository.add(
      entry(createdAtMs: now - 2000, profileId: 1, diagnostic: <int>[9, 8, 7]),
      nowMs: now,
    );
    await repository.add(
      entry(
        createdAtMs: now - 1000,
        kind: ScanHistoryKind.reference,
        profileId: 1,
      ),
      nowMs: now,
    );

    final listed = await repository.listRecent(nowMs: now);
    expect(listed, hasLength(2));
    expect(listed.first.kind, ScanHistoryKind.reference);
    expect(listed.last.diagnosticJpeg, <int>[9, 8, 7]);
    expect(listed.last.similarity, 0.93);
  });

  test('auto-purges entries older than seven days', () async {
    final now = DateTime.utc(2026, 12, 19).millisecondsSinceEpoch;
    await repository.add(entry(createdAtMs: now - 1000), nowMs: now);
    // Directly insert an aged row so the add-time purge does not hide it.
    await db
        .into(db.scanHistoryEntries)
        .insert(
          ScanHistoryEntriesCompanion.insert(
            createdAtMs: now - scanHistoryRetentionMs - 1,
            kind: 'identify',
            pipelineId: 'pipeline',
            thumbnailJpeg: Uint8List.fromList(<int>[0xFF, 0xD8]),
          ),
        );
    expect(await repository.purgeExpired(nowMs: now), 1);
    expect(await repository.listRecent(nowMs: now), hasLength(1));
  });

  test(
    'deleting a catalog profile keeps history with a null profile id',
    () async {
      final now = DateTime.utc(2026, 12, 19).millisecondsSinceEpoch;
      await repository.add(entry(createdAtMs: now, profileId: 1), nowMs: now);
      await db.delete(db.keyProfiles).go();
      final listed = await repository.listRecent(nowMs: now);
      expect(listed, hasLength(1));
      expect(listed.single.profileId, isNull);
      expect(listed.single.keywayCode, 'KW-1');
    },
  );

  test('delete one and clear all entries', () async {
    final now = DateTime.utc(2026, 12, 19).millisecondsSinceEpoch;
    final first = await repository.add(
      entry(createdAtMs: now - 1000),
      nowMs: now,
    );
    await repository.add(entry(createdAtMs: now), nowMs: now);
    await repository.delete(first);
    expect(await repository.listRecent(nowMs: now), hasLength(1));
    await repository.clear();
    expect(await repository.listRecent(nowMs: now), isEmpty);
  });
}
