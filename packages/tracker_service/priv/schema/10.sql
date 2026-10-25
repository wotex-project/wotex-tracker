CREATE TABLE scopes (scope TEXT PRIMARY KEY, generation INTEGER NOT NULL CHECK(generation >= 0)) STRICT;
CREATE TABLE operations (
  scope TEXT NOT NULL, principal TEXT NOT NULL, id TEXT NOT NULL,
  digest TEXT NOT NULL, result TEXT NOT NULL, expires_at INTEGER NOT NULL,
  PRIMARY KEY(scope, principal, id)
) STRICT;
CREATE TABLE observations (
  scope TEXT NOT NULL, id TEXT NOT NULL, digest TEXT NOT NULL,
  generation INTEGER NOT NULL, document TEXT NOT NULL,
  PRIMARY KEY(scope, id)
) STRICT;
CREATE TABLE records (
  scope TEXT NOT NULL, kind TEXT NOT NULL, id TEXT NOT NULL,
  generation INTEGER NOT NULL, document TEXT NOT NULL,
  PRIMARY KEY(scope, kind, id, generation)
) STRICT;
CREATE TABLE events (
  sequence INTEGER PRIMARY KEY AUTOINCREMENT, scope TEXT NOT NULL,
  generation INTEGER NOT NULL, created_at INTEGER NOT NULL, document TEXT NOT NULL
) STRICT;
CREATE INDEX events_scope ON events(scope, sequence);
CREATE TABLE publications (
  scope TEXT NOT NULL, thing_id TEXT NOT NULL, generation INTEGER NOT NULL,
  operation_id TEXT NOT NULL, document TEXT NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('pending', 'published', 'superseded')),
  cleanup TEXT NOT NULL CHECK(cleanup IN ('pending', 'complete', 'failed')),
  PRIMARY KEY(scope, thing_id, generation)
) STRICT;
CREATE TABLE forward_queue (
  scope TEXT NOT NULL, id TEXT NOT NULL, digest TEXT NOT NULL,
  document TEXT NOT NULL, size_bytes INTEGER NOT NULL CHECK(size_bytes > 0),
  admitted_at INTEGER NOT NULL, expires_at INTEGER NOT NULL,
  attempts INTEGER NOT NULL CHECK(attempts >= 0),
  next_attempt_at INTEGER NOT NULL,
  max_attempts INTEGER NOT NULL CHECK(max_attempts > 0),
  status TEXT NOT NULL CHECK(status IN ('pending', 'delivered', 'discarded')),
  outcome TEXT, settled_at INTEGER,
  PRIMARY KEY(scope, id)
) STRICT;
CREATE INDEX forward_queue_due
  ON forward_queue(scope, status, next_attempt_at, admitted_at, id);
CREATE TABLE rule_states (
  scope TEXT NOT NULL, kind TEXT NOT NULL, rule_id TEXT NOT NULL,
  state_identity TEXT NOT NULL, document TEXT NOT NULL,
  generation INTEGER NOT NULL CHECK(generation > 0), evaluated_at INTEGER NOT NULL,
  transition_identity TEXT NOT NULL,
  PRIMARY KEY(scope, kind, rule_id)
) STRICT;
CREATE TABLE rule_event_intents (
  scope TEXT NOT NULL, id TEXT NOT NULL, digest TEXT NOT NULL,
  kind TEXT NOT NULL, rule_id TEXT NOT NULL,
  generation INTEGER NOT NULL CHECK(generation > 0), created_at INTEGER NOT NULL,
  document TEXT NOT NULL,
  mode TEXT NOT NULL CHECK(mode IN ('live', 'replay')),
  action TEXT NOT NULL CHECK(action IN ('none', 'prohibited', 'separate_authorization_required')),
  PRIMARY KEY(scope, id)
) STRICT;
CREATE INDEX rule_event_scope ON rule_event_intents(scope, rule_id, generation);
CREATE TABLE access_audit (
  sequence INTEGER PRIMARY KEY AUTOINCREMENT,
  scope TEXT NOT NULL, credential_id TEXT NOT NULL, principal TEXT NOT NULL,
  permission TEXT NOT NULL, activity TEXT NOT NULL, occurred_at INTEGER NOT NULL
) STRICT;
CREATE INDEX access_audit_scope ON access_audit(scope, sequence);
CREATE TABLE access_audit_state (
  scope TEXT PRIMARY KEY, coverage_started_at INTEGER NOT NULL,
  truncated INTEGER NOT NULL CHECK(truncated IN (0, 1))
) STRICT;
CREATE TABLE action_intents (
  scope TEXT NOT NULL, principal TEXT NOT NULL, id TEXT NOT NULL,
  digest TEXT NOT NULL, document TEXT NOT NULL, thing_id TEXT NOT NULL,
  thing_generation INTEGER NOT NULL CHECK(thing_generation >= 0),
  admitted_at INTEGER NOT NULL, eligible_at INTEGER NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('pending', 'unknown', 'accepted', 'denied', 'failed')),
  outcome TEXT, claimed_at INTEGER, settled_at INTEGER,
  PRIMARY KEY(scope, principal, id)
) STRICT;
CREATE INDEX action_intents_pending
  ON action_intents(scope, status, eligible_at, admitted_at, id);
PRAGMA user_version = 9;
PRAGMA application_id = 1465143857;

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
