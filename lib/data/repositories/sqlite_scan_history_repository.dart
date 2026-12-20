import 'package:drift/drift.dart';

import '../../domain/models/scan_history_entry.dart';
import '../../domain/ports/scan_history_repository.dart';
import '../sqlite/app_database.dart';

class SqliteScanHistoryRepository implements ScanHistoryRepository {
  SqliteScanHistoryRepository(this._db);

  final KeyLibraryDatabase _db;

  @override
  Future<int> add(ScanHistoryEntry entry, {int? nowMs}) async {
    final now = nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await purgeExpired(nowMs: now);
    return _db
        .into(_db.scanHistoryEntries)
        .insert(
          ScanHistoryEntriesCompanion.insert(
            createdAtMs: entry.createdAtMs,
            kind: entry.kind.name,
            profileId: Value<int?>(entry.profileId),
            keywayCode: Value<String?>(entry.keywayCode),
            resultLabel: Value<String?>(entry.resultLabel),
            similarity: Value<double?>(entry.similarity),
            pipelineId: entry.pipelineId,
            thumbnailJpeg: entry.thumbnailJpeg,
            diagnosticJpeg: Value<Uint8List?>(entry.diagnosticJpeg),
          ),
        );
  }

  @override
  Future<List<ScanHistoryEntry>> listRecent({
    int limit = 100,
    int? nowMs,
  }) async {
    final now = nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await purgeExpired(nowMs: now);
    final effectiveLimit = limit.clamp(1, 500);
    final query = _db.select(_db.scanHistoryEntries)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAtMs),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(effectiveLimit);
    final rows = await query.get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<ScanHistoryEntry?> getById(int id) async {
    final row =
        await (_db.select(_db.scanHistoryEntries)
              ..where((t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<void> delete(int id) async {
    await (_db.delete(
      _db.scanHistoryEntries,
    )..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> clear() async {
    await _db.delete(_db.scanHistoryEntries).go();
  }

  @override
  Future<int> purgeExpired({required int nowMs}) async {
    final cutoff = nowMs - scanHistoryRetentionMs;
    return (_db.delete(
      _db.scanHistoryEntries,
    )..where((t) => t.createdAtMs.isSmallerThanValue(cutoff))).go();
  }

  @override
  Future<List<ScanHistoryEntry>> exportAll() async {
    final rows =
        await (_db.select(_db.scanHistoryEntries)..orderBy([
              (t) => OrderingTerm.desc(t.createdAtMs),
              (t) => OrderingTerm.desc(t.id),
            ]))
            .get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<void> replaceAll(List<ScanHistoryEntry> entries) async {
    await _db.transaction(() async {
      await _db.delete(_db.scanHistoryEntries).go();
      for (final entry in entries) {
        await _db
            .into(_db.scanHistoryEntries)
            .insert(
              ScanHistoryEntriesCompanion.insert(
                createdAtMs: entry.createdAtMs,
                kind: entry.kind.name,
                profileId: Value<int?>(entry.profileId),
                keywayCode: Value<String?>(entry.keywayCode),
                resultLabel: Value<String?>(entry.resultLabel),
                similarity: Value<double?>(entry.similarity),
                pipelineId: entry.pipelineId,
                thumbnailJpeg: entry.thumbnailJpeg,
                diagnosticJpeg: Value<Uint8List?>(entry.diagnosticJpeg),
              ),
            );
      }
    });
  }

  static ScanHistoryEntry _fromRow(ScanHistoryRow row) {
    ScanHistoryKind kind;
    try {
      kind = ScanHistoryKind.values.byName(row.kind);
    } on ArgumentError {
      kind = ScanHistoryKind.identify;
    }
    return ScanHistoryEntry(
      id: row.id,
      createdAtMs: row.createdAtMs,
      kind: kind,
      profileId: row.profileId,
      keywayCode: row.keywayCode,
      resultLabel: row.resultLabel,
      similarity: row.similarity,
      pipelineId: row.pipelineId,
      thumbnailJpeg: row.thumbnailJpeg,
      diagnosticJpeg: row.diagnosticJpeg,
    );
  }
}
