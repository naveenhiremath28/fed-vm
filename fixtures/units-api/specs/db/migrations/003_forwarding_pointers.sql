-- 003_forwarding_pointers.sql — units-federation Slice 0
-- Phase 1.3: new table for migration grace pointers.
-- See docs/specs/units-federation/07a-migration-scripts.md §1.3

BEGIN;

CREATE TABLE forwarding_pointers (
  did            VARCHAR(255) PRIMARY KEY,
  new_home       VARCHAR(255) NOT NULL,
  installed_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  grace_until    TIMESTAMPTZ NOT NULL,
  signed_record  JSONB NOT NULL,
  created_by     VARCHAR(255) NOT NULL,
  txn_id         VARCHAR(255)
);

CREATE INDEX idx_forwarding_grace ON forwarding_pointers(grace_until);
CREATE INDEX idx_forwarding_new_home ON forwarding_pointers(new_home);

COMMENT ON TABLE forwarding_pointers IS 'After account migration, source instance returns FORWARD pointing at new_home until grace_until.';

COMMIT;
