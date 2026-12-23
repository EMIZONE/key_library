import 'package:drift/drift.dart';

/// Drift mapping of the `key_profiles` table in `schema.dart`.
@DataClassName('KeyProfileRow')
class KeyProfiles extends Table {
  @override
  String get tableName => 'key_profiles';

  // `id` already carries the v1 column-level `PRIMARY KEY`; don't also emit a
  // redundant table-level `PRIMARY KEY ("id")` constraint.
  @override
  bool get dontWriteConstraints => true;

  IntColumn get id =>
      integer().nullable().named('id').customConstraint('PRIMARY KEY')();

  TextColumn get keywayCode => text()
      .named('keyway_code')
      .check(const CustomExpression<bool>('length(trim(keyway_code)) > 0'))();

  TextColumn get manufacturer => text().nullable().named('manufacturer')();

  TextColumn get notes =>
      text().named('notes').withDefault(const Constant(''))();

  IntColumn get colorValue => integer().nullable().named('color_value')();

  TextColumn get keyType =>
      text().named('key_type').withDefault(const Constant('teeth'))();

  IntColumn get createdAtMs => integer().named('created_at_ms')();

  IntColumn get updatedAtMs => integer().named('updated_at_ms')();
}

/// User-defined groups of keys ("llaveros").
@DataClassName('KeyringRow')
class Keyrings extends Table {
  @override
  String get tableName => 'keyrings';

  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()
      .named('name')
      .check(const CustomExpression<bool>('length(trim(name)) > 0'))();

  IntColumn get colorValue => integer().nullable().named('color_value')();

  IntColumn get sortOrder =>
      integer().named('sort_order').withDefault(const Constant(0))();

  IntColumn get createdAtMs => integer().named('created_at_ms')();

  IntColumn get updatedAtMs => integer().named('updated_at_ms')();
}

/// Small key/value store for non-sensitive app preferences (theme, language,
/// lock flags). Secrets such as PIN hashes live in secure storage instead.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text().named('key')();

  TextColumn get value => text().named('value')();

  @override
  Set<Column> get primaryKey => {key};
}

/// Many-to-many membership between key profiles and keyrings.
@DataClassName('KeyringMemberRow')
@TableIndex(name: 'ix_keyring_members_profile', columns: {#profileId})
class KeyringMembers extends Table {
  @override
  String get tableName => 'keyring_members';

  IntColumn get keyringId => integer()
      .named('keyring_id')
      .references(Keyrings, #id, onDelete: KeyAction.cascade)();

  IntColumn get profileId => integer()
      .named('profile_id')
      .references(KeyProfiles, #id, onDelete: KeyAction.cascade)();

  IntColumn get addedAtMs => integer().named('added_at_ms')();

  @override
  Set<Column> get primaryKey => {keyringId, profileId};
}

/// Drift mapping of the `profile_embeddings` centroid table.
@DataClassName('ProfileEmbeddingRow')
@TableIndex(
  name: 'ix_embeddings_search',
  columns: {#pipelineId, #dimensions, #profileId},
)
class ProfileEmbeddings extends Table {
  @override
  String get tableName => 'profile_embeddings';

  IntColumn get profileId => integer()
      .named('profile_id')
      .references(KeyProfiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get pipelineId => text().named('pipeline_id')();

  IntColumn get dimensions => integer()
      .named('dimensions')
      .check(const CustomExpression<bool>('dimensions > 0'))();

  IntColumn get sampleCount => integer()
      .named('sample_count')
      .check(const CustomExpression<bool>('sample_count IN (2, 3, 4, 5)'))();

  BlobColumn get vector => blob()
      .named('vector')
      .check(
        const CustomExpression<bool>(
          "typeof(vector) = 'blob' AND length(vector) = 4 * dimensions",
        ),
      )();

  @override
  Set<Column> get primaryKey => {profileId, pipelineId};
}

/// Individual accepted reference descriptors for a profile and pipeline.
///
/// The centroid remains in `profile_embeddings` for quick first-pass ranking;
/// these rows allow later identification to verify candidates against every
/// accepted appearance (front, back, tilted, and so on).
@DataClassName('KeyReferenceSampleRow')
@TableIndex(
  name: 'ux_reference_samples_lookup',
  columns: {#profileId, #pipelineId, #dimensions, #sampleIndex},
  unique: true,
)
class KeyReferenceSamples extends Table {
  @override
  String get tableName => 'key_reference_samples';

  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId => integer()
      .named('profile_id')
      .references(KeyProfiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get pipelineId => text().named('pipeline_id')();

  IntColumn get dimensions => integer()
      .named('dimensions')
      .check(const CustomExpression<bool>('dimensions > 0'))();

  IntColumn get sampleIndex => integer()
      .named('sample_index')
      .check(const CustomExpression<bool>('sample_index BETWEEN 0 AND 4'))();

  BlobColumn get vector => blob()
      .named('vector')
      .check(
        const CustomExpression<bool>(
          "typeof(vector) = 'blob' AND length(vector) = 4 * dimensions",
        ),
      )();

  IntColumn get createdAtMs => integer().named('created_at_ms')();
}

/// Short-lived scan history with low-resolution review photos.
///
/// Rows are purged after seven days. Catalog metadata and descriptors are not
/// stored here and are never removed by history cleanup.
@DataClassName('ScanHistoryRow')
@TableIndex(name: 'ix_scan_history_created', columns: {#createdAtMs})
class ScanHistoryEntries extends Table {
  @override
  String get tableName => 'scan_history';

  IntColumn get id => integer().autoIncrement()();

  IntColumn get createdAtMs => integer().named('created_at_ms')();

  TextColumn get kind => text()
      .named('kind')
      .check(
        const CustomExpression<bool>("kind IN ('identify', 'reference')"),
      )();

  IntColumn get profileId => integer()
      .nullable()
      .named('profile_id')
      .references(KeyProfiles, #id, onDelete: KeyAction.setNull)();

  TextColumn get keywayCode => text().nullable().named('keyway_code')();

  TextColumn get resultLabel => text().nullable().named('result_label')();

  RealColumn get similarity => real().nullable().named('similarity')();

  TextColumn get pipelineId => text().named('pipeline_id')();

  BlobColumn get thumbnailJpeg => blob().named('thumbnail_jpeg')();

  BlobColumn get diagnosticJpeg => blob().nullable().named('diagnostic_jpeg')();
}

/// Persistent high-quality originals kept for automatic pipeline re-scans.
///
/// Keyed by profile and sample index only (not by pipeline) so the same
/// immutable JPEG can be processed again when the scanner pipeline changes.
@DataClassName('KeyReferenceOriginalRow')
class KeyReferenceOriginals extends Table {
  @override
  String get tableName => 'key_reference_originals';

  IntColumn get profileId => integer()
      .named('profile_id')
      .references(KeyProfiles, #id, onDelete: KeyAction.cascade)();

  IntColumn get sampleIndex => integer()
      .named('sample_index')
      .check(const CustomExpression<bool>('sample_index BETWEEN 0 AND 4'))();

  BlobColumn get jpeg => blob().named('jpeg')();

  IntColumn get width => integer().named('width')();

  IntColumn get height => integer().named('height')();

  TextColumn get captureRegion => text().nullable().named('capture_region')();

  IntColumn get createdAtMs => integer().named('created_at_ms')();

  @override
  Set<Column> get primaryKey => {profileId, sampleIndex};
}

/// Persistent low-resolution photos for accepted reference samples.
///
/// Unlike scan history, these rows live for the lifetime of the key profile
/// and are replaced atomically with the reference samples.
@DataClassName('KeyReferencePhotoRow')
class KeyReferencePhotos extends Table {
  @override
  String get tableName => 'key_reference_photos';

  IntColumn get profileId => integer()
      .named('profile_id')
      .references(KeyProfiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get pipelineId => text().named('pipeline_id')();

  IntColumn get sampleIndex => integer()
      .named('sample_index')
      .check(const CustomExpression<bool>('sample_index BETWEEN 0 AND 4'))();

  BlobColumn get thumbnailJpeg => blob().named('thumbnail_jpeg')();

  BlobColumn get diagnosticJpeg => blob().nullable().named('diagnostic_jpeg')();

  IntColumn get createdAtMs => integer().named('created_at_ms')();

  @override
  Set<Column> get primaryKey => {profileId, pipelineId, sampleIndex};
}
