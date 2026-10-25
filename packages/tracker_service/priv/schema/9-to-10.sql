CREATE TABLE route_recordings (
  scope TEXT NOT NULL, source_key TEXT NOT NULL, observation_id TEXT NOT NULL,
  record_index INTEGER NOT NULL CHECK(record_index >= 0),
  generation INTEGER NOT NULL CHECK(generation > 0), received_at INTEGER NOT NULL,
  reported_at INTEGER NOT NULL, trusted_at INTEGER NOT NULL, fallback_at INTEGER NOT NULL,
  indexed_generation INTEGER NOT NULL CHECK(indexed_generation >= generation),
  document TEXT NOT NULL,
  PRIMARY KEY(scope, observation_id, record_index),
  FOREIGN KEY(scope, observation_id) REFERENCES observations(scope,id) ON DELETE CASCADE
) STRICT, WITHOUT ROWID;
CREATE UNIQUE INDEX route_public_id ON route_recordings(scope,json_extract(document,'$.public_id'));
CREATE INDEX route_reported ON route_recordings(scope,source_key,reported_at,generation,record_index);
CREATE INDEX route_trusted ON route_recordings(scope,source_key,trusted_at,generation,record_index);
CREATE INDEX route_fallback ON route_recordings(scope,source_key,fallback_at,generation,record_index);
CREATE TABLE route_associations (
  scope TEXT NOT NULL, id TEXT NOT NULL, thing_id TEXT NOT NULL, source_key TEXT NOT NULL,
  opened_generation INTEGER NOT NULL CHECK(opened_generation > 0),
  closed_generation INTEGER CHECK(closed_generation > opened_generation),
  initial_observation_id TEXT,
  PRIMARY KEY(scope,id)
) STRICT, WITHOUT ROWID;
CREATE UNIQUE INDEX route_active_source ON route_associations(scope,source_key) WHERE closed_generation IS NULL;
CREATE UNIQUE INDEX route_active_thing ON route_associations(scope,thing_id) WHERE closed_generation IS NULL;
CREATE INDEX route_thing_epochs ON route_associations(scope,thing_id,opened_generation);
PRAGMA user_version = 10;
