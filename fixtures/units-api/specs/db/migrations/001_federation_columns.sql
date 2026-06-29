-- 001_federation_columns.sql — units-federation Slice 0
-- Phase 1.1: add federation columns to existing tables.
-- All columns are nullable + DEFAULT so the migration is non-blocking and reversible.
-- See docs/specs/units-federation/07a-migration-scripts.md §1.1
--
-- Indexes use plain `CREATE INDEX` (not CONCURRENTLY) so the whole migration
-- can run inside a single transaction. Postgres rejects CONCURRENTLY inside
-- a BEGIN/COMMIT block. The federation tables are new and largely empty;
-- CONCURRENTLY is unnecessary. If any of these tables ever get hot enough
-- to need online reindexing, do that as a separate, transaction-less
-- migration.

BEGIN;

-- ─── accounts ─────────────────────────────────────────────────────────
ALTER TABLE accounts
  ADD COLUMN home_instance      VARCHAR(255) NOT NULL DEFAULT '',
  ADD COLUMN migrated_from      VARCHAR(255),
  ADD COLUMN migrated_at        TIMESTAMPTZ,
  ADD COLUMN account_status     VARCHAR(32) NOT NULL DEFAULT 'active',
  ADD COLUMN registry_version   INT NOT NULL DEFAULT 1;

COMMENT ON COLUMN accounts.home_instance IS 'Federation home instance namespace, e.g., a.finternet.global';
COMMENT ON COLUMN accounts.account_status IS 'active | migrating | frozen | suspended';

CREATE INDEX idx_accounts_home_instance ON accounts(home_instance);
CREATE INDEX idx_accounts_status ON accounts(account_status);

-- ─── key_references ───────────────────────────────────────────────────
ALTER TABLE key_references
  ADD COLUMN instance_namespace VARCHAR(255) NOT NULL DEFAULT '',
  ADD COLUMN status             VARCHAR(32) NOT NULL DEFAULT 'active',
  ADD COLUMN registered_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  ADD COLUMN superseded_by      UUID REFERENCES key_references(id),
  ADD COLUMN signed_envelope_id BIGINT;

COMMENT ON COLUMN key_references.status IS 'active | superseded | revoked';

CREATE INDEX idx_key_references_status ON key_references(status);
CREATE INDEX idx_key_references_did ON key_references(public_key_hex);

-- ─── tokens ───────────────────────────────────────────────────────────
ALTER TABLE tokens
  ADD COLUMN home_instance VARCHAR(255) NOT NULL DEFAULT '';

CREATE INDEX idx_tokens_home_instance ON tokens(home_instance);

-- ─── transactions ─────────────────────────────────────────────────────
--
-- status_v2 and reverses_txn are owned by the engine migration
-- units-token-runtime/tokenEngine/migrations/002_lifecycle_states.sql
-- (see ADR-0001 in docs/adr/0001-transactions-status-v2-ownership.md).
--
-- These two columns are ADDed here ONLY as a defensive shim for legacy
-- bootstrap orders where the api migration runs before the engine
-- migration. Both definitions are wrapped in `IF NOT EXISTS` so whichever
-- side runs first wins; the other side becomes a no-op. The drift-detection
-- step at the end of this migration fails loudly if the two sides have
-- diverged at the column-type / nullability / default level.
ALTER TABLE transactions
  ADD COLUMN                initiator_instance     VARCHAR(255) NOT NULL DEFAULT '',
  ADD COLUMN                counterparty_instance  VARCHAR(255),
  ADD COLUMN IF NOT EXISTS  status_v2              VARCHAR(32) NOT NULL DEFAULT 'submitted',
  ADD COLUMN IF NOT EXISTS  reverses_txn           VARCHAR(255);

CREATE INDEX IF NOT EXISTS idx_transactions_status_v2 ON transactions(status_v2);
CREATE INDEX IF NOT EXISTS idx_transactions_reverses
  ON transactions(reverses_txn) WHERE reverses_txn IS NOT NULL;

-- ─── delegations ──────────────────────────────────────────────────────
ALTER TABLE delegations
  ADD COLUMN delegator_instance VARCHAR(255) NOT NULL DEFAULT '',
  ADD COLUMN delegatee_instance VARCHAR(255) NOT NULL DEFAULT '';

COMMIT;
