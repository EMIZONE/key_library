const String createKeyProfilesSql = '''
CREATE TABLE key_profiles (
  id INTEGER PRIMARY KEY,
  keyway_code TEXT NOT NULL CHECK (length(trim(keyway_code)) > 0),
  manufacturer TEXT,
  notes TEXT NOT NULL DEFAULT '',
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL
)
''';

const String createProfileEmbeddingsSql = '''
CREATE TABLE profile_embeddings (
  profile_id INTEGER NOT NULL REFERENCES key_profiles(id) ON DELETE CASCADE,
  pipeline_id TEXT NOT NULL,
  dimensions INTEGER NOT NULL CHECK (dimensions > 0),
  sample_count INTEGER NOT NULL CHECK (sample_count IN (2, 3)),
  vector BLOB NOT NULL CHECK (
    typeof(vector) = 'blob' AND length(vector) = 4 * dimensions
  ),
  PRIMARY KEY (profile_id, pipeline_id)
)
''';

const String createEmbeddingsSearchIndexSql = '''
CREATE INDEX ix_embeddings_search
  ON profile_embeddings (pipeline_id, dimensions, profile_id)
''';

/// v2 centroid table: sample counts 2..5 are allowed.
const String createProfileEmbeddingsV2Sql = '''
CREATE TABLE profile_embeddings (
  profile_id INTEGER NOT NULL REFERENCES key_profiles(id) ON DELETE CASCADE,
  pipeline_id TEXT NOT NULL,
  dimensions INTEGER NOT NULL CHECK (dimensions > 0),
  sample_count INTEGER NOT NULL CHECK (sample_count IN (2, 3, 4, 5)),
  vector BLOB NOT NULL CHECK (
    typeof(vector) = 'blob' AND length(vector) = 4 * dimensions
  ),
  PRIMARY KEY (profile_id, pipeline_id)
)
''';

const String createKeyReferenceSamplesSql = '''
CREATE TABLE key_reference_samples (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  profile_id INTEGER NOT NULL REFERENCES key_profiles(id) ON DELETE CASCADE,
  pipeline_id TEXT NOT NULL,
  dimensions INTEGER NOT NULL CHECK (dimensions > 0),
  sample_index INTEGER NOT NULL CHECK (sample_index BETWEEN 0 AND 4),
  vector BLOB NOT NULL CHECK (
    typeof(vector) = 'blob' AND length(vector) = 4 * dimensions
  ),
  created_at_ms INTEGER NOT NULL
)
''';

const String createReferenceSamplesLookupIndexSql = '''
CREATE UNIQUE INDEX ux_reference_samples_lookup
  ON key_reference_samples (profile_id, pipeline_id, dimensions, sample_index)
''';
