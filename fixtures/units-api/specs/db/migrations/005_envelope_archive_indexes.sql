-- 005_envelope_archive_indexes.sql — units-federation Slice 0
-- Phase 1.3: observability hook columns on transactions.
-- See docs/specs/units-federation/07a-migration-scripts.md §1.5

BEGIN;

ALTER TABLE transactions
  ADD COLUMN inbound_envelope_id  BIGINT,
  ADD COLUMN outbound_envelope_id BIGINT;

CREATE INDEX idx_transactions_inbound_envelope
  ON transactions(inbound_envelope_id) WHERE inbound_envelope_id IS NOT NULL;
CREATE INDEX idx_transactions_outbound_envelope
  ON transactions(outbound_envelope_id) WHERE outbound_envelope_id IS NOT NULL;

COMMIT;
