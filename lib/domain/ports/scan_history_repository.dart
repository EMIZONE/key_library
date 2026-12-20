import '../models/scan_history_entry.dart';

abstract class ScanHistoryRepository {
  /// Stores a scan entry after removing expired photos.
  Future<int> add(ScanHistoryEntry entry, {int? nowMs});

  /// Newest first. Expired entries are purged before listing.
  Future<List<ScanHistoryEntry>> listRecent({int limit = 100, int? nowMs});

  Future<ScanHistoryEntry?> getById(int id);

  Future<void> delete(int id);

  Future<void> clear();

  /// Removes entries older than [scanHistoryRetentionMs].
  Future<int> purgeExpired({required int nowMs});

  /// Exports every stored entry without applying expiry (for backups).
  Future<List<ScanHistoryEntry>> exportAll();

  /// Replaces all stored entries (used by backup import).
  Future<void> replaceAll(List<ScanHistoryEntry> entries);
}
